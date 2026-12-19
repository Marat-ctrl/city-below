extends WorldEnvironment
const Surfaces := preload("res://scripts/line_1/surfaces.gd")
const Car := preload("res://scripts/trains/r62a_car.gd")

@onready var sun: DirectionalLight3D = $"../Sun"
@onready var sf: Node3D = $"../SouthFerry"
@onready var rc: Node3D = $"../RectorSt"
@onready var ride := $"../R62A"
@onready var full_route := get_node_or_null("../FullLine1")
@onready var daylight := environment.sky

var south_deck: MeshInstance3D
var rector_deck: MeshInstance3D
var beam := SpotLight3D.new()
var desk: OmniLight3D
var underground := Sky.new()

func _ready() -> void:
    south_deck = Surfaces.apply(sf)
    rector_deck = Surfaces.apply(rc)
    underground.sky_material = ShaderMaterial.new()
    underground.sky_material.shader = preload("res://materials/concourse.gdshader")
    underground.process_mode = Sky.PROCESS_MODE_QUALITY
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_sky_contribution = 0
    environment.fog_enabled = true
    environment.fog_sky_affect = 0
    environment.fog_sun_scatter = 0
    _station_lights()
    _train_lights()

func _station_lights() -> void:
    var layout = $"../Railway".layout
    for i in range(-31,32):
        for side: int in [-1,1]:
            var energy := 1.25 + .16 * sin(1.7*i + side)
            _pool(layout.sf_point(i*3.048,2.66*side)+Vector3.UP*4.08,Color("fff4e8"),energy,5.75)
    for i in range(-16,17):
        for side: int in [-1,1]:
            var energy := 1.64 + .18 * sin(2.4*i + side)
            _pool(rc.to_global(Vector3(side*4.95,3.58,(i+.5)*4.572)),Color("fff3e1"),energy,5.95)
    for at in [Vector2(-62,11.8),Vector2(-70,12.7),Vector2(3,7.6),
               Vector2(9,8.0),Vector2(52,10.0),Vector2(59,10.4)]:
        _pool(layout.sf_point(at.x,0)+Vector3.UP*at.y,Color("fff2e3"),1.82,6.7)
    for x in [-5.865,5.865]:
        for s in [-76,-81,75,80]:
            _pool(rc.to_global(Vector3(x,7.42,-s)),Color("fff4db"),1.69,5.8)
    _pool(rc.to_global(Vector3(9.605,7.42,77.3)),Color("fff4db"),1.69,5.8)
    _pool(rc.to_global(Vector3(-8.27,7.27,-10)),Color("fff4db"),2.05,5.9)

func _train_lights() -> void:
    add_child(beam)
    beam.spot_range = 43
    beam.spot_angle = 33
    beam.spot_attenuation = .98
    beam.spot_angle_attenuation = 1.56
    beam.light_color = Color("ffedcc")
    beam.light_energy = 9.0
    beam.light_specular = .34
    desk = _pool(Vector3.ZERO, Color("ffe4bc"), .38, 1.28)
    desk.light_size = .02
    desk.light_specular = .17
    desk.light_cull_mask = Car.CABIN_LAYER
    for car in ride.cars:
        for i in range(-2,3):
            var lamp := _pool(Vector3(0,2.86,i*2.88),Color("f0f4d0"),.66,3.47)
            lamp.reparent(car,false)
            lamp.light_cull_mask = Car.CABIN_LAYER
            lamp.light_specular = .018
            lamp.light_size = .024

func _pool(p: Vector3, tint: Color, power: float, radius: float) -> OmniLight3D:
    var lamp := OmniLight3D.new()
    lamp.position = p
    lamp.light_color = tint
    lamp.light_energy = power
    lamp.omni_range = radius
    lamp.light_specular = .23
    lamp.light_size = .058
    lamp.distance_fade_enabled = true
    lamp.distance_fade_begin = 54
    lamp.distance_fade_length = 25
    add_child(lamp)
    return lamp

func _process(_delta: float) -> void:
    var cam := get_viewport().get_camera_3d()
    if not cam: return
    var p := cam.global_position
    var ferry := 1.0 - smoothstep(163.0,465.0,-p.z)
    var exterior_y := lerpf(8.44,14.55,ferry)
    var outdoor := smoothstep(exterior_y-1.74,exterior_y+.99,p.y)
    var route_daylight := -1.0
    if full_route:
        route_daylight = full_route.station_daylight_at(p)
    if route_daylight >= 0.0:
        outdoor = route_daylight
    cam.far = lerpf(250,1450,outdoor)
    var tunnel := tunnel_factor(p)
    _platform_shade()
    var lead: Node3D = ride.cars[ride.lead_index()]
    desk.global_position = lead.to_global(Vector3(.76, 2.53, -6.64))
    beam.global_transform = lead.global_transform * Transform3D(Basis(Vector3.RIGHT,-.117),Vector3(0,1.24,-7.86))
    sun.visible = outdoor > 0
    sun.light_energy = outdoor*1.18
    _reflections(p, tunnel, outdoor, route_daylight >= 0.0)
    var bounce := Color("ded7ce").lerp(Color("a9b5c3"),tunnel)
    environment.ambient_light_color = bounce.lerp(Color("dce6f6"),outdoor)
    environment.ambient_light_energy = lerpf(lerpf(.16,.095,tunnel),.86,outdoor)
    environment.fog_light_color = Color("272f39").lerp(Color("c3d6e5"),outdoor)
    environment.fog_density = lerpf(.0031,.009,tunnel) if outdoor==0 else lerpf(.0031,.00097,outdoor)

func _platform_shade() -> void:
    var train := Vector4(ride.progress - ride.departure, smoothstep(0, 1, ride.door_amount),
        ride.PITCH, ride.cars.size() * ride.PITCH * 0.5)
    south_deck.set_instance_shader_parameter("train", train)
    train.x = ride.progress - ride.arrival
    rector_deck.set_instance_shader_parameter("train", train)

func _reflections(p: Vector3, tunnel: float, outdoor: float, is_extended: bool) -> void:
    # The upper landing sees daylight before the stairs are in direct sun.
    var street := outdoor > 0.02 or (not is_extended and p.y > (11.4 if p.z > -180.0 else 5.42))
    environment.sky = daylight if street else underground
    var yaw := lerp_angle(sf.rotation.y, rc.rotation.y, smoothstep(122, 341, -p.z))
    environment.sky_rotation = Vector3.ZERO if street else Vector3.UP * yaw
    environment.background_energy_multiplier = lerpf(.85, 1, outdoor) if street else lerpf(.93,.235,tunnel)

func tunnel_factor(p: Vector3) -> float:
    return smoothstep(86,110,-sf.to_local(p).z)*smoothstep(74,98,rc.to_local(p).z)*(1-smoothstep(4,8,p.y))
