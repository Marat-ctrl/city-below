extends Node3D

const AuthoredStreetLink := preload("res://scripts/manhattan/authored_street_link.gd")
const Surface := preload("res://scripts/manhattan/newkirk_headhouse.gd")
const STOP := "302"
# NYC Planning One45 DEIS, Table 12-11, published effective stair width in feet.
const STAIRS := {
    "row-cbbc_hef4-a8kf":["SW",5.17,true,1],
    "row-9jwx_k3u8.f65d":["NW",5.25,true,-1],
    "row-xevb~tne7~u7sb":["SE",5.42,false,1],
    "row-hzc9_d823~hrbs":["NE",5.50,false,-1],
}
const WALL := 6.63
const WEST_HALL_X := -11.27
const WEST_ARCH_WIDTH := 2.68
const EAST_ARCH_WIDTH := 2.06
const FLIGHT_RUN := 4.83
const HALL_HALF := 1.12
const CEILING := 3.23
const TILES := Color("#c1bdb0")
const MAROON := Color("#745447")
const STAIRS_COLOR := Color("#7e7c70")
const RAIL := Color("#245547")
const STEEL := Color("#a2a5a2")
const BLACK := Color("#1e2529")
const EXIT_RED := Color("#ad2524")
const LIMESTONE := Color("#a09d8f")
const GLOBE_GLASS := """shader_type spatial;
varying float local_height;
void vertex() { local_height = VERTEX.y; }
void fragment() {
    ALBEDO = mix(vec3(.78,.79,.76),vec3(.12,.41,.24),step(0.0,local_height));
    ROUGHNESS = .44;
}
"""

var _floor_y: float
var _marks := {}
var _batches := {}
var _solid_body: StaticBody3D
var _draw_parent: Node3D
var _materials := {}
var _globe_glass: ShaderMaterial


class Door extends AuthoredStreetLink:
    var permitted := false
    var hole_depth := 0.0

    func bind(row: Dictionary,route: PackedVector3Array,out: Vector3,width: float,depth: float) -> void:
        _street = route[-1]
        _path = route
        _out = out
        _half_width = width*.5
        hole_depth = depth
        permitted = row.entry_allowed
        set_meta("official_id",String(row.id))
        set_meta("official_kind",row.kind)
        set_meta("official_latitude",row.lat)
        set_meta("official_longitude",row.lon)
        set_meta("exit_only",not permitted)
        set_meta("modeled_geometry","lenox-145-platform-fare-control")
        set_meta("apron_offset_m",0.0)

    func street_hole() -> Array:
        return [_street,_out,_half_width+.145,hole_depth]

    func entered_from_street(before: Vector3,after: Vector3) -> bool:
        return permitted and _crossed(after,before)


static func bottom_z(sill_z: float,official: String) -> float:
    return sill_z-float(STAIRS[official][3])*FLIGHT_RUN


static func portal_centres(side: int,sills: Dictionary) -> Array[float]:
    if side<0: return [0.0]
    var ends: Array[float] = []
    for id: String in STAIRS:
        if STAIRS[id][2] or not sills.has(id): continue
        ends.append(bottom_z(float(sills[id]),id))
    ends.sort()
    return ends


func build(frame: Transform3D,marks: Dictionary,floor_y: float) -> void:
    global_transform = frame
    _marks = marks
    _floor_y = floor_y
    _use_geometry_parent(self,"WestPublicFareHall")
    var west_extents: Array[float] = []
    for id: String in STAIRS:
        if not STAIRS[id][2]: continue
        var at: Vector3 = _marks[id].point
        west_extents.append(bottom_z(at.z,id))
    west_extents.sort()
    _shared_west(west_extents[0],west_extents[1])
    _draw_batches()


func _use_geometry_parent(parent: Node3D,body_name: String) -> void:
    _draw_parent = parent
    _solid_body = StaticBody3D.new()
    _solid_body.name = body_name
    _solid_body.collision_layer = 1
    _solid_body.collision_mask = 0
    _draw_parent.add_child(_solid_body)


