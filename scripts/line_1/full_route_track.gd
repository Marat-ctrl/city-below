extends Node3D
## Two through tracks built from centreline samples at rail-head elevation.

const Extrusion := preload("res://scripts/line_1/extrusion.gd")
const GAUGE := 1.435
const HEAD_WIDTH := .06985
const TRACK_OFFSET := 1.905
const RAIL_OFFSET := (GAUGE + HEAD_WIDTH) * .5
const CHUNK_LENGTH := 116.0
const NEAR_RANGE := 174.0
const SIDES := [-1, 1]

var _axis := PackedVector3Array()
var _rights := PackedVector3Array()
var _offsets := PackedFloat64Array()
var _distances := PackedFloat64Array()
var _source_indices := PackedInt32Array()
var _station_distances := PackedFloat64Array()
var _section_types := PackedStringArray()
var _palette := {}
var _track_root: Node3D


func build(points: PackedVector3Array, stations: Array, environment_at: Callable,
        offset_at: Callable = Callable()) -> void:
    if is_instance_valid(_track_root):
        remove_child(_track_root)
        _track_root.queue_free()
    _track_root = Node3D.new()
    _track_root.name = "GeneratedTrack"
    add_child(_track_root)
    _prepare(points, stations, environment_at, offset_at)
    if _axis.size() < 2:
        return
    _make_palette()
    var first := 0
    while first < _axis.size() - 1:
        var last := first + 1
        var section := _section_types[first]
        while last < _axis.size() - 1 and _section_types[last] == section and _distances[last] - _distances[first] < CHUNK_LENGTH:
            last += 1
        _chunk(first, last, section)
        first = last


func _prepare(points: PackedVector3Array, stations: Array, environment_at: Callable,
        offset_at: Callable) -> void:
    _axis.clear()
    _rights.clear()
    _offsets.clear()
    _distances.clear()
    _source_indices.clear()
    _station_distances.clear()
    _section_types.clear()
    var raw_distances := PackedFloat64Array()
    var mileage := 0.0
    for i in points.size():
        if i > 0:
            mileage += points[i - 1].distance_to(points[i])
        raw_distances.append(mileage)
        if _axis.is_empty() or _axis[-1].distance_squared_to(points[i]) > .000001:
            _axis.append(points[i])
            _source_indices.append(i)
            _distances.append(mileage)
        else:
            _source_indices[-1] = i
    for station: Dictionary in stations:
        var sample := int(station.get("sample", -1))
        if sample >= 0 and sample < raw_distances.size():
            _station_distances.append(raw_distances[sample])
    _station_distances.sort()
    for i in _axis.size():
        var tangent := _axis[mini(i + 1, _axis.size() - 1)] - _axis[maxi(0, i - 1)]
        tangent.y = 0.0
        var across := tangent.normalized().cross(Vector3.UP)
        if across.length_squared() < .5:
            across = Vector3.RIGHT if _rights.is_empty() else _rights[-1]
        _rights.append(across)
        var source := _source_indices[i]
        var offset := float(offset_at.call(source)) if offset_at.is_valid() else TRACK_OFFSET
        _offsets.append(maxf(.82,offset) if is_finite(offset) else TRACK_OFFSET)
        var section := String(environment_at.call(source)) if environment_at.is_valid() else "tunnel"
        _section_types.append(section if section == "open" or section == "elevated" else "tunnel")


func _material(color: String, roughness := .83, metal := 0.0) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(color)
    mat.roughness = roughness
    mat.metallic = metal
    return mat


func _make_palette() -> void:
    if not _palette.is_empty():
        return
    _palette = {
        "running": _material("788183",.54,.48),
        "oxide": _material("56463c",.72,.28),
        "contact": _material("444847",.61,.24),
        "cover": _material("524331",.88),
        "sleeper": _material("433e38",.93),
        "slab": _material("5a5450",.95),
        "walk": _material("77736b",.95),
        "steel": _material("3d4949",.71,.34),
        "ceiling": _material("4c514f",.97),
        "lining": _material("85847c",.94),
        "lamp": _material("fbebc9",.61),
    }
    var lining: StandardMaterial3D = _palette.lining
    lining.albedo_texture = preload("res://materials/lining.jpg")
    lining.uv1_scale = Vector3(.29,.083,1)
    var lamp: StandardMaterial3D = _palette.lamp
    lamp.emission_enabled = true
    lamp.emission = Color("ffebc2")
    lamp.emission_energy_multiplier = 1.45


func _chunk(first: int, last: int, section: String) -> void:
    var chunk := Node3D.new()
    chunk.name = "%s_%d" % [section.capitalize(), first]
    chunk.position = _axis[first]
    _track_root.add_child(chunk)
    var axis := PackedVector3Array()
    var across := _rights.slice(first, last + 1)
    for i in range(first, last + 1):
        axis.append(_axis[i] - chunk.position)
    _rails(chunk, axis, across, first)
    _bed(chunk, axis, across, first, section)
    _repeated_fittings(chunk, axis, across, first, section)


