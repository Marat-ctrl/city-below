extends WorldEnvironment
## Local light pools are stationary. Only eye adaptation and the headlight follow the ride.
@onready var sun: DirectionalLight3D = $"../Sun"
@onready var sf: Node3D = $"../SouthFerry"
@onready var rc: Node3D = $"../RectorSt"
@onready var ride := $"../R62A"
var beam := SpotLight3D.new()

func _ready() -> void:
    var layout = $"../Railway".layout
    for i in range(-15,16):
        for side: int in [-1,1]:
            _pool(layout.sf_point(i*6.096,2.52*side)+Vector3.UP*3.93,Color("fff0d9"),1.7,6.45)
    for i in range(-16,17):
        for side: int in [-1,1]:
            _pool(rc.to_global(Vector3(side*4.83,3.54,i*4.572)),Color("edf7ff"),1.43,5.75)
    for s in [-62,-68,3,9,49,55]:
        _pool(layout.sf_point(s,0)+Vector3.UP*7.58,Color("fff2e3"),1.82,6.7)
    for x in [-5.865,5.865]:
        for s in [-76,-81,75,80]:
            _pool(rc.to_global(Vector3(x,7.42,-s)),Color("fff4db"),1.69,5.8)
    _pool(rc.to_global(Vector3(9.605,7.42,77.3)),Color("fff4db"),1.69,5.8)
    _pool(rc.to_global(Vector3(-8.27,7.27,-10)),Color("fff4db"),2.05,5.9)
    add_child(beam)
    beam.spot_range = 43
    beam.spot_angle = 33
    beam.spot_attenuation = .98
    beam.spot_angle_attenuation = 1.56
    beam.light_color = Color("ffedcc")
    beam.light_energy = 9.0
    beam.light_specular = .34
    for car in ride.cars:
        for i in [-5,0,5]:
            var lamp := _pool(Vector3(0,2.91,i),Color("fff3dc"),.78,3.75)
            lamp.reparent(car,false)
            lamp.light_specular = .16
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_sky_contribution = 0
    environment.fog_enabled = true
    environment.fog_sky_affect = 0
    environment.fog_sun_scatter = 0

func _pool(p: Vector3, tint: Color, power: float, radius: float) -> OmniLight3D:
    var lamp := OmniLight3D.new()
    lamp.position = p
    lamp.light_color = tint
    lamp.light_energy = power
    lamp.omni_range = radius
    lamp.light_specular = .36
    lamp.distance_fade_enabled = true
    lamp.distance_fade_begin = 54
    lamp.distance_fade_length = 25
    add_child(lamp)
    return lamp

func _process(_delta: float) -> void:
    var cam := get_viewport().get_camera_3d()
    if not cam: return
    var p := cam.global_position
    var outdoor := smoothstep(6.7,9.43,p.y)
    cam.far = lerpf(250,1450,outdoor)
    var tunnel := tunnel_factor(p)
    var lead: Node3D = ride.cars[ride.lead_index()]
    beam.global_transform = lead.global_transform * Transform3D(Basis(Vector3.RIGHT,-.117),Vector3(0,1.24,-7.86))
    sun.visible = outdoor > 0
    sun.light_energy = outdoor*1.18
    environment.ambient_light_color = Color("dce6f6").lerp(Color("acbbce"),tunnel)
    environment.ambient_light_energy = lerpf(lerpf(.435,.112,tunnel),.86,outdoor)
    environment.fog_light_color = Color("272f39").lerp(Color("c3d6e5"),outdoor)
    environment.fog_density = lerpf(.0031,.009,tunnel) if outdoor==0 else lerpf(.0031,.00097,outdoor)

func tunnel_factor(p: Vector3) -> float:
    return smoothstep(86,110,-sf.to_local(p).z)*smoothstep(74,98,rc.to_local(p).z)*(1-smoothstep(4,8,p.y))
