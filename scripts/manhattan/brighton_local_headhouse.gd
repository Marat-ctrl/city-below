extends Node3D

const AuthoredStreetLink := preload("res://scripts/manhattan/authored_street_link.gd")
const Newkirk := preload("res://scripts/manhattan/newkirk_headhouse.gd")
const PINS := {"D29":"row-qscj.yahi-zvz9","D30":"row-3e35.avf3~66ye"}
const HOUSE_HALF := 3.56
const HOUSE_END := 5.38
const DOOR_X := 1.13
const DOOR_HALF := .64
const CROSSING := 3.61
const BRIDGE_HALF := .91
const FLIGHT_X := 8.66
const FLIGHT_HALF := .79
const LANDING_HALF := 1.10
const LOWER_RUN := 8.15
const CLEARANCE := 14.25
const CREAM := Color("#c3b596")
const LIMESTONE := Color("#a7a090")
const TERRACOTTA := Color("#8c543b")
const TILE := Color("#bdb5a5")
const FLOOR := Color("#8b897b")
const WOOD := Color("#9b754b")
const DARK := Color("#25332b")
const GLASS := Color("#8eaaa6")
const BRONZE := Color("#a37d48")

var _body: StaticBody3D
var _station: String
var _sill: Vector3
var _platform_y: float
var _south: float
var _intermediate: float
var _ink: Color
var _batches := {}
var _materials := {}


class Door extends AuthoredStreetLink:
    func bind(row: Dictionary,site: Vector3,north: Vector3,heading: PackedVector3Array) -> void:
        _street = site
        _out = north
        _path = heading
        set_meta("official_id",String(row.id))
        set_meta("official_kind",row.kind)
        set_meta("official_latitude",row.lat)
        set_meta("official_longitude",row.lon)
        set_meta("modeled_geometry","brighton-local-headhouse")
        set_meta("apron_offset_m",0.0)

    func street_hole() -> Array: return []

    func _crossed(inward: Vector3,outward: Vector3) -> bool:
        var inner := (inward-_street).dot(_out)
        var outer := (outward-_street).dot(_out)
        if inner>=0 or outer<0 or outer-inner<.003: return false
        var on_plane := inward.lerp(outward,-inner/(outer-inner))-_street
        var across := absf(on_plane.dot(Vector3.UP.cross(_out)))
        return absf(across-DOOR_X)<DOOR_HALF-.252 and absf(on_plane.y)<.29


static func supports(id: String) -> bool: return PINS.has(id)


func build(id: String,frame: Transform3D,sill: Vector3,north: Vector3,platform_y: float) -> void:
    _station = id
    global_transform = frame
    _sill = to_local(sill)
    _platform_y = platform_y
    _intermediate = platform_y+(_sill.y-platform_y)*.51
    _south = -signf(north.dot(global_basis.z))
    _ink = Color("#516754") if id=="D29" else Color("#3d5768")
    _body = StaticBody3D.new()
    _body.name = "PublicHouseAndStairs"
    _body.collision_layer = 1
    _body.collision_mask = 0
    add_child(_body)
    _house()
    _bridge_frame()
    _hipped_roof()
    _fare_control()
    for side: int in [-1,1]:
        _lobby_wing(side)
        for branch: int in [-1,1]: _lower_flight(side,branch)
    _draw_batches()
    var light := OmniLight3D.new()
    light.position = _loc(0,_sill.y+2.10,2.15)
    light.light_color = Color("#f2e1c4")
    light.light_energy = .73
    light.omni_range = 7.0
    light.distance_fade_enabled = true
    light.distance_fade_begin = 14.0
    light.distance_fade_length = 9.0
    add_child(light)


func door(row: Dictionary) -> Door:
    var link := Door.new()
    link.name = "StationHouseThreshold"
    add_child(link)
    var path := platform_walk(-1,-1)
    path.reverse()
    path.append(street_openings()[0])
    path.append(street_openings()[0]+_north()*.37)
    path.append(to_global(_sill)+_north()*.37)
    path.append(to_global(_sill))
    link.bind(row,to_global(_sill),_north(),path)
    return link


func _north() -> Vector3: return -_south*global_basis.z


func _loc(x: float,y: float,depth: float) -> Vector3:
    return Vector3(x,y,_sill.z+depth*_south)


