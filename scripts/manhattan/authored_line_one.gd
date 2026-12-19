extends Node3D
## Reuse the two original Line 1 game stations without importing their separate demo world.

const SurfaceFinish := preload("res://scripts/line_1/surfaces.gd")
const StationDoors := preload("res://scripts/line_1/station_doors.gd")
const STATIONS := {
    "139": "res://scenes/stations/rector_st.tscn",
    "142": "res://scenes/stations/south_ferry.tscn",
}
const HALF_LENGTH := {"139":78.486,"142":91.44}
const HALF_TRACK := {"139":1.905,"142":5.2133}
const HALF_RAIL_RENDER := {"139":80.486,"142":96.44}
const DECK_EDGE := {"139":3.3337,"142":3.81}
const DECK_HEIGHT := {"139":1.076325,"142":1.0922}
const RECTOR_WALL := 6.8897
const STAIR_PINS := {"139":"row-znya.i4ev-rpwa","142":"row-bzqc~cgy5-ga3f"}
const STAIR_LIPS := {
    "139":Vector3(-5.8647,8.44,-87.29297),
    "142":Vector3(32.9065,15.2182,72.18683),
}
const STREET_OUT := {"139":Vector3.FORWARD,"142":Vector3(.083354,0,.99652)}

const STREET_ART := {
    "139":["GEO-Street entrance_001","GEO-Visual treads_007","GEO-Walk slope_007"],
    "142":["GEO-Street entrance_003","GEO-Visual treads_008","GEO-Walk slope_008"],
}

const MAX_LIGHTS := 8

static var _collisions: Dictionary[Mesh,Shape3D] = {}

var _id := ""
var _asset: Node3D
var _doors := StationDoors.new()
var _lighting_active := false
var _lips: Array[Dictionary] = []
var _lamp_sites: Array[Vector3] = []
var _lamps: Array[OmniLight3D] = []
var _shadow: SpotLight3D
var _last_camera := Vector3.INF


static func supports(id: String) -> bool:
    return STATIONS.has(id)


static func half_length(id: String) -> float:
    return float(HALF_LENGTH[id])


static func track_offset(id: String) -> float:
    return float(HALF_TRACK[id])


static func axis_x(id: String, local_z: float) -> float:
    if id != "142" or (local_z >= -44.0 and local_z <= 32.0):
        return 0.0
    var radius := 224.0 if local_z < -44.0 else 455.0
    var pivot := -44.0 if local_z < -44.0 else 32.0
    var angle := asin(clampf((pivot-local_z)/radius,-.86,.86))
    return radius*(1.0-cos(angle))


static func anchored_frame(id: String,frame: Transform3D,street: Vector3) -> Transform3D:
    if not STAIR_LIPS.has(id) or not street.is_finite(): return frame
    return Transform3D(frame.basis,street-frame.basis*STAIR_LIPS[id])


static func street_walk(id: String) -> PackedVector3Array:
    var points := PackedVector3Array()
    if id=="139":
        points.append_array(PackedVector3Array([
            Vector3(-6.278,1.076325,-65.94),Vector3(-6.278,1.076325,-68.93),
            Vector3(-5.8647,4.688325,-74.7),Vector3(-5.8647,4.688325,-80.67),
            STAIR_LIPS[id],
        ]))
    if id=="142":
        # Old Whitehall street flight, paid hall and corridor to the South Ferry plaza stair.
        for point: Vector3 in [Vector3(0,1.0922,43.46),Vector3(0,1.0922,45.0),
                Vector3(0,9.1222,58.4),Vector3(0,9.1222,60.36),Vector3(31.0,9.1222,60.36),
                Vector3(31.0,9.1222,65.2)]:
            var r := 455.0 if point.z>32.0 else 224.0
            var start := 32.0 if point.z>32.0 else -44.0
            var angle := (start-point.z)/r
            points.append(Vector3(r-(r-point.x)*cos(angle),point.y,
                start-(r-point.x)*sin(angle)) if point.z>32.0 or point.z< -44.0 else point)
        points.append(STAIR_LIPS[id])
    return points


