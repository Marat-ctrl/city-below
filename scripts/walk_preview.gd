extends CharacterBody3D

const WALK_SPEED := 4.5
const LOOK_SPEED := 0.0025
const GRAVITY := 18.0
const JUMP_SPEED := 7.2
var _jump_requested := false

@onready var camera: Camera3D = $Camera
@onready var help: Label = $Controls/Help
@onready var spawn_position: Vector3 = position

func _ready() -> void:
    refresh_help()

func _input(event: InputEvent) -> void:
    var ride := get_tree().get_first_node_in_group("preview_ride")
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
        if ride and (ride.active or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
            ride.use_cab(self)
            get_viewport().set_input_as_handled()
            return
    if ride and ride.active:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_ESCAPE:
                Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
            elif event.physical_keycode == KEY_TAB:
                ride.focus_next_car()
                get_viewport().set_input_as_handled()
        elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            ride.orbit_camera(event.screen_relative)
            get_viewport().set_input_as_handled()
        elif event is InputEventMouseButton and event.pressed:
            match event.button_index:
                MOUSE_BUTTON_LEFT:
                    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
                MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
                    if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
                        ride.zoom_camera(-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
                        get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        refresh_help()
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        if event.physical_keycode == KEY_SPACE:
            _jump_requested = true
            get_viewport().set_input_as_handled()
        elif event.physical_keycode == KEY_E:
            help.text = "%s   •   E — ближайшая дверь   •   Пробел — прыжок" % _toggle_nearest_door()
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
            refresh_help()
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        rotate_y(-event.screen_relative.x * LOOK_SPEED)
        camera.rotation.x = clampf(camera.rotation.x - event.screen_relative.y * LOOK_SPEED, -1.50, 1.50)

func _toggle_nearest_door() -> String:
    var closest: Node3D
    var best: Dictionary = {}
    var direction := -camera.global_basis.z
    for car: Node3D in get_tree().get_nodes_in_group("preview_train"):
        var candidate: Dictionary = car.closest_door(global_position, direction)
        if not candidate.is_empty() and (best.is_empty() or candidate["score"] < best["score"]):
            best = candidate
            closest = car
    if closest == null:
        return "Подойди ближе к двери"
    return closest.toggle_door(best["door"], global_position)

func _physics_process(delta: float) -> void:
    var direction := Vector2.ZERO
    if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        direction.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
        direction.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
    var movement := transform.basis * Vector3(direction.x, 0.0, direction.y).normalized()
    velocity.x = movement.x * WALK_SPEED
    velocity.z = movement.z * WALK_SPEED
    if _jump_requested and is_on_floor():
        velocity.y = JUMP_SPEED
    _jump_requested = false
    velocity.y -= GRAVITY * delta
    move_and_slide()
    if position.y < -8.0:
        position = spawn_position
        velocity = Vector3.ZERO

func refresh_help() -> void:
    if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        help.text = "WASD — ходить   •   Мышь — обзор   •   Пробел — прыжок   •   E — двери   •   F — управление из кабины   •   Esc — курсор"
    else:
        help.text = "Кликни в сцену   •   WASD / стрелки — ходьба   •   Мышь — обзор"
