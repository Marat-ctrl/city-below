extends CharacterBody3D
## Line 1 starts on the platform. T enters a separate four-car route test.
const TestRun = preload("res://scripts/line_1/test_run.gd")
var ride: TestRun

@onready var south: Node3D = $"../SouthFerry"
@onready var rector: Node3D = $"../RectorSt"
@onready var camera: Camera3D = $Camera
var flying := false
const EYE := 1.64

func _ready() -> void:
    get_viewport().scaling_3d_scale = 1.0
    get_viewport().msaa_3d = Viewport.MSAA_2X
    # Reuse a single shape per shared mesh. Collision is local to this inspection scene.
    var shapes := {}
    for station in [south, rector]:
        var body := StaticBody3D.new()
        station.add_child(body)
        for obj: MeshInstance3D in station.get_node("Model").find_children("*", "MeshInstance3D", true, false):
            var mesh := obj.mesh
            if not shapes.has(mesh):
                shapes[mesh] = mesh.create_trimesh_shape()
            var collider := CollisionShape3D.new()
            collider.shape = shapes[mesh]
            body.add_child(collider)
            collider.global_transform = obj.global_transform
    jump_to(1)

func jump_to(index: int) -> void:
    if is_instance_valid(ride):
        camera.make_current()
        ride.queue_free()
        ride = null
    match index:
        1: _pose(south, Vector3(1.76, 2.74, 17.73), -6, -5)
        2: _pose(rector, Vector3(5.14, 2.73, 2.09), -10, -4)
        3: _pose(south, Vector3(3.14, 2.74, 59.55), 200, -8)
        4: _pose(rector, Vector3(3.89, 2.73, -13.1), 16, -12)
        5: _pose(south, Vector3(12, 14.7, 32), 19, -26, true)
        6: _pose(rector, Vector3(9, 15, 26), 16, -30, true)
        7: _pose(get_parent(), Vector3(-5, 755, -300), 0, -89.99, true)
        8: _track_view(0.069, 13.0, 5.2)
        9: _track_view(0.31, 16.0, -10.0)

func _track_view(fraction: float, height: float, lateral: float) -> void:
    var layout = $"../Railway".layout
    var i := roundi(layout.center.size() * fraction)
    var eye: Vector3 = layout.center[i] + Vector3.UP*height + layout.normals[i]*lateral
    var direction: Vector3 = (layout.center[i+35]-eye).normalized()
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
        if k == KEY_T:
            if is_instance_valid(ride):
                jump_to(2 if ride.nearer_rector() else 1)
            else:
                ride = TestRun.new()
                ride.name = "R142TestRun"
                get_parent().add_child(ride)
            return
        if k >= KEY_1 and k <= KEY_9:
            jump_to(k - KEY_1 + 1)
        elif k == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif is_instance_valid(ride):
            if k == KEY_TAB: ride.focus_next_car()
            if k == KEY_V: ride.switch_view()
            return
        elif k == KEY_F:
            flying = not flying
            velocity = Vector3.ZERO
    if event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_LEFT: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
            MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
                var steps := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
                if is_instance_valid(ride):
                    ride.zoom_camera(steps)
                else:
                    camera.fov = clampf(camera.fov + 3*steps, 24, 85)
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        if is_instance_valid(ride):
            ride.orbit_camera(event.screen_relative)
            return
        rotate_y(-event.screen_relative.x * 0.002)
        camera.rotation.x = clampf(camera.rotation.x - event.screen_relative.y * 0.002, -PI * 0.5, PI * 0.5)

func _axis(positive: Key, negative: Key) -> float:
    return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _physics_process(delta: float) -> void:
    if is_instance_valid(ride): return
    var direction := Vector3(_axis(KEY_D, KEY_A), 0, _axis(KEY_S, KEY_W)).normalized()
    var fast := Input.is_physical_key_pressed(KEY_SHIFT)
    if flying:
        var motion := camera.global_basis * direction + Vector3.UP * _axis(KEY_E, KEY_Q)
        global_position += motion.normalized() * (54.0 if fast else 5.0) * delta
    else:
        var walk := global_basis * direction * (5.5 if fast else 2.3)
        velocity.x = walk.x
        velocity.z = walk.z
        velocity.y = maxf(-32.0, velocity.y - 16.0 * delta)
        if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
            velocity.y = 5.7
        move_and_slide()
        if global_position.y < -10:
            jump_to(1)
