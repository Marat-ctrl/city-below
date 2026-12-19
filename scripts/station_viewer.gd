extends CharacterBody3D
## View the stations on foot or take over the same train in either direction.
const Train := preload("res://scripts/line_1/r62a.gd")
const Hud := preload("res://scripts/line_1/ride_hud.gd")
const ControlsReference := preload("res://scripts/controls_reference.gd")
const StationDoors := preload("res://scripts/line_1/station_doors.gd")
@onready var ride: Train = $"../R62A"
var hud := Hud.new()
var controls_reference := ControlsReference.new()
var station_doors := StationDoors.new()
var next_door_hint := 0.0

@onready var south: Node3D = $"../SouthFerry"
@onready var rector: Node3D = $"../RectorSt"
@onready var camera: Camera3D = $Camera
var flying := false
var fly_return := Transform3D.IDENTITY
var fly_pitch := 0.0
var fly_fov := 58.0
var _is_city_flight := false
var has_fly_return := false
var route_label := ""
var stairs: Array[Vector3] = []
const EYE := 1.64

func _ready() -> void:
    floor_snap_length = 0.18
    floor_constant_speed = true
    # Keep the treads visible and let the capsule ride their smooth proxy.
    var shapes := {}
    for station in [south, rector]:
        var body := StaticBody3D.new()
        station.add_child(body)
        for obj: MeshInstance3D in station.get_node("Model").find_children("*", "MeshInstance3D", true, false):
            if obj.name.begins_with("GEO-Visual treads") or StationDoors.is_door_mesh(obj):
                continue
            if obj.name.begins_with("GEO-Walk slope"):
                # Locate the actual foot of each lower flight for the walking HUD.
                var points: PackedVector3Array = obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
                var base := Vector3.ZERO
                var count := 0
                for point in points:
                    if point.y < 1.2:
                        base += obj.to_global(point)
                        count += 1
                if count: stairs.append(base/count)
            if obj.name.begins_with("GEO-Direct fastening") or obj.name.begins_with("GEO-Insulator"):
                obj.visibility_range_end = 105
                obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            var mesh := obj.mesh
            if not shapes.has(mesh):
                shapes[mesh] = mesh.create_trimesh_shape()
            var collider := CollisionShape3D.new()
            collider.shape = shapes[mesh]
            body.add_child(collider)
            collider.global_transform = obj.global_transform
    add_child(station_doors)
    station_doors.setup([south, rector])
    station_doors.call_deferred("setup", [south, rector])
    var layer := CanvasLayer.new()
    add_child(layer)
    hud.train = ride
    layer.add_child(hud)
    controls_reference.name = "ControlsReference"
    add_child(controls_reference)
    controls_reference.setup(controls_context,controls_blocked)
    var extension := get_parent().get_node_or_null("FullLine1")
    if extension != null:
        extension.borough_map.map_open_changed.connect(_close_help_for_map)
    jump_to(1)

func _close_help_for_map(opened: bool) -> void:
    if opened: controls_reference.set_open(false)

func controls_context() -> String:
    if ride.active: return "line_drive"
    return "line_fly" if flying else "line_walk"

func controls_blocked() -> bool:
    var extension := get_parent().get_node_or_null("FullLine1")
    return extension != null and (extension.is_map_open() or extension.selection.has_open_list())

func jump_to(index: int) -> void:
    _leave_city_flight()
    has_fly_return = false
    route_label = ""
    hud.route_walk = false
    var extension := get_parent().get_node_or_null("FullLine1")
    if extension != null:
        extension.clear_station()
        if extension.built and index in [1,2]:
            extension.selection.set_current_station(index-1)
    if ride.active:
        camera.make_current()
        ride.leave_controls()
    match index:
        1: _pose(south, Vector3(6.43, 2.74, -82.2), -162, -9)
        2: _pose(rector, Vector3(5.14, 2.73, 2.09), -10, -4)
        3: _pose(south, Vector3(3.14, 2.74, 59.55), 200, -8)
        4: _pose(rector, Vector3(3.89, 2.73, -13.1), 16, -12)
        5: _pose(south, Vector3(2.58, 17.21, 82.4), 3, -9)
        6: _pose(rector, Vector3(11, 11.1, -92), 155, -13)
        7: _pose(south, Vector3(0, 6.6222, -4.8), 0, -5, true)
        8: _track_view(0.108, 2.76, 0.0)
        9: _track_view(0.31, 2.35, -1.95)
        0: _transfer_view()