func build(station: Dictionary,profile: Dictionary = {}) -> void:
    _id = String(station.id)
    var scene := load(String(STATIONS[_id])) as PackedScene
    _asset = scene.instantiate() as Node3D
    add_child(_asset)
    SurfaceFinish.apply(_asset)
    var solid := StaticBody3D.new()
    solid.name = "StationCollision"
    solid.collision_layer = 1
    solid.collision_mask = 0
    _asset.add_child(solid)
    for node: MeshInstance3D in _asset.get_node("Model").find_children("*","MeshInstance3D",true,false):
        var asset_name := String(node.name)
        if asset_name.begins_with("GEO-Plaza"):
            node.get_parent().remove_child(node)
            node.free()
            continue
        if asset_name.begins_with("GEO-Direct fastening") or asset_name.begins_with("GEO-Insulator"):
            node.visibility_range_end = 105.0
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if node.mesh != null and asset_name.begins_with("GEO-Walk slope"):
            _read_street_lip(node)
        if profile.get("linked_street_art",false) and asset_name in STREET_ART[_id]:
            node.hide()
        if node.mesh == null or asset_name.begins_with("GEO-Visual treads") or StationDoors.is_door_mesh(node):
            continue
        if _id=="142" and asset_name=="GEO-Paid transfer concourse_001":
            _open_whitehall(node,solid)
            var replacement := CollisionShape3D.new()
            replacement.shape = node.mesh.create_trimesh_shape()
            solid.add_child(replacement)
            replacement.global_transform = node.global_transform
            continue
        if not _collisions.has(node.mesh):
            _collisions[node.mesh] = node.mesh.create_trimesh_shape()
        var shape: Shape3D = _collisions[node.mesh]
        if shape == null:
            continue
        var piece := CollisionShape3D.new()
        piece.shape = shape
        piece.name = asset_name + "Collision"
        solid.add_child(piece)
        piece.global_transform = node.global_transform
    if _id=="142":
        _finish_whitehall_threshold(solid)
    add_child(_doors)
    _doors.setup([_asset])
    _make_lamps()
    set_meta("station_id",_id)
    set_meta("station_name",station.get("name",_asset.name))
    set_meta("station_style","authored")
    set_meta("station_form","island" if _id=="142" else "side")
    set_meta("station_setting","subway")
    set_meta("platform_length_m",half_length(_id)*2.0)
    set_meta("authored_scene",STATIONS[_id])


# The imported hall has a blank end wall. Remove only its faces from a
# private runtime mesh and close the sides around the new passage.
func _open_whitehall(node: MeshInstance3D, body: StaticBody3D) -> void:
    var local := global_transform.affine_inverse()*node.global_transform
    var shell := ArrayMesh.new()
    for surface in node.mesh.get_surface_count():
        var arrays := node.mesh.surface_get_arrays(surface)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        if indices.is_empty():
            for i in vertices.size(): indices.append(i)
        var kept := PackedInt32Array()
        for i in range(0,indices.size(),3):
            var wall := true
            for j in range(i,i+3):
                var p := local*vertices[indices[j]]
                if p.z > 25.502 or p.y < 2.414 or p.y > 5.518:
                    wall = false
                    break
            if not wall: kept.append_array(indices.slice(i,i+3))
        if kept.is_empty(): continue
        arrays[Mesh.ARRAY_INDEX] = kept
        shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        shell.surface_set_material(shell.get_surface_count()-1,node.mesh.surface_get_material(surface))
    node.mesh = shell
    var tile := StandardMaterial3D.new()
    tile.albedo_color = Color("#d0cfc6")
    for x: float in [35.26,40.74,38.0]:
        var lintel := x == 38.0
        var piece := MeshInstance3D.new()
        var box := BoxMesh.new()
        box.size = Vector3(2.56,.68,.156) if lintel else Vector3(2.92,3.10,.156)
        piece.mesh = box
        piece.material_override = tile
        add_child(piece)
        piece.position = Vector3(x,5.1766 if lintel else 3.9666,25.422)
        var collision := CollisionShape3D.new()
        collision.shape = box.create_trimesh_shape()
        body.add_child(collision)
        collision.global_transform = piece.global_transform


func _finish_whitehall_threshold(body: StaticBody3D) -> void:
    # The original joined slabs have a micrometre-height exposed collision edge.
    # This thin threshold finishes the same walk surface without moving its mesh.
    for x: float in [23.68,3.54]:
        var at := _from_coordinates(Vector3(x,9.0982,60.36))
        var shape := BoxShape3D.new()
        shape.size = Vector3(1.46,.092,2.22)
        var collar := CollisionShape3D.new()
        collar.name = "PaidHallFloorJoint"
        collar.shape = shape
        body.add_child(collar)
        collar.global_transform = Transform3D(_basis_at(60.36),at)


func walk_spawn(side := 1) -> Vector3:
    return Vector3(-2.87 if _id=="142" else 5.14*side,float(DECK_HEIGHT[_id]),2.09)


func transfer_landing() -> Vector3:
    return Vector3(38,2.4166,25.5) if _id=="142" else walk_spawn()


func boarding_geometry() -> Dictionary:
    return {"frame":global_transform,"form":get_meta("station_form"),"edge":float(DECK_EDGE[_id]),
        "outer":RECTOR_WALL,"half_length":half_length(_id),"floor_y":float(DECK_HEIGHT[_id]),
        "to_coordinates":_to_coordinates,"from_coordinates":_from_coordinates,"basis_at":_basis_at}


func _to_coordinates(at: Vector3) -> Vector3:
    var local := to_local(at)
    if _id!="142" or (local.z >= -44.0 and local.z <= 32.0):
        return local
    var radius := 224.0 if local.z < -44.0 else 455.0
    var pivot := -44.0 if local.z < -44.0 else 32.0
    var planar := Vector2(radius-local.x,pivot-local.z)
    return Vector3(radius-planar.length(),local.y,pivot-radius*planar.angle())


