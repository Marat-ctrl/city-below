extends Node3D

const AuthoredStreetLink := preload("res://scripts/manhattan/authored_street_link.gd")
const STOP := "D31"
const STREET_DOORS := ["row-cdye.6pqy~9itm","row-yyiv~uu7f_mysk"]
const STAIR_X := 4.99
const STAIR_HALF := .85
const STAIR_TOP := .62
const FLIGHT_BREAK := 8.14
const FLIGHT_RESUME := 9.66
const STAIR_BOTTOM := 17.94
const CREAM := Color("#c5c0ad")
const FOUNDATION := Color("#716c60")
const FLOOR := Color("#807b68")
const PAVERS := Color("#925f4b")
const STEEL := Color("#353f37")
const GLASS := Color("#809f9e")
const SIGN := Color("#1c2229")
const STAIR_EDGE := Color("#bd9746")
const STAINLESS := Color("#a8aaa4")
const PLAZA_GRADE := 8.47
const SURFACE_TINT := """
shader_type spatial;
varying vec3 point;
uniform vec4 paint : source_color;
uniform float joints;

void vertex() {
    point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
    vec3 axis = abs((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
    vec2 uv = axis.y > .64 ? point.xz : vec2(axis.x > axis.z ? point.z : point.x,point.y);
    vec2 cell = vec2(.27,.145);
    if (axis.y > .64) { cell=vec2(.31,.31); }
    else { uv.x += mod(floor(uv.y/cell.y),2.0)*.135; }
    vec2 edge=abs(fract(uv/cell)-.5);
    float stone=1.0-smoothstep(.458,.490,max(edge.x,edge.y));
    float grain=fract(sin(dot(floor(uv*34.0),vec2(43.778,12.483)))*2358.236);
    float row=fract(sin(dot(floor(uv/cell),vec2(87.486,17.511)))*856.450);
    ALBEDO=paint.rgb*(.943+.057*grain+.042*row-(1.0-stone)*joints);
    ROUGHNESS=.93;
}
"""

var _sills: Array[Vector3] = []
var _street_y: float
var _platform_y: float
var _room_center: float
var _front: float
var _back := -.98
var _hall_x: float
var _body: StaticBody3D
var _materials := {}
var _batches := {}


class Door extends AuthoredStreetLink:
    func bind(entry: Dictionary,point: Vector3,out: Vector3,route: PackedVector3Array) -> void:
        _street = point
        _out = out
        _path = route
        _half_width = 1.12
        set_meta("official_id",String(entry.id))
        set_meta("official_kind",entry.kind)
        set_meta("official_latitude",entry.lat)
        set_meta("official_longitude",entry.lon)
        set_meta("modeled_geometry","newkirk-plaza-shared-headhouse")
        set_meta("apron_offset_m",0.0)

    func street_hole() -> Array: return []


func build(frame: Transform3D,sills: Array[Vector3],platform_y: float) -> void:
    global_transform = frame
    _sills = sills
    _platform_y = platform_y
    _street_y = (_sills[0].y+_sills[1].y)*.5
    _room_center = (_sills[0].z+_sills[1].z)*.5
    _hall_x = (_sills[0].x+_sills[1].x)*.5
    _front = _room_center-3.28
    _body = StaticBody3D.new()
    _body.name = "PublicLobbyAndPlatformStairs"
    _body.collision_layer = 1
    _body.collision_mask = 0
    add_child(_body)
    _rooms()
    _fare_and_map()
    _roof()
    for i in 2:
        _frontage(i)
        var side := -1 if i==0 else 1
        _flight(side)
    _draw_batches()
    var light := OmniLight3D.new()
    light.position = Vector3(_hall_x,_street_y+2.2,_room_center)
    light.light_color = Color("#f3ead6")
    light.light_energy = .72
    light.omni_range = 9.0
    light.distance_fade_enabled = true
    light.distance_fade_begin = 16.0
    light.distance_fade_length = 8.0
    add_child(light)


func door(entry: Dictionary) -> Door:
    var i := STREET_DOORS.find(String(entry.id))
    var side := -1 if i==0 else 1
    var route := platform_walk(side)
    route.reverse()
    route.append(to_global(_sills[i]))
    var link := Door.new()
    link.name = "PublicDoorEast" if i==0 else "PublicDoorWest"
    add_child(link)
    link.bind(entry,to_global(_sills[i]),global_basis.x*side,route)
    return link