func door(official: String) -> Door:
    var info: Array = STAIRS[official]
    var entry: Dictionary = _marks[official]
    var stencil: Vector3 = entry.point
    var flow := float(info[3])
    var width := float(info[1])*.3048
    var bottom := Vector3(stencil.x,_floor_y,bottom_z(stencil.z,official))
    var path := PackedVector3Array()
    var route := _west_stair(bottom) if info[2] else _east_stair(bottom)
    for point: Vector3 in route: path.append(to_global(point))
    path.append(to_global(stencil))
    var link := Door.new()
    link.name = "TransitStair_"+String(info[0])
    add_child(link)
    link.bind(entry,path,global_basis.z*flow,width,FLIGHT_RUN+.18)
    _use_geometry_parent(link,"StairAndCornerLiners")
    _lower_landing(bottom,info[2],flow)
    _stair_pocket(bottom,stencil.y,width,flow)
    _flight(bottom,stencil,width)
    _street_finish(stencil,width,flow,info[2])
    _draw_batches()
    return link


func _west_stair(bottom: Vector3) -> PackedVector3Array:
    return PackedVector3Array([
        Vector3(-5.86,_floor_y,0),Vector3(-8.25,_floor_y,0),Vector3(WEST_HALL_X,_floor_y,0),
        Vector3(WEST_HALL_X,_floor_y,bottom.z),Vector3(-absf(bottom.x)+.04,_floor_y,bottom.z),bottom,
    ])


func _east_stair(bottom: Vector3) -> PackedVector3Array:
    return PackedVector3Array([
        Vector3(5.86,_floor_y,bottom.z),Vector3(10.30,_floor_y,bottom.z),bottom,
    ])


func _shared_west(north: float,south: float) -> void:
    # Both western street stairs reach the same platform-level fare control.
    var left := WEST_HALL_X-HALL_HALF
    var right := WEST_HALL_X+HALL_HALF
    var back := north-HALL_HALF
    var front := south+HALL_HALF
    _room_floor(left,right,back,front)
    _wall_x(left,north+HALL_HALF,south-HALL_HALF)
    _wall_x(left,back,north-HALL_HALF)
    _wall_x(left,south+HALL_HALF,front)
    _wall_x(right,back,-WEST_ARCH_WIDTH*.5)
    _wall_x(right,WEST_ARCH_WIDTH*.5,front)
    _wall_z(back,left,right)
    _wall_z(front,left,right)
    _room_floor(right,-WALL+.073,-WEST_ARCH_WIDTH*.5,WEST_ARCH_WIDTH*.5)
    for side: int in [-1,1]:
        _wall_z(side*WEST_ARCH_WIDTH*.5,right,-WALL)
        _box(Vector3(-8.25,_floor_y+.51,side*.985),Vector3(.67,1.02,.296),STEEL,true)
        _box(Vector3(-8.35,_floor_y+1.032,side*.986),Vector3(.44,.082,.328),BLACK)
        _box(Vector3(-8.44,_floor_y+1.085,side*.986),Vector3(.123,.029,.162),Color("#88a4a1"))
        _box(Vector3(-8.24,_floor_y+.805,side*.799),Vector3(.213,.137,.117),STEEL)
        _box(Vector3(-8.20,_floor_y+.806,side*.643),Vector3(.037,.040,.362),STEEL)
        _box(Vector3(-8.10,_floor_y+.744,side*.706),Vector3(.249,.036,.036),STEEL,false,
            Basis(Vector3.FORWARD,PI*.27))
        _box(Vector3(-8.36,_floor_y+.733,side*.706),Vector3(.249,.037,.037),STEEL,false,
            Basis(Vector3.FORWARD,-PI*.27))
    _box(Vector3(-7.02,_floor_y+1.99,0),Vector3(.078,.281,2.15),BLACK)
    _label(Vector3(-6.973,_floor_y+1.992,0),PI*.5,"Exit   Lenox Av & W 145 St",.154,Color.WHITE)
    for i in range(ceili(back/6.3),floori(front/6.3)+1):
        _light(Vector3(WEST_HALL_X,CEILING-.054,float(i)*6.3),true)
    _light(Vector3(-8.56,CEILING-.058,0),false)


