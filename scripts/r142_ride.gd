extends Node3D

const OVAL = preload("res://scripts/test_oval.gd")
const CAB_CAR = preload("res://scenes/r142_preview.tscn")
const INTERMEDIATE = preload("res://scenes/r142_b_preview.tscn")
const CAR_SPACING := 15.97
const HALF_AXLE_SPACING := 1.0414
const FLANGE_DROP := 0.0222
const ORBIT_SENSITIVITY := 0.0045
const MAX_SPEED := 10.0

var oval: Node3D
var cars: Array[Node3D] = []
var camera: Camera3D
var driver: CharacterBody3D
var progress := 63.0
var speed := 0.0
var active := false
var _driver_collisions := Vector2i.ZERO
var _last_display_speed := -1
var _door_wait := 0.0
var orbit_yaw := deg_to_rad(52.0)
var orbit_pitch := deg_to_rad(15.0)
var orbit_distance := 28.0
var focus_car := 0
var _camera_yaw := orbit_yaw
var _camera_pitch := orbit_pitch
var _camera_distance := orbit_distance

func _ready() -> void:
    add_to_group("preview_ride")
    oval = OVAL.new()
    oval.name = "Oval"
    add_child(oval)
    _create_consist()
    _place_cars()
    var lead_bounds: AABB = cars[0].transform * cars[0].body_bounds
    var tail_bounds: AABB = cars[3].transform * cars[3].body_bounds
    oval.build(tail_bounds.position.z, lead_bounds.end.z)

func _create_consist() -> void:
    for i in 4:
        var cab := i == 0 or i == 3
        var car := (CAB_CAR if cab else INTERMEDIATE).instantiate() as Node3D
        car.name = ["LeadCab", "Intermediate1", "Intermediate2", "TailCab"][i]
        add_child(car)
        cars.append(car)
        if i == 3:
            for light in car.find_children("*", "OmniLight3D", true, false):
                light.hide()
    camera = Camera3D.new()
    camera.name = "ChaseCamera"
    camera.fov = 64.0
    camera.far = 185.0
    add_child(camera)

func use_cab(walker: CharacterBody3D) -> bool:
    if active:
        if speed > 0.02:
            walker.help.text = "Останови поезд (S), потом нажми F"
            return false
        _leave_cab()
        return true
    var p := cars[0].to_local(walker.global_position)
    if absf(p.x) > 1.14 or p.y < 1.0 or p.y > 1.85 or p.z < 6.14 or p.z > 7.45:
        walker.help.text = "Войди в переднюю кабину и нажми F"
        return false
    driver = walker
    _driver_collisions = Vector2i(walker.collision_layer, walker.collision_mask)
    walker.collision_layer = 0
    walker.collision_mask = 0
    walker.set_physics_process(false)
    active = true
    _last_display_speed = -1
    _door_wait = 0.0
    for car in cars:
        if car.secure_exterior_doors():
            _door_wait = 0.68
    _place_camera(1.0)
    camera.make_current()
    _show_speed()
    return true

func _leave_cab() -> void:
    active = false
    driver.global_position = cars[0].to_global(Vector3(0, 1.255, 6.73))
    driver.global_rotation = Vector3(0, atan2(-cars[0].basis.z.x, -cars[0].basis.z.z), 0)
    driver.collision_layer = _driver_collisions.x
    driver.collision_mask = _driver_collisions.y
    driver.velocity = Vector3.ZERO
    driver.camera.rotation = Vector3.ZERO
    driver.camera.make_current()
    driver.set_physics_process(true)
    driver.refresh_help()
    driver = null

func _physics_process(delta: float) -> void:
    if not active:
        return
    var throttle := float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
    var braking := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
    drive_step(delta, throttle, braking)
    _place_camera(1.0 - exp(-5.0 * delta))
    _show_speed()