func platform_walk(side: int) -> PackedVector3Array:
    var x := side*STAIR_X
    var middle_y := (_platform_y+_street_y)*.5
    var points := PackedVector3Array()
    for point in [Vector3(_hall_x,_street_y,_room_center),Vector3(_hall_x,_street_y,-.42),
            Vector3(x,_street_y,-.42),Vector3(x,middle_y,(FLIGHT_BREAK+FLIGHT_RESUME)*.5),
            Vector3(x,_platform_y,STAIR_BOTTOM+.93)]:
        points.append(to_global(point))
    return points


func terrain_cuts() -> Array:
    var across := global_basis.x
    var cuts := [
        [to_global(Vector3(_sills[1].x+.015,_street_y,(_front+_back)*.5)),
            across,(_back-_front)*.5+.025,_sills[1].x-_sills[0].x+.045],
        [to_global(Vector3(6.23,_street_y,(_back+STAIR_TOP)*.5)),
            across,(STAIR_TOP-_back)*.5+.024,12.46],
    ]
    for i in 2:
        var side := -1.0 if i==0 else 1.0
        var end := _sills[i]+Vector3(side*1.68,0,0)
        cuts.append([to_global(end),side*across,1.18,1.72])
        cuts.append([to_global(Vector3(side*STAIR_X,_street_y,STAIR_TOP-.025)),
            -global_basis.z,STAIR_HALF+.155,STAIR_BOTTOM-STAIR_TOP+.24])
    return cuts

func blocks_street(target: Vector3) -> bool:
    var p := to_local(target)
    if p.x>_sills[0].x and p.x<_sills[1].x and p.z>_front-.11 and p.z<_back+.14:
        return true
    if p.z>=_back and p.z<STAIR_BOTTOM+.34:
        return absf(absf(p.x)-STAIR_X)<STAIR_HALF+.21
    return false


func _rooms() -> void:
    _slab(_sills[0].x,_sills[1].x,_front,_back,_street_y,FLOOR)
    _slab(-6.24,6.24,_back,STAIR_TOP,_street_y,FLOOR)
    _box(Vector3(_hall_x,_street_y+1.43,_front),Vector3(_sills[1].x-_sills[0].x+.23,2.86,.245),CREAM,true)
    for side: int in [-1,1]:
        var gate := _sills[0 if side<0 else 1].x
        var wall_x := (side*6.26+gate)*.5
        var width := absf(side*6.26-gate)+.055
        _box(Vector3(wall_x,_street_y+1.13,_back),Vector3(width,2.26,.192),CREAM,true)
        _box(Vector3(wall_x,_street_y+2.338,_back),Vector3(width,.189,.20),FOUNDATION)
        _box(Vector3(side*6.26,_street_y+1.13,(_back+STAIR_TOP)*.5),
            Vector3(.19,2.26,STAIR_TOP-_back),CREAM,true)
    # The two gaps in this screen are the only exits from the paid bridge to the stairs.
    _box(Vector3(0,_street_y+.465,STAIR_TOP-.057),Vector3(8.14,.93,.128),FOUNDATION,true)
    for pane in 7:
        var x := 1.135*(pane-3)
        _box(Vector3(x,_street_y+1.63,STAIR_TOP-.057),Vector3(1.09,1.31,.041),GLASS,true)
        _box(Vector3(x-.56,_street_y+1.64,STAIR_TOP-.053),Vector3(.061,1.51,.11),STEEL)
    _box(Vector3(0,_street_y+2.343,STAIR_TOP-.057),Vector3(8.14,.093,.126),STEEL)
    _box(Vector3(0,_street_y+.935,STAIR_TOP-.057),Vector3(8.14,.069,.126),STEEL)
    _label(Vector3(_hall_x,_street_y+2.13,_room_center-3.143),0.0,"Newkirk Plaza",.22)
    for side: int in [-1,1]:
        var title := "Manhattan" if side<0 else "Brighton Beach & Coney Island"
        _box(Vector3(side*2.78,_street_y+2.15,.475),Vector3(2.42,.54,.040),SIGN)
        _label(Vector3(side*2.78,_street_y+2.27,.444),PI,title,.143)
        _route_disc(Vector3(side*2.78+.14,_street_y+2.013,.442),"B",Color("#f67b23"),PI)
        _route_disc(Vector3(side*2.78-.16,_street_y+2.013,.442),"Q",Color("#f5cd37"),PI)