func street_openings() -> PackedVector3Array:
    return PackedVector3Array([
        to_global(_sill-Vector3(DOOR_X,0,0)),to_global(_sill+Vector3(DOOR_X,0,0))])


func platform_walk(side: int,branch: int) -> PackedVector3Array:
    var x := side*FLIGHT_X
    var points := PackedVector3Array()
    for local: Vector3 in [_loc(0,_sill.y,1.53),_loc(0,_sill.y,CROSSING),
            _loc(side*2.98,_sill.y,CROSSING),_loc(x,_intermediate,CROSSING),
            _loc(x,_platform_y,CROSSING+branch*(LANDING_HALF+LOWER_RUN+.78))]:
        points.append(to_global(local))
    return points


func terrain_cuts() -> Array:
    var cuts := [[to_global(_loc(0,_sill.y,-.02)),_north(),HOUSE_HALF-.015,HOUSE_END+.04]]
    for side: int in [-1,1]:
        cuts.append([to_global(_loc(side*(FLIGHT_X+.83),_sill.y,CROSSING)),
            side*global_basis.x,BRIDGE_HALF+.11,FLIGHT_X-2.62])
        for flight: int in [-1,1]:
            cuts.append([to_global(_loc(side*FLIGHT_X,_sill.y,CROSSING-flight*.095)),
                flight*_north(),FLIGHT_HALF+.071,LANDING_HALF+LOWER_RUN+.18])
    return cuts


func blocks_street(target: Vector3) -> bool:
    var p := to_local(target)
    var depth := (p.z-_sill.z)*_south
    if absf(p.x)<HOUSE_HALF+.06 and depth>=0.0 and depth<HOUSE_END+.08: return true
    if absf(depth-CROSSING)<BRIDGE_HALF+.10 and absf(p.x)<FLIGHT_X+FLIGHT_HALF: return true
    return absf(absf(p.x)-FLIGHT_X)<FLIGHT_HALF+.12 and absf(depth-CROSSING)<LANDING_HALF+LOWER_RUN+.12


func _house() -> void:
    var y := _sill.y
    _floor(-HOUSE_HALF,HOUSE_HALF,0.0,HOUSE_END,y,FLOOR)
    var open := [Vector2(-HOUSE_HALF,_sill.x-DOOR_X-DOOR_HALF),
        Vector2(_sill.x-DOOR_X+DOOR_HALF,_sill.x+DOOR_X-DOOR_HALF),
        Vector2(_sill.x+DOOR_X+DOOR_HALF,HOUSE_HALF)]
    for span: Vector2 in open:
        _box(_loc((span.x+span.y)*.5,y+1.25,0),Vector3(span.y-span.x,2.50,.30),CREAM,true)
        _box(_loc((span.x+span.y)*.5,y+.108,-.014),Vector3(span.y-span.x,.22,.34),LIMESTONE)
    _box(_loc(0,y+2.62,0),Vector3(HOUSE_HALF*2,.52,.31),CREAM,true)
    for side: int in [-1,1]:
        var gap := _sill.x+side*DOOR_X
        for jamb: int in [-1,1]:
            _box(_loc(gap+jamb*(DOOR_HALF+.015),y+1.16,-.083),Vector3(.082,2.32,.126),_ink)
        _box(_loc(gap,y+2.318,-.087),Vector3(2*DOOR_HALF,.086,.137),_ink)
        _box(_loc(gap,y-.108,-.63),Vector3(1.38,.21,1.29),LIMESTONE,true)
        _route(_loc(gap,y+2.485,-.178),_front_yaw())
    var sign := "BEVERLEY ROAD STATION" if _station=="D29" else "CORTELYOU ROAD STATION"
    _label(_loc(0,y+2.899,-.184),_front_yaw(),sign,.214,BRONZE)
    _box(_loc(0,y+.484,HOUSE_END),Vector3(HOUSE_HALF*2,.973,.211),CREAM,true)
    for hand: int in [-1,1]:
        _box(_loc(hand*2.46,y+1.97,HOUSE_END),Vector3(2.18,2.10,.235),CREAM,true)
        var x := hand*HOUSE_HALF
        for segment: Vector2 in [Vector2(0,CROSSING-BRIDGE_HALF),Vector2(CROSSING+BRIDGE_HALF,HOUSE_END)]:
            _box(_loc(x,y+1.51,(segment.x+segment.y)*.5),Vector3(.221,3.04,segment.y-segment.x),CREAM,true)
        _box(_loc(x,y+2.79,CROSSING),Vector3(.218,.52,2*BRIDGE_HALF),CREAM,true)
        _box(_loc(hand*1.28,y+1.80,HOUSE_END-.117),Vector3(.085,1.63,.115),_ink)
    _box(_loc(0,y+1.80,HOUSE_END-.145),Vector3(2.50,1.62,.09),GLASS,true)
    _box(_loc(0,y+1.28,HOUSE_END+.02),Vector3(2.57,.064,.095),_ink)
    _box(_loc(0,y+2.61,HOUSE_END-.123),Vector3(2.58,.132,.104),WOOD)
    for bar in range(-2,3):
        _box(_loc(bar*.419,y+1.83,HOUSE_END+.02),Vector3(.047,1.44,.113),_ink)
    _pediment(y,HOUSE_END+.139)