func _lower_landing(bottom: Vector3,west: bool,flow: float) -> void:
    var half := HALL_HALF if west else EAST_ARCH_WIDTH*.5
    var end := bottom.x
    var inside := WEST_HALL_X+HALL_HALF*.12 if west else WALL-.056
    var x1 := minf(end,inside)-.031
    var x2 := maxf(end,inside)+.031
    var z := bottom.z
    _room_floor(x1,x2,z-half,z+half,false)
    var roof_a := x1+1.02 if west else x1
    var roof_b := x2 if west else x2-1.02
    _box(Vector3((roof_a+roof_b)*.5,CEILING+.074,z),Vector3(roof_b-roof_a,.149,2*half),TILES,true)
    for sign: int in [-1,1]:
        var opening := 1.17 if float(sign)==flow else 0.0
        var edge_at_hall := WEST_HALL_X-HALL_HALF+.016
        var a := x1+opening if west else x1
        var b := edge_at_hall if west else x2-opening
        _wall_z(z+sign*half,a,b)
    if not west:
        var height := 2.058
        for sign: int in [-1,1]:
            var v := Vector3(8.10,_floor_y+height*.5,z+sign*.845)
            _box(v,Vector3(.087,height,.134),STEEL,true)
            _box(v+Vector3(.19,0,0),Vector3(.057,height,.132),STEEL)
        _box(Vector3(8.05,_floor_y+2.011,z),Vector3(.103,.288,1.86),EXIT_RED)
        _label(Vector3(7.988,_floor_y+2.012,z),-PI*.5,"Exit only",.154,Color.WHITE)
        _light(Vector3(10.5,CEILING-.062,z),false)
    _light(Vector3((end+inside)*.5,CEILING-.064,z),false)



func _stair_pocket(bottom: Vector3,grade: float,width: float,flow: float) -> void:
    # Behind and outside the elbow. Keep the station-side bend entirely open.
    var edge := signf(bottom.x)
    var outer := bottom.x+edge*(width*.5+.113)
    var inside := bottom.x-edge*(width*.5+.118)
    var span := HALL_HALF+.09
    var rear := bottom.z-flow*span
    var seam := bottom.z+flow*1.12
    var height := grade-_floor_y-.018
    var middle := _floor_y+height*.5
    _box(Vector3((outer+inside)*.5,middle,rear),Vector3(absf(outer-inside)+.182,height,.155),TILES,true)
    _box(Vector3(outer,middle,(rear+seam)*.5),Vector3(.176,height,absf(rear-seam)+.026),TILES,true)
    _box(Vector3((outer+bottom.x)*.5,_floor_y-.087,(rear+bottom.z)*.5),
        Vector3(absf(outer-bottom.x)+.025,.167,span+.027),STAIRS_COLOR,true)


func _flight(bottom: Vector3,top: Vector3,width: float) -> void:
    var delta := top-bottom
    var north := delta.slide(Vector3.UP).normalized()
    var span := delta.length()
    var cross := Vector3.UP.cross(north)
    var tilted := delta.normalized()
    var ramp := Basis(cross,tilted.cross(cross),tilted)
    var tread := Basis(cross,Vector3.UP,north)
    var center := (bottom+top)*.5
    _collision(center-ramp.y*.062,Vector3(width,.124,span+.030),ramp)
    var risers := ceili(delta.y/.167)
    for n in risers:
        var at := bottom.lerp(top,(float(n)+.5)/risers)
        _box(at-Vector3.UP*.085,Vector3(width,.171,FLIGHT_RUN/risers+.004),STAIRS_COLOR,false,tread)
        _box(at-north*(FLIGHT_RUN/risers*.42),Vector3(width-.045,.009,.032),MAROON,false,tread)
    for hand: int in [-1,1]:
        var wall_x := top.x+cross.x*hand*(width*.5+.105)
        var middle := (top.y+_floor_y)*.5
        # The side liner stops above the elbow where the platform corridor joins.
        _box(Vector3(wall_x,middle+.048,center.z+north.z*.54),
            Vector3(.205,top.y-_floor_y+.31,FLIGHT_RUN-1.04),TILES,true)
        _box(center+cross*(hand*(width*.5-.068))+Vector3.UP*.867,Vector3(.051,.050,span),STEEL,false,ramp)
    var lip := bottom+Vector3.UP*2.15-north*.20
    _box(lip,Vector3(width+.13,.172,.26),TILES)
    _box(lip-Vector3.UP*.102,Vector3(.46,.063,.23),Color("#eee0b9"))