func _mesh(chunk: Node3D, label: String, shapes: Extrusion, min_range := 0.0, max_range := 0.0) -> void:
    var baked := ArrayMesh.new()
    for key: String in shapes.batches:
        shapes.batches[key].commit(baked, _palette[key])
    var node := MeshInstance3D.new()
    node.name = label
    node.mesh = baked
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.visibility_range_begin = min_range
    node.visibility_range_end = max_range
    chunk.add_child(node)


func _road(axis: PackedVector3Array, across: PackedVector3Array, first: int, side: int,
        outboard := 0.0) -> PackedVector3Array:
    var road := PackedVector3Array()
    for i in axis.size():
        road.append(axis[i]+across[i]*side*(_offsets[first+i]+outboard))
    return road


func _rails(chunk: Node3D, axis: PackedVector3Array, across: PackedVector3Array, first: int) -> void:
    var last := axis.size() - 1
    var near := Extrusion.new()
    var far := Extrusion.new()
    for side: int in SIDES:
        var road := _road(axis,across,first,side)
        for hand: int in SIDES:
            var center := RAIL_OFFSET * hand
            near.rail(road,across,center,0,last)
            far.bar("running",road,across,center,HEAD_WIDTH,-.066,0,0,last)
        var contact := side * 1.38
        near.bar("contact",road,across,contact,.104,-.087,.087,0,last)
        near.bar("cover",road,across,contact,.191,.202,.244,0,last)
    _mesh(chunk,"Rail profile",near,0,NEAR_RANGE)
    _mesh(chunk,"Far railheads",far,NEAR_RANGE,570.0)


func _station_distance(at: float) -> float:
    if _station_distances.is_empty():
        return INF
    var right := _station_distances.bsearch(at)
    var gap := INF
    if right < _station_distances.size():
        gap = absf(_station_distances[right] - at)
    if right > 0:
        gap = minf(gap, absf(_station_distances[right-1] - at))
    return gap


func _bed(chunk: Node3D, axis: PackedVector3Array, across: PackedVector3Array,
        first: int, section: String) -> void:
    var shapes := Extrusion.new()
    var last := axis.size() - 1
    var elevated := section == "elevated"
    var material := "steel" if elevated else "slab"
    var slab := Extrusion.Surface.new()
    var bed_bottom := -.72 if elevated else -.62
    var left := _road(axis,across,first,-1,2.715)
    var right := _road(axis,across,first,1,2.715)
    for i in axis.size():
        var v := slab.positions.size()
        slab.positions.append_array(PackedVector3Array([
            left[i]-Vector3.UP*.247,right[i]-Vector3.UP*.247,
            left[i]+Vector3.UP*bed_bottom,right[i]+Vector3.UP*bed_bottom,
        ]))
        slab.normals.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.DOWN, Vector3.DOWN]))
        for x: float in [-1.,1.,-1.,1.]:
            slab.uv.append(Vector2(x,_distances[first+i]))
        if i > 0:
            slab.triangles.append_array(PackedInt32Array([v-4,v,v-3,v-3,v,v+1,v-2,v-1,v+2,v-1,v+3,v+2]))
    shapes.batches[material] = slab
    shapes.batches["bed_edges"] = Extrusion.Surface.new()
    _palette.bed_edges = _palette[material]
    shapes.batches.bed_edges.edge(left,across,Vector2(0,-.247),Vector2(0,bed_bottom),0,last)
    shapes.batches.bed_edges.edge(right,across,Vector2(0,bed_bottom),Vector2(0,-.247),0,last)
    if section == "tunnel":
        _tunnel_shell(shapes,axis,across,first)
    for side: int in SIDES:
        var road := _road(axis,across,first,side)
        shapes.bar("walk",road,across,side*2.185,.79,-.250,-.138,0,last)
        if elevated:
            shapes.bar("steel",road,across,side*.935,.35,-1.14,-.38,0,last)
            shapes.bar("steel",road,across,side*2.675,.069,.813,.877,0,last)
    _mesh(chunk,"Tunnel or deck",shapes,0,640.0)