func _bridge_frame() -> void:
    # The headhouse and crossing road span between the stone abutments.
    var y := _sill.y
    _box(_loc(0,y-.399,-1.62),Vector3(20.71,.411,3.24),LIMESTONE)
    for depth: float in [-3.209,-.34,HOUSE_END-.65]:
        _box(_loc(0,y-.733,depth),Vector3(20.72,.602,.174),_ink)
        for flange: float in [-.305,.299]:
            _box(_loc(0,y-.733+flange,depth),Vector3(20.72,.071,.321),_ink)
        for bent in range(-7,8):
            _box(_loc(bent*1.35,y-.727,depth-.109),Vector3(.067,.56,.139),_ink.darkened(.13))
        for side: int in [-1,1]:
            _box(_loc(side*10.235,y-1.023,depth),Vector3(.448,1.14,.382),LIMESTONE)


func _pediment(y: float,depth: float) -> void:
    var pieces := 14
    for i in pieces:
        var a := PI*i/pieces
        var b := PI*(i+1)/pieces
        var f := _loc(cos(a)*1.25,y+2.55+sin(a)*.67,depth)
        var t := _loc(cos(b)*1.25,y+2.55+sin(b)*.67,depth)
        var dir := t-f
        _box((f+t)*.5,Vector3(dir.length()+.008,.117,.148),WOOD,false,Basis(Vector3.BACK,atan2(dir.y,dir.x)))
    _box(_loc(0,y+2.55,depth),Vector3(2.49,.087,.14),WOOD)


func _hipped_roof() -> void:
    var eave := _sill.y+3.05
    var mesh := SurfaceTool.new()
    mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rim := PackedVector3Array([_loc(-3.91,eave,-.41),_loc(3.91,eave,-.41),
        _loc(3.91,eave,HOUSE_END+.39),_loc(-3.91,eave,HOUSE_END+.39)])
    var ridge := [_loc(-1.52,eave+1.31,HOUSE_END*.5),_loc(1.52,eave+1.31,HOUSE_END*.5)]
    var triangles := [[rim[0],rim[1],ridge[1]],[rim[0],ridge[1],ridge[0]],
        [rim[1],rim[2],ridge[1]],[rim[2],rim[3],ridge[0]],[rim[2],ridge[0],ridge[1]],[rim[3],rim[0],ridge[0]]]
    for triangle: Array in triangles:
        if _south>0: triangle.reverse()
        for vertex: Vector3 in triangle: mesh.add_vertex(vertex)
    mesh.generate_normals()
    var clay := _material(TERRACOTTA) as StandardMaterial3D
    clay.cull_mode = BaseMaterial3D.CULL_DISABLED
    mesh.set_material(clay)
    var roof := MeshInstance3D.new()
    roof.mesh = mesh.commit()
    add_child(roof)
    for depth: float in [-.40,HOUSE_END+.38]:
        _box(_loc(0,eave-.026,depth),Vector3(7.86,.166,.149),_ink)
    for side: int in [-1,1]:
        _box(_loc(side*3.90,eave-.026,HOUSE_END*.5),Vector3(.145,.166,HOUSE_END+.82),_ink)
        var delta := Vector3(-side*2.38,1.31,_south*(HOUSE_END*.5+.41))
        var at := _loc(side*3.91,eave,-.41)+delta*.5
        var basis := Basis.looking_at(delta.normalized(),Vector3.UP)
        _box(at,Vector3(.143,.141,delta.length()),TERRACOTTA,false,basis)
    _box(_loc(0,eave+1.33,HOUSE_END*.5),Vector3(3.14,.118,.177),TERRACOTTA)
    for edge: float in [0.50,2.00,3.50,4.89]:
        _box(_loc(0,eave-.104,edge),Vector3(7.11,.144,.10),WOOD)
    _box(_loc(0,eave-.093,HOUSE_END*.5),Vector3(.072,.151,HOUSE_END-.05),WOOD)
    for x: float in [-1.64,0.0,1.64]:
        _box(_loc(x,eave-.31,2.45),Vector3(.27,.078,.27),Color("#f0deaf"))