func _fare_and_map() -> void:
    var z := (_room_center+_back)*.5
    for offset: float in [-2.23,-1.36,1.36,2.23]:
        var x := _hall_x+offset
        _box(Vector3(x,_street_y+.503,z),Vector3(.33,1.006,.79),STAINLESS,true)
        _box(Vector3(x,_street_y+1.008,z),Vector3(.37,.077,.83),STEEL)
        _box(Vector3(x,_street_y+1.07,z-.25),Vector3(.139,.058,.18),SIGN)
        _box(Vector3(x,_street_y+1.102,z-.25),Vector3(.083,.006,.106),Color("#92aa9c"))
        for step in 3:
            var side := signf(offset)
            var arm := Basis(Vector3.RIGHT,float(step)*TAU/3.0)
            _box(Vector3(x+side*.22,_street_y+.736,z)+arm.z*.162,
                Vector3(.047,.047,.37),STAINLESS,false,arm)
    var map_board := Vector3(_hall_x+2.56,_street_y+1.57,_front+.146)
    _box(map_board,Vector3(.76,1.07,.063),STEEL)
    _box(map_board+Vector3.BACK*.036,Vector3(.665,.994,.014),CREAM)
    _label(map_board+Vector3(0,.36,.047),0.0,"B  Q   Service",.109)
    for rail in 2:
        for stop in 6:
            _box(map_board+Vector3(-.166+rail*.23,-.32+stop*.105,.052),
                Vector3(.063,.063,.011),Color("#f5cd37") if rail else Color("#f67b23"))


func _roof() -> void:
    var width := _sills[1].x-_sills[0].x
    var run := (_back-_front)*.5
    var eaves := _street_y+2.83
    var roof_pitch := .24
    var span := Vector2(run,.81).length()
    for side: float in [-1.0,1.0]:
        var z := (_front+_back)*.5+side*run*.5
        var slope := Basis(Vector3.RIGHT,side*roof_pitch)
        _box(Vector3(_hall_x,eaves+.411,z),Vector3(width+.62,.12,span+.29),FOUNDATION,false,slope)
    _box(Vector3(_hall_x,eaves+.87,(_front+_back)*.5),Vector3(width+.64,.122,.12),FOUNDATION)
    for x: float in [_hall_x-1.25,_hall_x+.76]:
        _box(Vector3(x,eaves+.408,(_front+_back)*.5+.71),
            Vector3(1.18,.109,.59),GLASS,false,Basis(Vector3.RIGHT,.24))
    for side: int in [-1,1]:
        var x := _sills[0 if side<0 else 1].x
        var z := (_front+_back)*.5
        var builder := SurfaceTool.new()
        builder.begin(Mesh.PRIMITIVE_TRIANGLES)
        builder.set_normal(Vector3(side,0,0))
        builder.add_vertex(Vector3(x,eaves,z-side*run))
        builder.add_vertex(Vector3(x,eaves,z+side*run))
        builder.add_vertex(Vector3(x,eaves+.805,z))
        builder.set_material(_material(CREAM))
        var gable := MeshInstance3D.new()
        gable.mesh = builder.commit()
        add_child(gable)
    _box(Vector3(0,_street_y+2.505,(_back+STAIR_TOP)*.5),
        Vector3(12.66,.184,STAIR_TOP-_back+.24),FOUNDATION,true)
    _box(Vector3(0,_street_y+2.603,_back-.17),
        Vector3(12.68,.184,.286),CREAM)