func _tunnel_shell(shapes: Extrusion, axis: PackedVector3Array, across: PackedVector3Array, first: int) -> void:
    var left := PackedVector3Array()
    var right := PackedVector3Array()
    var roof := Extrusion.Surface.new()
    for i in axis.size():
        var apron := 1.0 - smoothstep(73.0,102.0,_station_distance(_distances[first+i]))
        var width := maxf(lerpf(4.81,10.40,apron),_offsets[first+i]+2.935)
        var height := lerpf(4.78,8.15,apron)
        var p := axis[i]
        left.append(p-across[i]*width)
        right.append(p+across[i]*width)
        var v := roof.positions.size()
        if i > 0:
            roof.triangles.append_array(PackedInt32Array([v-2,v-1,v,v-1,v+1,v]))
        for side: int in SIDES:
            roof.positions.append(p+across[i]*(side*width)+Vector3.UP*height)
            roof.normals.append(Vector3.DOWN)
            roof.uv.append(Vector2(width*side,_distances[first+i]))
    shapes.batches.ceiling = roof
    for side: int in SIDES:
        var wall := Extrusion.Surface.new()
        var edge := left if side < 0 else right
        for i in axis.size():
            var v := wall.positions.size()
            if i > 0:
                var indices := PackedInt32Array([v-2,v-1,v+1,v-2,v+1,v])
                if side > 0:
                    indices.reverse()
                wall.triangles.append_array(indices)
            wall.positions.append(edge[i]+Vector3.DOWN*.68)
            wall.positions.append(roof.positions[2*i+(1 if side>0 else 0)])
            for y: float in [-.68,roof.positions[2*i].y-axis[i].y]:
                wall.normals.append(across[i]*-side)
                wall.uv.append(Vector2(y,_distances[first+i]))
        shapes.batches["lining%d" % side] = wall
        _palette["lining%d" % side] = _palette.lining


func _boxes(chunk: Node3D, label: String, placements: Array[Transform3D], material: String, distance: float) -> void:
    if placements.is_empty():
        return
    var cube := BoxMesh.new()
    cube.size = Vector3.ONE
    cube.material = _palette[material]
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = cube
    batch.instance_count = placements.size()
    for i in placements.size():
        batch.set_instance_transform(i,placements[i])
    var node := MultiMeshInstance3D.new()
    node.name = label
    node.multimesh = batch
    node.visibility_range_end = distance
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    chunk.add_child(node)


func _pose(basis: Basis, position_at: Vector3, size: Vector3) -> Transform3D:
    return Transform3D(basis.scaled_local(size),position_at)


func _repeated_fittings(chunk: Node3D, axis: PackedVector3Array, across: PackedVector3Array,
        first: int, section: String) -> void:
    var ties: Array[Transform3D] = []
    var columns: Array[Transform3D] = []
    var plates: Array[Transform3D] = []
    var lights: Array[Transform3D] = []
    var next_tie := ceilf(_distances[first] / .6096) * .6096
    var next_post := ceilf((_distances[first] - 2.5) / 10.0) * 10.0 + 2.5
    for i in range(1,axis.size()):
        var mileage := _distances[first+i-1]
        var edge := _distances[first+i]
        var span := edge - mileage
        while next_tie < edge:
            var at := clampf((next_tie-mileage)/span,0,1)
            var right := across[i-1].lerp(across[i],at).normalized()
            var center := axis[i-1].lerp(axis[i],at)
            var basis := Basis(right,Vector3.UP,right.cross(Vector3.UP))
            var offset := lerpf(_offsets[first+i-1],_offsets[first+i],at)
            for side: int in SIDES:
                var p := center+right*(side*offset)-Vector3.UP*.199
                ties.append(_pose(basis,p,Vector3(2.57,.115,.23)))
            next_tie += .6096
        while next_post < edge:
            var at := clampf((next_post-mileage)/span,0,1)
            var right := across[i-1].lerp(across[i],at).normalized()
            var center := axis[i-1].lerp(axis[i],at)
            var basis := Basis(right,Vector3.UP,right.cross(Vector3.UP))
            var station_gap := _station_distance(next_post)
            var offset := lerpf(_offsets[first+i-1],_offsets[first+i],at)
            if section == "tunnel" and station_gap > 85.0:
                for side: int in SIDES:
                    var p := center+right*side*(offset+1.955)+Vector3.UP*4.55
                    plates.append(_pose(basis,p,Vector3(.38,.17,.91)))
                    lights.append(_pose(basis,p-Vector3.UP*.096,Vector3(.26,.036,.69)))
            elif section == "elevated" and station_gap > 77.0:
                var height := clampf(chunk.position.y+center.y,6.0,18.0)
                for side: int in SIDES:
                    var p := center+right*side*(offset+1.155)
                    columns.append(_pose(basis,p-Vector3.UP*(height*.5+.96),Vector3(.39,height,.51)))
                    columns.append(_pose(basis,p-Vector3.UP*(height+.78),Vector3(.89,.47,.95)))
                    plates.append(_pose(basis,center+right*side*(offset+2.675)+Vector3.UP*.314,Vector3(.081,1.07,.11)))
                columns.append(_pose(basis,center-Vector3.UP*1.02,Vector3(2*offset+4.97,.51,.46)))
            next_post += 10.0
    _boxes(chunk,"Sleepers",ties,"sleeper",NEAR_RANGE)
    _boxes(chunk,"Viaduct frames",columns,"steel",560)
    _boxes(chunk,"Brackets and fixtures",plates,"steel",295)
    _boxes(chunk,"Tunnel diffuser strips",lights,"lamp",295)
