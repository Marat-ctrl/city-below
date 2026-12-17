extends "res://scripts/r142_ride.gd"
## Optional proving run. Share the existing four cars and bogie equations with the
## oval, but use an open path, with the consist centred at each station.
var route: Curve3D
var departure: float
var arrival: float
var forward_view := false
var readout: Label

func _ready() -> void:
    var railway := $"../Railway"
    route = railway.uptown
    var half_consist := 1.5 * CAR_SPACING
    departure = route.get_closest_offset($"../SouthFerry/EastTrack".global_position) + half_consist
    arrival = route.get_closest_offset($"../RectorSt/UptownTrack".global_position) + half_consist
    progress = departure
    _create_consist()
    _place_cars()
    orbit_yaw = deg_to_rad(154)
    orbit_pitch = deg_to_rad(24)
    orbit_distance = 21
    camera.far = 1050
    camera.near = 0.08
    _place_camera(1)
    camera.make_current()
    var ui := CanvasLayer.new()
    add_child(ui)
    readout = Label.new()
    ui.add_child(readout)
    readout.position = Vector2(22,16)
    readout.add_theme_color_override("font_outline_color", Color(0.06,0.07,0.09))
    readout.add_theme_constant_override("outline_size",6)
    _show_speed()
    active = true

func _track_point(meters: float) -> Vector3:
    # The R142 prototype was built on the oval with rail tops at +90 mm.
    return route.sample_baked(meters) - Vector3.UP*0.09

func drive_step(delta: float, throttle: float, braking: bool) -> void:
    if progress >= arrival or (speed == 0.0 and throttle <= 0.0): return
    var remaining := arrival-progress
    var acceleration := -2.0 if braking else (1.15 if throttle > 0 else -0.18)
    var stop_limit := sqrt(2.0 * 1.35 * remaining)
    speed = minf(stop_limit, clampf(speed + acceleration*delta, 0, MAX_SPEED))
    progress = minf(arrival,progress+speed*delta)
    if progress >= arrival: speed = 0
    _place_cars()

func _place_camera(weight: float) -> void:
    if not forward_view:
        super._place_camera(weight)
        return
    var cab := cars[0]
    camera.global_position = cab.global_position + cab.global_basis.z*8.15 + Vector3.UP*2.39
    camera.look_at(_track_point(progress+23.0) + Vector3.UP*1.95)

func switch_view() -> void:
    forward_view = not forward_view
    _place_camera(1)

func nearer_rector() -> bool:
    return progress >= (departure+arrival)*0.5

func _show_speed() -> void:
    var destination := "Rector St   ·   %d м" % roundi(arrival-progress) if progress < arrival else "Rector St   ·   Прибытие"
    readout.text = "%s     %d км/ч\nW / S — тяга и тормоз    V — вид    Tab — вагон    T — завершить тест" % [destination,roundi(speed*3.6)]