func drive_step(delta: float, throttle: float, braking: bool) -> void:
    if _door_wait > 0.0:
        _door_wait = maxf(0.0, _door_wait - delta)
        if _door_wait == 0.0:
            _last_display_speed = -1
        return
    var acceleration := -2.0 if braking else (1.15 * throttle if throttle > 0.0 else -0.18)
    speed = clampf(speed + acceleration * delta, 0.0, MAX_SPEED)
    if speed > 0.0:
        progress = fposmod(progress + speed * delta, oval.loop_length())
        _place_cars()

func _place_cars() -> void:
    for i in cars.size():
        var car := cars[i]
        var s := progress - CAR_SPACING * i
        var facing := -1.0 if i == 3 else 1.0
        if car.bogies.size() != 2:
            continue
        var front: Dictionary = car.bogies["BogiePositive"]
        var rear: Dictionary = car.bogies["BogieNegative"]
        var front_rest: Vector3 = front["rest"]
        var rear_rest: Vector3 = rear["rest"]
        var front_pose := _bogie_pose(s + facing * front_rest.z, facing)
        var rear_pose := _bogie_pose(s + facing * rear_rest.z, facing)
        var forward := (front_pose.origin - rear_pose.origin).normalized()
        var right := Vector3.UP.cross(forward)
        var local_middle := (front_rest.z + rear_rest.z) * 0.5
        var body_center := (front_pose.origin + rear_pose.origin) * 0.5 - forward * local_middle
        car.transform = Transform3D(Basis(right, Vector3.UP, forward), body_center)
        _set_bogie_pose(front, front_pose, front_rest.y)
        _set_bogie_pose(rear, rear_pose, rear_rest.y)

func _track_point(distance: float) -> Vector3:
    return oval.sample(distance)

func _bogie_pose(distance: float, facing: float) -> Transform3D:
    var a: Vector3 = _track_point(distance - HALF_AXLE_SPACING)
    var b: Vector3 = _track_point(distance + HALF_AXLE_SPACING)
    var forward := (b - a).normalized() * facing
    return Transform3D(Basis(Vector3.UP.cross(forward), Vector3.UP, forward), (a + b) * 0.5)

func _set_bogie_pose(bogie: Dictionary, pose: Transform3D, rest_y: float) -> void:
    var mesh := bogie["node"] as MeshInstance3D
    pose.origin.y += rest_y - FLANGE_DROP
    mesh.global_transform = global_transform * pose

func orbit_camera(pixels: Vector2) -> void:
    orbit_yaw = wrapf(orbit_yaw + pixels.x * ORBIT_SENSITIVITY, -PI, PI)
    orbit_pitch = clampf(orbit_pitch - pixels.y * ORBIT_SENSITIVITY, deg_to_rad(-12.0), deg_to_rad(82.0))

func zoom_camera(steps: float) -> void:
    orbit_distance = clampf(orbit_distance * exp(steps * 0.16), 4.0, 55.0)

func focus_next_car() -> void:
    focus_car = (focus_car + 1) % cars.size()

func _place_camera(weight: float) -> void:
    var car := cars[focus_car]
    var center := car.global_position + Vector3.UP * 1.63
    _camera_yaw = lerp_angle(_camera_yaw, orbit_yaw, weight)
    _camera_pitch = lerpf(_camera_pitch, orbit_pitch, weight)
    _camera_distance = lerpf(_camera_distance, orbit_distance, weight)
    var radial := car.global_basis.z * cos(_camera_yaw) + car.global_basis.x * sin(_camera_yaw)
    var desired := center + _camera_distance * (radial * cos(_camera_pitch) + Vector3.UP * sin(_camera_pitch))
    desired.y = maxf(desired.y, 0.40)
    camera.global_position = desired
    camera.look_at(center)

func _show_speed() -> void:
    if not is_instance_valid(driver):
        return
    if _door_wait > 0.0:
        driver.help.text = "Закрываю двери перед отправлением"
        return
    var kph := roundi(speed * 3.6)
    if kph == _last_display_speed:
        return
    _last_display_speed = kph
    driver.help.text = "%02d км/ч   •   W — тяга   •   S — тормоз   •   F — выход после остановки\nМышь — обзор   •   Колесо — зум   •   Tab — следующий вагон" % kph