func _frontage(i: int) -> void:
    var p := _sills[i]
    var side := -1.0 if i==0 else 1.0
    for interval: Vector2 in [Vector2(_front,p.z-1.15),Vector2(p.z+1.15,_back)]:
        var z := .5*(interval.x+interval.y)
        var length := interval.y-interval.x
        _box(Vector3(p.x,_street_y+1.52,z),Vector3(.22,2.56,length+.025),CREAM,true)
        _box(Vector3(p.x,_street_y+.14,z),Vector3(.24,.32,length+.032),FOUNDATION,true)
    for post: float in [-1.15,1.15]:
        _box(Vector3(p.x+side*.075,_street_y+1.072,p.z+post),Vector3(.22,2.23,.092),STEEL,true)
    _box(Vector3(p.x,_street_y+2.614,p.z),Vector3(.252,.42,2.35),CREAM,true)
    _box(Vector3(p.x+side*.126,_street_y+2.37,p.z),Vector3(.031,.44,2.21),SIGN)
    _label(Vector3(p.x+side*.149,_street_y+2.39,p.z+side*.27),side*PI*.5,"Newkirk Plaza",.177)
    _route_disc(Vector3(p.x+side*.150,_street_y+2.365,p.z-side*.60),"B",Color("#f67b23"),side*PI*.5)
    _route_disc(Vector3(p.x+side*.150,_street_y+2.365,p.z-side*.899),"Q",Color("#f5cd37"),side*PI*.5)
    _box(p+Vector3(side*.84,-.125,0),Vector3(1.80,.242,2.42),FOUNDATION,true)
    for z in range(-4,5):
        for r in 6:
            var herring := (.5 if z%2==0 else 0.0)*.286
            var depth := .13+r*.257+herring
            _box(p+Vector3(side*depth,-.007,z*.253),Vector3(.247,.014,.244),
                PAVERS.lightened(.023*(posmod(z+2*r,3)-1)))
    _box(p+Vector3(0,.004,0),Vector3(.16,.015,2.28),STEEL)
    if i==0:
        _box(Vector3(p.x+side*.123,_street_y+1.53,p.z-2.04),Vector3(.041,.54,.73),FOUNDATION)
        _label(Vector3(p.x+side*.152,_street_y+1.51,p.z-2.04),side*PI*.5,"1908",.13)
    var lamp := p+Vector3(side*.47,0,1.77)
    _box(lamp+Vector3.UP*1.15,Vector3(.12,2.30,.12),STEEL)
    var globe := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = .174
    sphere.height = .32
    sphere.radial_segments = 12
    sphere.rings = 6
    globe.mesh = sphere
    globe.material_override = _material(Color("#6e996a"))
    globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    globe.position = lamp+Vector3.UP*2.42
    add_child(globe)


func _flight(side: int) -> void:
    var x := side*STAIR_X
    var middle_y := (_street_y+_platform_y)*.5
    _ramp(x,STAIR_TOP,FLIGHT_BREAK,_street_y,middle_y)
    _ramp(x,FLIGHT_RESUME,STAIR_BOTTOM,middle_y,_platform_y)
    _slab(x-STAIR_HALF,x+STAIR_HALF,FLIGHT_BREAK,FLIGHT_RESUME,middle_y,FLOOR)
    # Plaza fencing keeps the public terrace clear of the open stairwells.
    for hand: int in [-1,1]:
        var edge := x+hand*(STAIR_HALF+.095)
        var z := .5*(STAIR_TOP+STAIR_BOTTOM)
        var length := STAIR_BOTTOM-STAIR_TOP
        _box(Vector3(edge,_street_y+1.31,z),Vector3(.082,.067,length),STEEL,true)
        _box(Vector3(edge,_street_y+.18,z),Vector3(.069,.055,length),STEEL)
        for post in 16:
            _box(Vector3(edge,_street_y+.668,lerpf(STAIR_TOP,STAIR_BOTTOM,float(post)/15)),
                Vector3(.065,1.31,.065),STEEL)
    _box(Vector3(x,_street_y+.65,STAIR_BOTTOM+.084),Vector3(1.90,1.30,.092),STEEL,true)
    for hand: int in [-1,1]:
        var edge := x+hand*(STAIR_HALF+.131)
        _box(Vector3(edge,_street_y-.318,(STAIR_TOP+STAIR_BOTTOM)*.5),
            Vector3(.171,.62,STAIR_BOTTOM-STAIR_TOP),FOUNDATION)
    _box(Vector3(x,_street_y-.34,STAIR_BOTTOM+.098),Vector3(1.94,.6,.20),FOUNDATION)