func _fare_control() -> void:
    var y := _sill.y
    for x: float in [-2.82,2.82]:
        _box(_loc(x,y+.493,2.22),Vector3(.39,.985,.69),LIMESTONE,true)
        _box(_loc(x,y+.994,2.22),Vector3(.42,.097,.74),DARK)
        _box(_loc(x,y+1.054,1.975),Vector3(.158,.038,.18),GLASS)
        _box(_loc(x,y+1.64,2.63),Vector3(.096,1.28,.11),DARK,true)
    var exit_name := "Exit  Beverley Rd" if _station=="D29" else "Exit  Cortelyou Rd"
    _box(_loc(_sill.x,y+2.451,.186),Vector3(3.54,.31,.063),DARK)
    _label(_loc(_sill.x,y+2.45,.229),_front_yaw()+PI,exit_name,.18,Color.WHITE)
    for side: int in [-1,1]:
        var title := "Manhattan" if side*_south>0 else "Coney Island"
        _box(_loc(side*2.37,y+2.37,CROSSING-.74),Vector3(1.60,.333,.059),DARK)
        _label(_loc(side*2.37,y+2.37,CROSSING-.781),_front_yaw(),title,.147,Color.WHITE)


func _lobby_wing(side: int) -> void:
    var y := _sill.y
    var from := _loc(side*HOUSE_HALF,y,CROSSING)
    var to := _loc(side*FLIGHT_X,_intermediate,CROSSING)
    _stair(from,to,BRIDGE_HALF,.91)
    _floor(side*FLIGHT_X-FLIGHT_HALF,side*FLIGHT_X+FLIGHT_HALF,CROSSING-LANDING_HALF,
        CROSSING+LANDING_HALF,_intermediate,FLOOR)
    var chord := to-from
    var axis := chord.slide(Vector3.UP).normalized()
    var flat := Basis(Vector3.UP.cross(axis),Vector3.UP,axis)
    var seam := chord.normalized()
    var slope := Basis(flat.x,seam.cross(flat.x),seam)
    var mid := (from+to)*.5
    _box(mid+Vector3.UP*2.425,Vector3(2.12,.13,chord.length()+.46),GLASS,false,slope)
    for hand: int in [-1,1]:
        var at := mid+hand*flat.x*.98
        _box(at+Vector3.UP*2.36,Vector3(.08,.12,chord.length()+.43),_ink,false,slope)
        for k in 5:
            var v := from.lerp(to,float(k)/4)+hand*flat.x*.978
            _box(v+Vector3.UP*1.20,Vector3(.074,2.37,.074),_ink)
    var edge := side*(FLIGHT_X+FLIGHT_HALF+.07)
    _box(_loc(edge,_intermediate+.59,CROSSING),Vector3(.117,1.18,2*LANDING_HALF),_ink,true)


func _lower_flight(side: int,branch: int) -> void:
    var x := side*FLIGHT_X
    var start := _loc(x,_intermediate,CROSSING+branch*LANDING_HALF)
    var finish := _loc(x,_platform_y,CROSSING+branch*(LANDING_HALF+LOWER_RUN))
    _stair(start,finish,FLIGHT_HALF)