func _street_finish(top: Vector3,width: float,flow: float,entry: bool) -> void:
    var y := top.y
    var z := top.z
    var x := top.x
    var half := width*.5+.105
    _box(Vector3(x,y-.106,z+flow*.82),Vector3(width+.243,.207,1.66),LIMESTONE,true)
    for side: int in [-1,1]:
        var edge := x+side*half
        _box(Vector3(edge,y-.028,z-flow*2.42),Vector3(.206,.221,4.88),LIMESTONE)
        _box(Vector3(edge,y+.951,z-flow*2.42),Vector3(.063,.067,4.84),RAIL,true)
        _box(Vector3(edge,y+.197,z-flow*2.42),Vector3(.053,.057,4.84),RAIL)
        for j in 29:
            _box(Vector3(edge,y+.568,z-flow*float(j)*.169),Vector3(.037,.789,.037),RAIL)
        _box(Vector3(edge,y+.598,z-flow*.007),Vector3(.105,1.189,.112),RAIL,true)
        _box(Vector3(edge,y+.596,z-flow*4.83),Vector3(.112,1.194,.112),RAIL,true)
    _box(Vector3(x,y+.92,z-flow*4.84),Vector3(2*half+.11,.081,.091),RAIL,true)
    _box(Vector3(x,y+.272,z-flow*4.838),Vector3(2*half+.10,.069,.080),RAIL)
    for i in 12:
        _box(Vector3(x+lerpf(-half,half,float(i)/11),y+.58,z-flow*4.84),Vector3(.040,.702,.038),RAIL)
    var board_z := z-flow*4.828
    var yaw := 0.0 if flow>0 else PI
    if entry:
        for along: float in [0.075,4.82]:
            _globe_post(Vector3(x-flow*half,y,z-flow*along))
        var face := board_z+flow*.072
        _sign_back(Vector3(x,y+.683,board_z),width,.743)
        _label(Vector3(x-flow*width*.21,y+.862,face),yaw,"145 St",.198,Color.WHITE)
        _label(Vector3(x-flow*width*.113,y+.665,face),yaw,"Downtown & Brooklyn",.108,Color.WHITE)
        _disk(Vector3(x-flow*width*.315,y+.492,face+flow*.006),.098,EXIT_RED)
        _label(Vector3(x-flow*width*.315,y+.493,face+flow*.018),yaw,"3",.144,Color.WHITE)
        var paint := Color("#bd9c39")
        _box(Vector3(x,y+.0015,z+flow*1.578),Vector3(width+.228,.005,.052),paint)
        _box(Vector3(x,y+.002,z+flow*.04),Vector3(width-.05,.004,.071),paint)
    else:
        _globe_post(Vector3(x+flow*half,y,board_z))
        _sign_back(Vector3(x,y+.667,board_z),width,.71)
        var face := board_z-flow*.072
        var disk_x := x+flow*width*.311
        _disk(Vector3(disk_x,y+.780,face-flow*.006),.127,EXIT_RED)
        _box(Vector3(disk_x,y+.778,face-flow*.020),Vector3(.180,.031,.009),Color.WHITE)
        _label(Vector3(x-flow*width*.027,y+.853,face),yaw+PI,"No entry",.188,Color.WHITE)
        _label(Vector3(x-flow*width*.114,y+.651,face),yaw+PI,"Use entrance across",.101,Color.WHITE)
        _label(Vector3(x-flow*width*.030,y+.522,face),yaw+PI,"Lenox Avenue",.116,Color.WHITE)


func _sign_back(at: Vector3,width: float,height: float) -> void:
    _box(at,Vector3(width+.119,height+.070,.125),RAIL)
    _box(at,Vector3(width+.019,height,.136),BLACK)


func _globe_post(base: Vector3) -> void:
    _box(base+Vector3.UP*1.14,Vector3(.093,2.322,.122),RAIL)
    _box(base+Vector3.UP*2.259,Vector3(.198,.104,.194),RAIL)
    _globe(base+Vector3.UP*2.473)


func _disk(at: Vector3,radius: float,color: Color) -> void:
    var node := MeshInstance3D.new()
    var circle := CylinderMesh.new()
    circle.top_radius = radius
    circle.bottom_radius = radius
    circle.height = .016
    circle.radial_segments = 24
    node.mesh = circle
    node.material_override = _material(color)
    node.position = at
    node.rotation.x = PI*.5
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _draw_parent.add_child(node)


