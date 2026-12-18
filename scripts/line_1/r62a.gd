extends Node3D
## One persistent train. Its chainage is measured at the centre coupling.
const MODELS := preload("res://assets/trains/r62a.glb")
const Car := preload("res://scripts/trains/r62a_car.gd")
const Gauges := preload("res://scripts/trains/cab_gauges.gd")
const PITCH := 15.6464
const NUMBERS := [2411, 2412, 2413, 2414, 2415, 1876, 1877, 1878, 1879, 1880]
const MPH := .44704
# Reference for audio normalization, not a clamp on train velocity.
const MAX_SPEED := 55.0 * MPH
const SERVICE_BRAKE := 2.5 * MPH  # NTSB RAR-90/01, p. 17 (R-62A blended service brake).
const APPROACH_BRAKE := .87
const POWER_JERK := .78
const BRAKE_JERK := .94
const TRACTION_CUT_JERK := 2.85
const DOOR_SECONDS := 1.05
const DEMO_DEPARTURE_METRES := 41.0
const DEMO_TERMINAL_DWELL := 9.0
# Legacy DC traction estimate from the NYCT speed review, not a measured R-62A curve.
const TRACTION_MPH := [0.0, 13.0, 18.0, 23.0, 29.0, 36.0, 43.0, 50.0, 55.0]
const TRACTION_MPH_S := [2.50, 2.50, 1.64, .98, .63, .36, .19, .055, 0.0]
enum View { CAB, EXTERIOR, SALOON }

@export var autonomous_enabled := true

var cars: Array[Car] = []
var route: Curve3D
var departure: float
var arrival: float
var progress: float
var direction := 1
var speed := 0.0
var acceleration := 0.0
var _approaching_stop := false
var _demo_dwell_left := 0.0
var _boarding_enabled := true
var door_amount := 1.0
var doors_open := true
var active := false
var camera := Camera3D.new()
var view := View.CAB
var focus_car := 0
var yaw := 0.0
var pitch := 0.0
var orbit_distance := 4.65
var platform_side := -1
var cab_fov := 73.0
var cab_open := false
var cab_amount := 0.0
var gauges := Gauges.new()

func _ready() -> void:
    route = $"../Railway".uptown
    departure = route.get_closest_offset($"../SouthFerry/EastTrack".global_position)
    arrival = route.get_closest_offset($"../RectorSt/UptownTrack".global_position)
    progress = departure
    if autonomous_enabled:
        _start_demo_departure()
    var models := MODELS.instantiate()
    _materials(models)
    for i in NUMBERS.size():
        var car := Car.new()
        car.name = "R62A_%d" % NUMBERS[i]
        add_child(car)
        var cab := i % 5 == 0 or i % 5 == 4
        car.configure(models.get_node("CarA" if cab else "CarB"), i, -1 if i % 5 == 4 else 1)
        cars.append(car)
    models.free()
    _place_cars()
    add_child(gauges)
    _set_lamps()
    _place_doors()
    _set_boarding(speed == 0.0)
    camera.name = "RideCamera"
    camera.near = 0.035
    camera.far = 1150.0
    add_child(camera)

func _start_demo_departure() -> void:
    doors_open = false
    door_amount = 0.0
    # Run the same acceleration from rest before the consist meshes are built.
    for tick in 900:
        drive_step(1.0 / 60.0, 1.0, false)
        if progress - departure >= DEMO_DEPARTURE_METRES:
            break

func _materials(models: Node3D) -> void:
    var skin: ShaderMaterial = models.get_node("CarA/A_Body").mesh.surface_get_material(0).duplicate()
    var glass := ShaderMaterial.new()
    glass.shader = preload("res://materials/r62a_glass.gdshader")
    for mat in [skin, glass]:
        mat.set_shader_parameter("patina", preload("res://materials/patina.png"))
        mat.set_shader_parameter("platform_view", preload("res://materials/platform_reflection.png"))
        mat.set_shader_parameter("south_from_world", $"../SouthFerry".global_transform.affine_inverse())
        mat.set_shader_parameter("rector_from_world", $"../RectorSt".global_transform.affine_inverse())
    for part: MeshInstance3D in models.find_children("*", "MeshInstance3D", true, false):
        part.set_surface_override_material(0, skin)
        if part.mesh.get_surface_count() == 2:
            part.set_surface_override_material(1, glass)