func _ramp(x: float,a: float,b: float,high: float,low: float) -> void:
    var run := b-a
    var rise := high-low
    var slope := Basis(Vector3.RIGHT,atan2(rise,run))
    var center := Vector3(x,(high+low)*.5,(a+b)*.5)
    var ramp_span := Vector2(run,rise).length()
    _solid(center-slope.y*.069,Vector3(2*STAIR_HALF,.138,ramp_span+.024),slope)
    var steps := ceili(rise/.164)
    for i in steps:
        var t := (float(i)+.5)/steps
        var y := lerpf(high,low,t)
        var z := lerpf(a,b,t)
        _box(Vector3(x,y-.076,z),Vector3(2*STAIR_HALF,.153,run/steps+.006),FLOOR)
        _box(Vector3(x,y+.003,z+run/steps*.436),Vector3(1.59,.008,.025),STAIR_EDGE)
    for hand: int in [-1,1]:
        var edge := x+hand*STAIR_HALF
        _box(center+Vector3(hand*(STAIR_HALF+.053),-.137,0),
            Vector3(.158,.292,ramp_span),STEEL,false,slope)
        _box(center+Vector3(hand*STAIR_HALF,.91,0),Vector3(.057,.061,ramp_span),STEEL,true,slope)
        _box(center+Vector3(hand*STAIR_HALF,.345,0),Vector3(.067,.061,ramp_span),STEEL,false,slope)
        for post in 5:
            var t := float(post)/4
            _box(Vector3(edge,lerpf(high,low,t)+.48,lerpf(a,b,t)),Vector3(.073,.96,.073),STEEL,true)


func _slab(a: float,b: float,c: float,d: float,y: float,finish: Color) -> void:
    _box(Vector3((a+b)*.5,y-.111,(c+d)*.5),Vector3(b-a,.222,d-c),finish,true)


func _label(at: Vector3,yaw: float,title: String,height: float) -> void:
    var text := Label3D.new()
    text.text = title
    text.font_size = 38
    text.outline_size = 0
    text.pixel_size = height/38.0
    text.no_depth_test = false
    text.position = at
    text.rotation.y = yaw
    add_child(text)


func _route_disc(at: Vector3,route: String,color: Color,yaw: float) -> void:
    var disk := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = .126
    cylinder.bottom_radius = .126
    cylinder.height = .017
    cylinder.radial_segments = 24
    disk.mesh = cylinder
    disk.material_override = _material(color)
    disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    disk.position = at
    var face := Basis(Vector3.UP,yaw)
    disk.basis = face*Basis(Vector3.RIGHT,PI*.5)
    add_child(disk)
    _label(at+face.z*.015,yaw,route,.165)


func _material(color: Color) -> Material:
    if not _materials.has(color):
        if color in [CREAM,FOUNDATION,FLOOR]:
            var mat := ShaderMaterial.new()
            mat.shader = Shader.new()
            mat.shader.code = SURFACE_TINT
            mat.set_shader_parameter("paint",color)
            mat.set_shader_parameter("joints",.062 if color==CREAM else .16)
            _materials[color] = mat
            return mat
        var mat := StandardMaterial3D.new()
        mat.albedo_color = color
        mat.roughness = .88
        _materials[color] = mat
    return _materials[color]


func _box(at: Vector3,size: Vector3,color: Color,solid := false,box_basis := Basis.IDENTITY) -> void:
    if not _batches.has(color): _batches[color] = []
    _batches[color].append(Transform3D(box_basis.scaled_local(size),at))
    if solid: _solid(at,size,box_basis)


func _draw_batches() -> void:
    for color: Color in _batches:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        var box := BoxMesh.new()
        box.size = Vector3.ONE
        box.material = _material(color)
        batch.mesh = box
        var instances: Array = _batches[color]
        batch.instance_count = instances.size()
        for i in instances.size():
            batch.set_instance_transform(i,instances[i])
        var node := MultiMeshInstance3D.new()
        node.multimesh = batch
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if color==CREAM else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
    _batches.clear()


func _solid(at: Vector3,size: Vector3,box_basis: Basis) -> void:
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collider.shape = shape
    collider.transform = Transform3D(box_basis,at)
    _body.add_child(collider)