func _from_coordinates(at: Vector3) -> Vector3:
    var local := at
    if _id=="142" and (at.z < -44.0 or at.z > 32.0):
        var radius := 224.0 if at.z < -44.0 else 455.0
        var pivot := -44.0 if at.z < -44.0 else 32.0
        var angle := (pivot-at.z)/radius
        local.x = radius-(radius-at.x)*cos(angle)
        local.z = pivot-(radius-at.x)*sin(angle)
    return to_global(local)


func _basis_at(local_z: float) -> Basis:
    var twist := 0.0
    if _id=="142":
        if local_z < -44.0: twist = (local_z+44.0)/224.0
        elif local_z > 32.0: twist = (local_z-32.0)/455.0
    return global_basis*Basis(Vector3.UP,twist)


func _read_street_lip(node: MeshInstance3D) -> void:
    var vertices: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    if vertices.is_empty():
        return
    var local_points := PackedVector3Array()
    var low := INF
    var high := -INF
    for vertex in vertices:
        var point := to_local(node.to_global(vertex))
        low = minf(low,point.y)
        high = maxf(high,point.y)
        local_points.append(point)
    if (_id=="139" and absf(high-8.44)>.03) or (_id=="142" and high<14.25):
        return
    var down := Vector3.ZERO
    var up := Vector3.ZERO
    var down_count := 0
    var up_count := 0
    for point in local_points:
        if point.y < low+.02:
            down += point
            down_count += 1
        if point.y > high-.02:
            up += point
            up_count += 1
    if down_count==0 or up_count==0:
        return
    up /= up_count
    down /= down_count
    var outward := up-down
    outward.y = 0.0
    _lips.append({"at":up+outward.normalized()*.20,"outward":outward.normalized(),"part":String(node.name)})


func street_mouths() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for lip: Dictionary in _lips:
        result.append({"at":to_global(lip.at),"outward":global_basis*lip.outward,"part":lip.part})
    return result


func use_public_door(eye: Camera3D,actor: CollisionObject3D) -> bool:
    return _doors.use(eye,actor)


func public_door_hint(eye: Camera3D,actor: CollisionObject3D) -> String:
    return _doors.hint(eye,actor)


func set_lighting_active(active: bool) -> void:
    _lighting_active = active
    _last_camera = Vector3.INF
    set_process(active)
    if not active:
        for lamp in _lamps: lamp.hide()
        if _shadow != null: _shadow.hide()


func _make_lamps() -> void:
    var span := half_length(_id)
    var pitch := 3.048 if _id=="142" else 4.572
    var lamp_x := 2.66 if _id=="142" else 4.95
    var lamp_y := 4.08 if _id=="142" else 3.58
    for i in range(-floori(span/pitch),floori(span/pitch)+1):
        for flank: float in [-1,1]:
            var to_lamp := _from_coordinates(Vector3(lamp_x*flank,lamp_y,i*pitch))
            _lamp_sites.append(to_local(to_lamp))
    for lip in _lips:
        _lamp_sites.append(lip.at-lip.outward*2.7+Vector3.UP*.85)
    if _id=="142":
        for local in [Vector3(1,11,57),Vector3(10,11.3,59),Vector3(21,11.3,60),Vector3(36,11,58),Vector3(38,7.8,46)]:
            _lamp_sites.append(local)
    for slot in MAX_LIGHTS:
        var light := OmniLight3D.new()
        light.name = "OriginalLampPool_%d" % slot
        light.light_color = Color("#fff1da")
        light.light_energy = 1.53
        light.light_specular = .11
        light.omni_range = 6.24
        light.distance_fade_enabled = true
        light.distance_fade_begin = 9.0
        light.distance_fade_length = 9.0
        light.hide()
        add_child(light)
        _lamps.append(light)
    _shadow = SpotLight3D.new()
    _shadow.name = "OriginalStationShadow"
    _shadow.rotation.x = -PI*.5
    _shadow.spot_range = 5.7
    _shadow.spot_angle = 57.0
    _shadow.light_energy = .66
    _shadow.light_color = Color("#fff1da")
    _shadow.shadow_enabled = true
    _shadow.distance_fade_enabled = true
    _shadow.distance_fade_begin = 6.4
    _shadow.distance_fade_length = 4.1
    _shadow.distance_fade_shadow = 10.5
    _shadow.hide()
    add_child(_shadow)


func _process(_delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if not _lighting_active or camera == null or not is_visible_in_tree():
        return
    var viewer := to_local(camera.global_position)
    if viewer.distance_squared_to(_last_camera) < .49:
        return
    _last_camera = viewer
    var nearest: Array[Vector3] = []
    for site in _lamp_sites:
        if viewer.distance_squared_to(site) < 20.0*20.0:
            nearest.append(site)
    nearest.sort_custom(func(a: Vector3,b: Vector3) -> bool:
        return viewer.distance_squared_to(a) < viewer.distance_squared_to(b))
    for i in _lamps.size():
        var lamp := _lamps[i]
        lamp.visible = i < nearest.size()
        if lamp.visible: lamp.position = nearest[i]
    _shadow.visible = not nearest.is_empty() and nearest[0].distance_squared_to(viewer) < 9.0*9.0
    if _shadow.visible: _shadow.position = nearest[0]