func _set_lamps() -> void:
    gauges.reparent(cars[lead_index()], false)
    gauges.position = Vector3(0.898, 2.107, -7.177)
    gauges.set_readings(0,0,false)
    cars[0].body.set_instance_shader_parameter("cab_end", float(direction))
    cars[-1].body.set_instance_shader_parameter("cab_end", -float(direction))

func _place_cars() -> void:
    for i in cars.size():
        var offset := (0.5*(cars.size()-1) - i)*PITCH
        cars[i].place(route, progress+offset, progress-departure)
        if i > 0:
            cars[i-1].couple_to(cars[i])

func _place_doors() -> void:
    var side := -1 if progress == departure else 1
    for car in cars:
        car.set_doors(side, door_amount)

func at_station() -> bool:
    return progress == departure or progress == arrival

func remaining() -> float:
    return arrival-progress if direction == 1 else progress-departure

func lead_index() -> int:
    return 0 if direction == 1 else cars.size()-1

func toggle_doors() -> void:
    if at_station() and speed == 0:
        doors_open = not doors_open

func change_ends() -> void:
    if remaining() > 0.0 or speed > 0.0 or cab_amount > 0.0:
        return
    direction *= -1
    _set_lamps()
    focus_car = lead_index()
    set_view(View.CAB)

func open_cab() -> void:
    leave_controls()
    cab_open = true

func _move_cab_door(delta: float) -> void:
    cab_amount = move_toward(cab_amount, float(cab_open), delta / 0.65)
    var car := cars[lead_index()]
    car.cab_door.rotation.y = PI/2 * smoothstep(0, 1, cab_amount)
    car.cab_gate.disabled = cab_amount >= 0.9

func take_controls() -> void:
    cab_open = false
    active = true
    _set_boarding(false)
    focus_car = lead_index()
    set_view(View.CAB)
    camera.make_current()

func leave_controls() -> void:
    active = false
    _set_boarding(not autonomous_enabled or speed == 0.0)
    if at_station():
        doors_open = true
        _demo_dwell_left = DEMO_TERMINAL_DWELL

func _set_boarding(enabled: bool) -> void:
    if _boarding_enabled == enabled:
        return
    _boarding_enabled = enabled
    for car in cars:
        car.hull.collision_layer = 2 if enabled else 0