func enter_route_station(frame: Node3D, feet: Vector3, station: String) -> void:
    _leave_city_flight()
    route_label = station
    has_fly_return = false
    _pose(frame,feet+Vector3.UP*EYE,0,-6)
    camera.make_current()

func _transfer_view() -> void:
    var layout = $"../Railway".layout
    var start: Vector3 = layout.sf_point(-60.35,4.75)
    var end: Vector3 = layout.sf_point(-60.35,16.0)
    var direction := (end-start).normalized()
    _pose(get_parent(),start+Vector3.UP*(9.1222+EYE),
        rad_to_deg(atan2(-direction.x,-direction.z)), -3.0)

func _track_view(fraction: float, height: float, lateral: float) -> void:
    var layout = $"../Railway".layout
    var i := roundi(layout.center.size() * fraction)
    var eye: Vector3 = layout.center[i] + Vector3.UP*height + layout.normals[i]*lateral
    var direction: Vector3 = (layout.center[i+25] + Vector3.UP*1.6 + layout.normals[i+25]*lateral - eye).normalized()
    _pose(get_parent(), eye, rad_to_deg(atan2(-direction.x, -direction.z)), rad_to_deg(asin(direction.y)), true)

func _pose(anchor: Node3D, eye: Vector3, yaw: float, pitch: float, fly := false) -> void:
    global_position = anchor.to_global(eye) - Vector3.UP * EYE
    rotation.y = anchor.global_rotation.y + deg_to_rad(yaw)
    camera.rotation.x = deg_to_rad(pitch)
    camera.fov = 58
    velocity = Vector3.ZERO
    flying = fly
    reset_physics_interpolation()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        var k: Key = event.physical_keycode
        if k == KEY_F3 or k == KEY_F4:
            var extension := get_parent().get_node_or_null("FullLine1")
            if extension != null:
                get_tree().set_meta("manhattan_origin",extension.position_on_map())
            var target := "res://scenes/city_preview.tscn" if k == KEY_F4 else "res://scenes/manhattan_preview.tscn"
            get_viewport().set_input_as_handled()
            get_tree().call_deferred("change_scene_to_file",target)
            return
        if k == KEY_H:
            hud.visible = not hud.visible
            return
        if k == KEY_F and event.shift_pressed:
            if not ride.active: _toggle_city_flight()
            get_viewport().set_input_as_handled()
            return
        if k == KEY_F and ride.active and ride.speed == 0.0:
            ride.open_cab()
            var car := ride.cars[ride.lead_index()]
            _pose(car, Vector3(.82, 2.754, -6.68), 180, -12)
            camera.fov = 78
            camera.make_current()
            return
        if k == KEY_T:
            if not route_label.is_empty(): return
            if _is_city_flight:
                _toggle_city_flight()
            if not ride.active:
                ride.take_controls()
            elif ride.at_station():
                jump_to(1 if ride.progress == ride.departure else 2)
            return
        if k == KEY_0:
            jump_to(0)
        elif k >= KEY_1 and k <= KEY_9:
            jump_to(k - KEY_1 + 1)
        elif k == KEY_ESCAPE:
            hud.visible = true
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif ride.active:
            match k:
                KEY_C: ride.focus_next_car()
                KEY_V: ride.switch_view()
                KEY_E: ride.toggle_doors()
                KEY_R: ride.change_ends()
            return
        elif k == KEY_E and not flying:
            station_doors.use(camera, self)
            next_door_hint = 0.0
    if event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_LEFT: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
            MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
                var steps := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
                if ride.active:
                    ride.zoom_camera(steps)
                else:
                    camera.fov = clampf(camera.fov + 3*steps, 24, 85)
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        look(event.screen_relative)

func _toggle_city_flight() -> void:
    if flying:
        if has_fly_return:
            _leave_city_flight()
            flying = false
            has_fly_return = false
            global_transform = fly_return
            camera.rotation.x = fly_pitch
            camera.fov = fly_fov
            velocity = Vector3.ZERO
            camera.make_current()
            reset_physics_interpolation()
            _walking_hints()
        else:
            jump_to(2 if global_position.z < -400 else 1)
        return
    var extension := get_parent().get_node_or_null("FullLine1")
    if extension == null:
        return
    var overhead: Vector3 = extension.begin_city_flight(global_position)
    if not overhead.is_finite():
        return
    fly_return = global_transform
    fly_pitch = camera.rotation.x
    fly_fov = camera.fov
    has_fly_return = true
    flying = true
    _is_city_flight = true
    velocity = Vector3.ZERO
    global_position = overhead - Vector3.UP * EYE
    camera.rotation.x = deg_to_rad(-39)
    camera.fov = 69.0
    camera.make_current()
    reset_physics_interpolation()
    _walking_hints()

