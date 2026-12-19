extends RefCounted

const East53 := preload("res://scripts/manhattan/east_fifty_third.gd")
const WALL := Color("#c1c4b8")
const FLOOR := Color("#928b7c")
const SEAM := Color("#535a4f")


static func install(entry: Node3D, frame: Transform3D, mouth: Vector3, ground_at: Callable) -> void:
    var points: PackedVector3Array = entry.walk_points()
    if points.size()!=4: return
    var street: Vector3 = entry.street_position()
    var outward: Vector3 = entry.street_out()
    var grade := (points[2].y-points[1].y)/Vector2(points[2].x-points[1].x,points[2].z-points[1].z).length()
    var open_depth := .85+2.73/grade
    if open_depth <= 2.0 or open_depth > points[0].distance_to(street)-2.0: return
    var above := street-outward*open_depth
    var cover_height: float = ground_at.call(above.x,above.z)
    var factor := clampf((above-points[1]).dot(outward)/(points[2]-points[1]).dot(outward),0.0,1.0)
    var cover_floor := points[1].lerp(points[2],factor)
    if not is_finite(cover_height) or cover_height-cover_floor.y<2.48: return
    var metal := _material(SEAM,.13)
    var tile := _material(WALL,.18)
    var floor := _material(FLOOR,.16)
    var shaft := Node3D.new()
    shaft.name = "CoveredLowerFlight"
    entry.add_child(shaft)
    var low := points[0]+Vector3.UP*East53.HEADROOM
    var high := cover_floor+Vector3.UP*2.39
    _roof(shaft,low,high,cover_height,tile,metal)
    entry.limit_public_opening(open_depth)

    # This is the actual gallery turn's visible subset, not a bulkhead at the stair bottom.
    var peek := Node3D.new()
    peek.name = "StreetApproachPeek"
    entry.add_child(peek)
    peek.global_transform = frame
    var inner := East53.HALL_X-East53.HALF_WIDTH
    var outer := East53.HALL_X+East53.HALF_WIDTH
    var y := mouth.y
    var z := mouth.z
    var width := East53.HALF_WIDTH*2.0
    var branch := inner-mouth.x+.62
    var mid := inner-branch*.5
    _surface(peek,Vector3(mid,y-.081,z),Vector3(branch,.137,3.12),floor)
    _surface(peek,Vector3(East53.HALL_X,y-.081,z-1.10),Vector3(width,.137,13.2),floor)
    _surface(peek,Vector3(outer,y+1.225,z-1.10),Vector3(.099,2.45,13.2),tile)
    _surface(peek,Vector3(outer-.061,y+.103,z-1.10),Vector3(.028,.206,13.2),metal)
    _surface(peek,Vector3(East53.HALL_X,y+2.522,z-1.10),Vector3(width+.10,.144,13.2),tile)
    _surface(peek,Vector3(mid,y+2.522,z),Vector3(branch,.144,3.12),tile)
    for flank: float in [-1,1]:
        _surface(peek,Vector3(mid,y+1.225,z+flank*1.56),Vector3(branch,2.45,.099),tile)
    for span: Vector2 in [Vector2(-7.7,-1.56),Vector2(1.56,5.5)]:
        _surface(peek,Vector3(inner,y+1.225,z+(span.x+span.y)*.5),Vector3(.099,2.45,span.y-span.x),tile)
    var lamp := _material(Color("#fef1d4"),.88)
    for v: float in [-4.6,-.4,3.8]:
        _surface(peek,Vector3(East53.HALL_X,y+2.414,z+v),Vector3(.18,.034,1.36),lamp)


static func _roof(parent: Node3D, low: Vector3, high: Vector3, sidewalk_y: float, tile: Material, trim: Material) -> void:
    var axis := (high-low).normalized()
    var across := Vector3.UP.cross(axis).normalized()
    var normal := axis.cross(across)
    var slab := _surface(parent,Vector3.ZERO,Vector3(3.14,.167,low.distance_to(high)+.15),tile)
    slab.global_transform = Transform3D(Basis(across,normal,axis),(low+high)*.5+normal*.075)
    var edge := _surface(parent,Vector3.ZERO,Vector3(3.18,.216,.139),trim)
    edge.global_transform = Transform3D(Basis(across,normal,axis),high+normal*.083+axis*.044)
    var header_bottom := high.y+.11
    var header_top := sidewalk_y+.035
    if header_top>header_bottom+.01:
        var facing := Vector3(axis.x,0,axis.z).normalized()
        var opening := Basis(Vector3.UP.cross(facing),Vector3.UP,facing)
        var center := Vector3(high.x,(header_bottom+header_top)*.5,high.z)
        var header := _surface(parent,Vector3.ZERO,Vector3(3.21,header_top-header_bottom,.155),tile)
        header.global_transform = Transform3D(opening,center)


static func _material(tint: Color, brightness: float) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = tint
    result.roughness = .90
    result.emission_enabled = true
    result.emission = tint
    result.emission_energy_multiplier = brightness
    return result


static func _surface(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
    var shape := BoxMesh.new()
    shape.size = size
    var geometry := MeshInstance3D.new()
    geometry.mesh = shape
    geometry.material_override = material
    geometry.position = center
    geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(geometry)
    return geometry