func _physics_process(delta: float) -> void:
    if not active:
        if cab_amount != float(cab_open):
            _move_cab_door(delta)
        if autonomous_enabled:
            if not cab_open and cab_amount == 0.0:
                _demo_step(delta)
            return
        if not at_station() or door_amount == 1.0:
            return
    var extension := get_parent().get_node_or_null("FullLine1")
    var map_open := extension != null and extension.has_method("is_map_open") and bool(extension.call("is_map_open"))
    var can_drive := active and not map_open
    var power := can_drive and (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
    var brake := can_drive and (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
    drive_step(delta, float(power), brake)
    if active:
        var stopping := brake or _approaching_stop
        var traction := power and door_amount == 0.0 and not stopping and not at_station()
        gauges.set_readings(speed, float(traction), stopping)
        _place_camera()


func _demo_step(delta: float) -> void:
    if _demo_dwell_left > 0.0:
        drive_step(delta, 0.0, false)
        if door_amount == 1.0 and not _observer_aboard():
            _demo_dwell_left = maxf(0.0, _demo_dwell_left - delta)
        return
    if at_station():
        if _observer_aboard():
            doors_open = true
            drive_step(delta, 0.0, false)
            return
        if remaining() <= 0.0:
            change_ends()
    drive_step(delta, 1.0, false)
    _set_boarding(at_station() and speed == 0.0)
    if remaining() <= 0.0:
        _demo_dwell_left = DEMO_TERMINAL_DWELL

func _observer_aboard() -> bool:
    var observer := get_node_or_null("../Observer") as CharacterBody3D
    if observer == null:
        return false
    var feet := observer.global_position
    for car in cars:
        var here := car.to_local(feet)
        if absf(here.x) < 1.31 and absf(here.z) < 7.47 and here.y > .85 and here.y < 1.6:
            return true
    return false

func _coast_loss() -> float:
    return .035 + .00011 * speed * speed


func _traction() -> float:
    var mph := speed / MPH
    if mph >= TRACTION_MPH[-1]:
        return 0.0
    for i in range(1, TRACTION_MPH.size()):
        if mph <= TRACTION_MPH[i]:
            var fraction := inverse_lerp(TRACTION_MPH[i-1], TRACTION_MPH[i], mph)
            var nominal := lerpf(TRACTION_MPH_S[i-1], TRACTION_MPH_S[i], fraction)*MPH
            return nominal+_coast_loss()*(1.0-smoothstep(50.0,55.0,mph))
    return 0.0


func _grade_force() -> float:
    # Use average grade across the cars, not just the slope at the cab.
    var half_consist := (NUMBERS.size()-1)*PITCH*.5
    var lo := maxf(0.0, progress-half_consist)
    var hi := minf(route.get_baked_length(), progress+half_consist)
    if hi-lo < .1:
        return 0.0
    var rise := route.sample_baked(hi).y-route.sample_baked(lo).y
    return -9.80665*direction*rise/(hi-lo)


func _stop_distance(brake_rate: float) -> float:
    var time_to_brake := maxf(0.0,(acceleration+brake_rate)/BRAKE_JERK)
    var time_to_halt := (acceleration+sqrt(acceleration*acceleration+2.0*BRAKE_JERK*speed))/BRAKE_JERK
    var ramp := minf(time_to_brake,time_to_halt)
    var ramp_distance := speed*ramp+.5*acceleration*ramp*ramp-BRAKE_JERK*ramp*ramp*ramp/6.0
    var after_ramp := maxf(0.0,speed+acceleration*ramp-.5*BRAKE_JERK*ramp*ramp)
    return ramp_distance+after_ramp*after_ramp/(2.0*brake_rate)


func _station_brake(distance: float, grade: float) -> float:
    var low := .045
    var high := maxf(low,SERVICE_BRAKE-grade)
    # Solve for the service pressure that reaches the marker, allowing for brake build-up.
    for i in 12:
        var trial := (low+high)*.5
        if _stop_distance(trial) > distance:
            low = trial
        else:
            high = trial
    return -(low+high)*.5


func drive_step(delta: float, throttle: float, braking: bool) -> void:
    if active and cab_amount > 0.0:
        _move_cab_door(delta)
        return
    var distance := remaining()
    if throttle > 0.0 and not braking and distance > 0.0:
        doors_open = false
    var previous := door_amount
    door_amount = move_toward(door_amount, float(doors_open), delta / DOOR_SECONDS)
    if previous != door_amount:
        _place_doors()
    if door_amount > 0.0 or distance <= 0.0: return
    if speed == 0.0 and (braking or throttle <= 0.0):
        acceleration = 0.0
        return

    var grade := _grade_force()
    var approach_rate := maxf(.12,APPROACH_BRAKE-grade)
    if speed > 0.0 and distance <= _stop_distance(approach_rate)+.20*speed:
        _approaching_stop = true
    var request := _traction()*clampf(throttle,0.0,1.0)-_coast_loss()+grade
    if braking:
        request = -SERVICE_BRAKE+grade
    elif _approaching_stop:
        request = minf(request,_station_brake(distance,grade))

    var last_speed := speed
    var last_acceleration := acceleration
    var jerk := BRAKE_JERK if request < acceleration else POWER_JERK
    if braking:
        # Drop the still-powered motor effort ahead of the slower air-brake build-up.
        jerk = lerpf(jerk,TRACTION_CUT_JERK,smoothstep(0.0,.85,acceleration-grade))
    acceleration = move_toward(acceleration,request,jerk*delta)
    speed = maxf(0.0,last_speed+(last_acceleration+acceleration)*.5*delta)
    var advance := (last_speed+speed)*.5*delta
    if distance <= advance+.001 or (_approaching_stop and distance < .018 and speed < .11):
        progress = arrival if direction > 0 else departure
        speed = 0.0
        acceleration = 0.0
        _approaching_stop = false
        doors_open = true
    else:
        progress += direction * advance
        if speed == 0.0:
            acceleration = 0.0
            _approaching_stop = false
    _place_cars()


func set_view(which: View) -> void:
    view = which
    yaw = 0
    pitch = 0
    if view == View.EXTERIOR:
        platform_side = -1 if progress-departure < arrival-progress else 1
        yaw = 0.53*platform_side*direction
        pitch = .29
    if view == View.CAB:
        focus_car = lead_index()
    _place_camera()

func switch_view() -> void:
    set_view(((view+1)%View.size()) as View)

func focus_next_car() -> void:
    focus_car = posmod(focus_car + direction, cars.size())
    if view == View.CAB:
        set_view(View.EXTERIOR)
    else:
        _place_camera()

func orbit_camera(pixels: Vector2) -> void:
    if view == View.EXTERIOR:
        # The orbit moves the eye around the target, opposite to turning the head.
        yaw = clampf(yaw + pixels.x*.004, -1.46, 1.46)
        pitch = clampf(pitch + pixels.y*0.004, -.57, .78)
    else:
        yaw -= pixels.x*0.0025
        yaw = clampf(yaw, -1.34, 1.34) if view == View.CAB else wrapf(yaw, -PI, PI)
        pitch = clampf(pitch - pixels.y*0.0025, -1.25, 1.35)
    _place_camera()

func zoom_camera(steps: int) -> void:
    if view == View.EXTERIOR:
        orbit_distance = clampf(orbit_distance * exp(steps * 0.16), 1.75, 7.2)
    else:
        cab_fov = clampf(cab_fov + 3*steps, 34, 86)
    _place_camera()

func _place_camera() -> void:
    var car := cars[focus_car]
    camera.fov = cab_fov
    var pose := car.global_transform
    match view:
        View.CAB:
            camera.global_transform = pose * Transform3D(Basis.from_euler(Vector3(pitch-0.24, yaw, 0)), Vector3(0.82, 2.439, -6.74))
        View.SALOON:
            camera.global_transform = pose * Transform3D(Basis.from_euler(Vector3(pitch-0.095, yaw, 0)), Vector3(-0.315, 2.61, 5.04))
        View.EXTERIOR:
            _outside(pose, car.facing)

func _outside(pose: Transform3D, facing: int) -> void:
    # Fit the dolly to the track envelope, including the narrower bore walls.
    # Sample the track at the eye, not at the car centre, on tight curves.
    var offset := progress + ((cars.size()-1)*0.5 - focus_car)*PITCH
    var lead := focus_car == lead_index()
    var ahead := direction*(7.95 + orbit_distance*cos(yaw)) if lead else -platform_side*orbit_distance*sin(yaw)
    var at := offset+ahead
    var sample_at := clampf(at,0.0,route.get_baked_length())
    var along := (route.sample_baked(sample_at+.25)-route.sample_baked(sample_at-.25)).normalized()
    var eye := route.sample_baked(at)
    # Curve3D ends immediately after the Rector stop.
    eye += along*maxf(0,at-route.get_baked_length())
    var side: float = signf(yaw)*direction if lead else platform_side
    var sf := 1.0-smoothstep(82,91,absf(at-departure)) if side<0 else 0.0
    sf *= lerpf(1.0,.48,smoothstep(60,65,absf(at-departure)))
    var rc := 1.0-smoothstep(73,78,absf(at-arrival)) if side>0 else 0.0
    var width := 1.55+sf*1.52+rc*.58
    var x := width*sin(yaw)*direction if lead else width*platform_side
    var target := pose.origin+Vector3.UP*2.08
    if lead:
        target -= pose.basis.z*facing*direction*7.52
    else:
        target += pose.basis.x*facing*platform_side*1.12
    camera.fov = 62 if lead else 81
    camera.global_position = eye+along.cross(Vector3.UP)*x+Vector3.UP*(2.19+pitch*1.49)
    camera.look_at(target)