func _leave_city_flight() -> void:
    if _is_city_flight:
        _is_city_flight = false
        $"../FullLine1".end_city_flight()

func _process(_delta: float) -> void:
    if _is_city_flight:
        var ground: float = $"../FullLine1".city_flight_ground(global_position)
        camera.far = clampf(2500.0 + (camera.global_position.y - ground) * 11.0, 2500.0, 9000.0)

func look(pixels: Vector2) -> void:
    if ride.active:
        ride.orbit_camera(pixels)
        return
    rotate_y(-pixels.x * 0.002)
    camera.rotation.x = clampf(camera.rotation.x - pixels.y * 0.002, -PI * 0.5, PI * 0.5)

func _axis(positive: Key, negative: Key) -> float:
    return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _physics_process(delta: float) -> void:
    var extension := get_parent().get_node_or_null("FullLine1")
    if extension != null and extension.is_map_open(): return
    if ride.active or flying:
        hud.door_action = ""
    if ride.active: return
    if not flying:
        next_door_hint -= delta
        if next_door_hint <= 0.0:
            hud.door_action = station_doors.hint(camera, self)
            next_door_hint = 0.10
    _walking_hints()
    var direction := Vector3(_axis(KEY_D, KEY_A), 0, _axis(KEY_S, KEY_W)).normalized()
    var fast := Input.is_physical_key_pressed(KEY_SHIFT)
    if flying:
        var motion := camera.global_basis * direction + Vector3.UP * _axis(KEY_E, KEY_Q)
        global_position += motion.normalized() * (54.0 if fast else 5.0) * delta
        if _is_city_flight:
            var ground: float = extension.city_flight_ground(global_position)
            global_position.y = maxf(global_position.y, ground + 4.0)
    else:
        var walk := global_basis * direction * (5.5 if fast else 2.3)
        velocity.x = walk.x
        velocity.z = walk.z
        velocity.y = maxf(-32.0, velocity.y - 16.0 * delta)
        if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
            velocity.y = 5.7
        # The saloon floor is 19–35 mm above the platforms. Step onto the
        # threshold only when the capsule fits above and beyond that lip.
        if is_on_floor() and velocity.y <= 0 and walk.length_squared() > 0:
            var step := Vector3.UP * 0.055
            if test_move(global_transform, walk*delta) and not test_move(global_transform.translated(step), walk*delta):
                global_position += step
        move_and_slide()
        if global_position.y < -10:
            if not route_label.is_empty() and extension != null and extension.built:
                extension.go_to(extension.station_index)
            else:
                jump_to(1)


func _walking_hints() -> void:
    hud.location = ""
    hud.city_flight = _is_city_flight
    if _is_city_flight:
        hud.location = "Облёт Манхэттена"
        hud.on_foot = "Shift+F: вернуться к станции"
        return
    if flying:
        hud.location = "Обзор без коллизий"
        hud.on_foot = "Shift + F: вернуться к ходьбе"
        return
    if not route_label.is_empty():
        hud.location = route_label
        hud.on_foot = "Линия 1  ·  F2: станции"
        return
    var best := INF
    var nearest := Vector3.ZERO
    for foot in stairs:
        # The two Rector platforms have separate fare control.
        if foot.z < -400 and rector.to_local(foot).x*rector.to_local(global_position).x < 0:
            continue
        var distance := foot.distance_to(global_position)
        if distance < best:
            best = distance
            nearest = foot
    if best>90: return
    hud.location = "South Ferry" if nearest.z > -400 else "Rector St"
    var sf_pos := south.to_local(global_position)
    if sf_pos.x > 3.7 and sf_pos.x < 49.0 and sf_pos.z > 28.0 and sf_pos.z < 73.0 and global_position.y < 14.30:
        hud.location = "Whitehall St"
        hud.on_foot = "Переход на R / W"
    elif global_position.y > (14.30 if nearest.z > -400 else 8.38):
        hud.on_foot = "На поверхности"
    elif global_position.y > 1.4:
        hud.on_foot = "Выход на улицу"
    else:
        hud.on_foot = "Лестница  ·  %d м" % ceili(best)