func _stair(start: Vector3,finish: Vector3,half: float,handrail_end := 0.0) -> void:
    var delta := finish-start
    var through := delta.slide(Vector3.UP).normalized()
    var across := Vector3.UP.cross(through)
    var along := delta.normalized()
    var horizontal := Basis(across,Vector3.UP,through)
    var ramp := Basis(across,along.cross(across),along)
    var center := (start+finish)*.5
    var rise := start.y-finish.y
    var run := delta.slide(Vector3.UP).length()
    var slope := delta.length()
    _solid(center-ramp.y*.064,Vector3(half*2,.128,slope+.055),ramp)
    var count := ceili(rise/.16)
    for i in count:
        var at := start.lerp(finish,(float(i)+.5)/count)
        _box(at-Vector3.UP*.079,Vector3(half*2,.159,run/count+.006),FLOOR,false,horizontal)
        _box(at+through*(run/count*.441),Vector3(half*2-.049,.013,.027),BRONZE,false,horizontal)
    for hand: int in [-1,1]:
        var edge := across*(hand*half)
        _box(center+edge-Vector3.UP*.124,Vector3(.12,.275,slope),_ink,false,ramp)
        var fraction := 1.0-handrail_end/run
        var rail_end := start.lerp(finish,fraction)
        _box((start+rail_end)*.5+edge+Vector3.UP*.951,Vector3(.051,.067,slope*fraction),_ink,true,ramp)
        for j in 5:
            var foot := start.lerp(rail_end,float(j)/4)+edge
            _box(foot+Vector3.UP*.465,Vector3(.065,.93,.065),_ink,true)


func _front_yaw() -> float: return PI if _south>0 else 0.0


func _floor(a: float,b: float,front: float,back: float,y: float,finish: Color) -> void:
    _box(_loc((a+b)*.5,y-.11,(front+back)*.5),Vector3(b-a,.22,back-front),finish,true)


func _label(at: Vector3,yaw: float,message: String,height: float,tint: Color) -> void:
    var label := Label3D.new()
    label.text = message
    label.font_size = 42
    label.outline_size = 0
    label.pixel_size = height/42
    label.position = at
    label.rotation.y = yaw
    label.modulate = tint
    add_child(label)


func _route(at: Vector3,yaw: float) -> void:
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = .131
    cylinder.bottom_radius = .131
    cylinder.height = .031
    cylinder.radial_segments = 24
    var badge := MeshInstance3D.new()
    badge.mesh = cylinder
    badge.material_override = _material(Color("#fccc0a"))
    badge.position = at
    var face := Basis(Vector3.UP,yaw)
    badge.basis = face*Basis(Vector3.RIGHT,PI*.5)
    add_child(badge)
    _label(at+face.z*.018,yaw,"Q",.18,Color("#28241d"))


func _material(color: Color) -> Material:
    if _materials.has(color): return _materials[color]
    if color in [CREAM,LIMESTONE,FLOOR,TILE]:
        var surface := ShaderMaterial.new()
        surface.shader = Shader.new()
        surface.shader.code = Newkirk.SURFACE_TINT
        surface.set_shader_parameter("paint",color)
        surface.set_shader_parameter("joints",.103 if color==CREAM else .147)
        _materials[color] = surface
        return surface
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = .86
    _materials[color] = mat
    return mat


func _box(at: Vector3,size: Vector3,color: Color,solid := false,axes := Basis.IDENTITY) -> void:
    if not _batches.has(color): _batches[color] = []
    _batches[color].append(Transform3D(axes.scaled_local(size),at))
    if solid: _solid(at,size,axes)


func _solid(at: Vector3,size: Vector3,axes: Basis) -> void:
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collider.shape = shape
    collider.transform = Transform3D(axes,at)
    _body.add_child(collider)


func _draw_batches() -> void:
    for color: Color in _batches:
        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        var box := BoxMesh.new()
        box.size = Vector3.ONE
        box.material = _material(color)
        multimesh.mesh = box
        var sites: Array = _batches[color]
        multimesh.instance_count = sites.size()
        for i in sites.size(): multimesh.set_instance_transform(i,sites[i])
        var display := MultiMeshInstance3D.new()
        display.multimesh = multimesh
        display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if color in [CREAM,TERRACOTTA] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(display)
    _batches.clear()