func _room_floor(a: float,b: float,north: float,south: float,ceiling := true) -> void:
    if south-north<.022: return
    var center := Vector3((a+b)*.5,0,(north+south)*.5)
    _box(center+Vector3.UP*(_floor_y-.104),Vector3(b-a,.208,south-north),STAIRS_COLOR,true)
    if ceiling:
        _box(center+Vector3.UP*(CEILING+.074),Vector3(b-a,.149,south-north),TILES,true)


func _wall_x(x: float,a: float,b: float) -> void:
    if b-a<.021: return
    _box(Vector3(x,(CEILING+_floor_y)*.5,(a+b)*.5),Vector3(.134,CEILING-_floor_y,b-a),TILES,true)
    _box(Vector3(x,CEILING-.218,(a+b)*.5),Vector3(.159,.11,b-a),MAROON)


func _wall_z(z: float,a: float,b: float) -> void:
    if b-a<.021: return
    _box(Vector3((a+b)*.5,(CEILING+_floor_y)*.5,z),Vector3(b-a,CEILING-_floor_y,.134),TILES,true)
    _box(Vector3((a+b)*.5,CEILING-.218,z),Vector3(b-a,.110,.159),MAROON)


func _light(at: Vector3,longitudinal: bool) -> void:
    var size := Vector3(.157,.049,.705) if longitudinal else Vector3(.705,.049,.157)
    _box(at,size,Color("#ffeecc"))
    var lamp := OmniLight3D.new()
    lamp.position = at-Vector3.UP*.117
    lamp.light_color = Color("#f5ead4")
    lamp.light_energy = .51
    lamp.omni_range = 5.0
    lamp.distance_fade_enabled = true
    lamp.distance_fade_begin = 11.5
    lamp.distance_fade_length = 7.0
    _draw_parent.add_child(lamp)


func _globe(at: Vector3) -> void:
    var node := MeshInstance3D.new()
    var globe := SphereMesh.new()
    globe.radius = .146
    globe.height = .294
    globe.radial_segments = 12
    globe.rings = 6
    node.mesh = globe
    if _globe_glass == null:
        _globe_glass = ShaderMaterial.new()
        var globe_shader := Shader.new()
        globe_shader.code = GLOBE_GLASS
        _globe_glass.shader = globe_shader
    node.material_override = _globe_glass
    node.position = at
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _draw_parent.add_child(node)


func _label(at: Vector3,yaw: float,message: String,height: float,tint: Color) -> void:
    var label := Label3D.new()
    label.text = message
    label.font_size = 40
    label.outline_size = 0
    label.pixel_size = height/40.0
    label.position = at
    label.rotation.y = yaw
    label.modulate = tint
    _draw_parent.add_child(label)


func _material(color: Color) -> Material:
    if _materials.has(color): return _materials[color]
    if color in [TILES,STAIRS_COLOR]:
        var surface := ShaderMaterial.new()
        surface.shader = Shader.new()
        surface.shader.code = Surface.SURFACE_TINT
        surface.set_shader_parameter("paint",color)
        surface.set_shader_parameter("joints",.145 if color==TILES else .089)
        _materials[color] = surface
        return surface
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = .88
    _materials[color] = mat
    return mat


func _box(at: Vector3,size: Vector3,tint: Color,solid := false,axes := Basis.IDENTITY) -> void:
    if not _batches.has(tint): _batches[tint] = []
    _batches[tint].append(Transform3D(axes.scaled_local(size),at))
    if solid: _collision(at,size,axes)


func _collision(at: Vector3,size: Vector3,axes: Basis) -> void:
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collider.shape = shape
    collider.transform = Transform3D(axes,at)
    _solid_body.add_child(collider)


func _draw_batches() -> void:
    for color: Color in _batches:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        var box := BoxMesh.new()
        box.size = Vector3.ONE
        box.material = _material(color)
        batch.mesh = box
        var offsets: Array = _batches[color]
        batch.instance_count = offsets.size()
        for i in offsets.size(): batch.set_instance_transform(i,offsets[i])
        var node := MultiMeshInstance3D.new()
        node.multimesh = batch
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _draw_parent.add_child(node)
    _batches.clear()
