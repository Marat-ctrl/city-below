extends Node3D

const LEAF_TRAVEL := .636
const DOOR_SECONDS := .9
const WHEEL_RADIUS := .4318
const BODY_HALF_WIDTH := 1.35
const BODY_HALF_LENGTH := 7.49
const DOOR_HALF_WIDTH := .634
const DOOR_PITCH := 4.8006
const DOOR_BAYS: Array[float] = [-DOOR_PITCH, 0.0, DOOR_PITCH]
const FLOOR_LEVEL := 1.11125
const ROOF_LEVEL := 3.42
const WALKER_HEIGHT := 1.77
const SALOON_LIGHT_LAYER := 1 << 1

static var _shadow_mesh: PlaneMesh

var model: Node3D
var body: MeshInstance3D
var _sign_meshes: Array[MeshInstance3D] = []
var leaves: Array[Node3D] = []
var wheels: Array[Node3D] = []
var _saloon_lights: Array[OmniLight3D] = []
var _saloon_lit := false
var opening := 0.0
var door_side := 0
var _model_side := 1
var _wheel_angle := 0.0
var _last_position := Vector3.INF


func configure(source: Node3D, skin: ShaderMaterial, glass: ShaderMaterial) -> void:
    model = source.duplicate() as Node3D
    add_child(model)
    model.position = Vector3.ZERO
    var prefix := source.name.right(1) + "_"
    body = model.get_node(prefix + "Body")
    for suffix in ["LF", "LR", "RF", "RR"]:
        leaves.append(model.get_node(prefix + "Doors" + suffix))
    for suffix in ["Truck1", "Truck2"]:
        for node in model.get_node(prefix + suffix).get_children():
            wheels.append(node)
    for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
        part.set_surface_override_material(0, skin)
        if part == body or "_Interior" in part.name:
            _sign_meshes.append(part)
        if part == body or "_Interior" in part.name or "Door" in part.name or "Fixtures" in part.name:
            part.layers |= SALOON_LIGHT_LAYER
        if part.mesh.get_surface_count() > 1:
            part.set_surface_override_material(1, glass)
        part.lod_bias = 8.0
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _make_contact_shadow()


func _make_contact_shadow() -> void:
    if _shadow_mesh == null:
        _shadow_mesh = PlaneMesh.new()
        _shadow_mesh.size = Vector2(2.42, 14.8)
        var material := ShaderMaterial.new()
        material.shader = preload("res://materials/network_bogie_shadow.gdshader")
        _shadow_mesh.material = material
    var shadow := MeshInstance3D.new()
    shadow.name = "BedContact"
    shadow.mesh = _shadow_mesh
    shadow.position.y = -.222
    shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(shadow)


func set_saloon_lit(lit: bool) -> void:
    if lit == _saloon_lit:
        return
    _saloon_lit = lit
    if lit and _saloon_lights.is_empty():
        # Match the player R62A's fluorescent fill without casting shadows
        # or lighting the station outside the car's dedicated layer.
        for i in range(-2,3):
            var lamp := OmniLight3D.new()
            lamp.position = Vector3(0,2.86,i*2.88)
            lamp.light_color = Color("#f0f4d0")
            lamp.light_energy = .66
            lamp.omni_range = 3.47
            lamp.light_size = .024
            lamp.light_specular = .018
            lamp.light_cull_mask = SALOON_LIGHT_LAYER
            lamp.shadow_enabled = false
            add_child(lamp)
            _saloon_lights.append(lamp)
    for lamp in _saloon_lights:
        lamp.visible = lit


func show_car(plate: int, reversed: bool, route_badge: int, lamp: float) -> void:
    _model_side = -1 if reversed else 1
    model.rotation.y = PI if reversed else 0.0
    body.set_instance_shader_parameter("plate", plate)
    body.set_instance_shader_parameter("cab_end", lamp)
    for face in _sign_meshes:
        face.set_instance_shader_parameter("route_badge", route_badge)
    reset_motion()
    visible = true


func reset_motion() -> void:
    for leaf in leaves:
        leaf.position.z = 0.0
    opening = 0.0
    door_side = 0
    _last_position = Vector3.INF


func position_car(pose: Transform3D, lamp: float, side: int, open: bool, delta: float) -> void:
    global_transform = pose
    if _last_position.is_finite():
        var movement := (pose.origin - _last_position).dot(-pose.basis.z)
        if absf(movement) < 15.0:
            _wheel_angle = fposmod(_wheel_angle - movement * _model_side / WHEEL_RADIUS, TAU)
    _last_position = pose.origin
    for wheel in wheels:
        wheel.rotation.x = _wheel_angle
    body.set_instance_shader_parameter("cab_end", lamp)
    if side != 0 and opening < .001:
        door_side = side
    opening = move_toward(opening, float(open and side == door_side), delta / DOOR_SECONDS)
    var local_side := door_side * _model_side
    for i in leaves.size():
        var leaf_side := -1 if i < 2 else 1
        var slide := LEAF_TRAVEL * smoothstep(0.0, 1.0, opening) if leaf_side == local_side else 0.0
        leaves[i].position.z = -slide if i % 2 == 0 else slide


static func distance_to_surface(point: Vector3, pose: Transform3D) -> float:
    var local := pose.affine_inverse() * point
    var bounds := Vector3(BODY_HALF_WIDTH, ROOF_LEVEL * .5, BODY_HALF_LENGTH)
    return ((local - Vector3.UP * bounds.y).abs() - bounds).max(Vector3.ZERO).length()


static func hull_blocks_step(from: Vector3, to: Vector3, radius: float, platform_side: int,
        door_slots: Array[float] = DOOR_BAYS) -> bool:
    var start := Vector2(from.x, from.z)
    var motion := Vector2(to.x-from.x, to.z-from.z)
    if motion.length_squared() < .00000001:
        return false
    var bounds := Vector2(BODY_HALF_WIDTH + radius, BODY_HALF_LENGTH + radius)
    if absf(start.x) < bounds.x and absf(start.y) < bounds.y:
        # A passing car can approach an observer who is already inside its
        # swept margin. Permit stepping outward along the nearest hull face.
        var axis := 0 if bounds.x-absf(start.x) < bounds.y-absf(start.y) else 1
        if start[axis] * motion[axis] >= 0.0:
            return false
    var first := 0.0
    var last := 1.0
    var face := -1
    for axis in 2:
        if absf(motion[axis]) < .00001:
            if absf(start[axis]) > bounds[axis]:
                return false
            continue
        var a := (-bounds[axis]-start[axis])/motion[axis]
        var b := (bounds[axis]-start[axis])/motion[axis]
        var entry := minf(a,b)
        if entry >= first:
            first = entry
            face = axis
        last = minf(last,maxf(a,b))
        if last < first:
            return false
    var foot := lerpf(from.y,to.y,first)
    if foot >= ROOF_LEVEL or foot + WALKER_HEIGHT <= FLOOR_LEVEL:
        return false
    var at := start + motion * first
    if face == 0 and platform_side != 0 and at.x*platform_side > 0.0 and absf(foot-FLOOR_LEVEL) < .34:
        for centre in door_slots:
            if absf(at.y-centre) <= DOOR_HALF_WIDTH-radius:
                return false
    return true
