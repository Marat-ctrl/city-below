extends Node3D

const LEAF_TRAVEL := .636
const DOOR_SECONDS := .9
const WHEEL_RADIUS := .4318
const BADGE_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D badges : source_color, filter_linear_mipmap, repeat_disable;
instance uniform int slot = 0;

void fragment() {
    vec2 face = (UV - 0.5) * vec2(1.20,1.23) + 0.5;
    vec2 tile = vec2(float(slot % 8),float(slot / 8));
    vec4 mark = texture(badges, (tile + clamp(face,vec2(0.015),vec2(0.985))) / vec2(8.0,4.0));
    ALBEDO = mix(vec3(0.012,0.014,0.017), mark.rgb, mark.a);
}
"""

static var _badge_mesh: QuadMesh
static var _badge_material: ShaderMaterial

var model: Node3D
var body: MeshInstance3D
var _front_badge: MeshInstance3D
var leaves: Array[Node3D] = []
var wheels: Array[Node3D] = []
var opening := 0.0
var door_side := 0
var _model_side := 1
var _wheel_angle := 0.0
var _last_position := Vector3.INF


func configure(source: Node3D, skin: ShaderMaterial, glass: ShaderMaterial, badges: Texture2D) -> void:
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
        if part.mesh.get_surface_count() > 1:
            part.set_surface_override_material(1, glass)
        part.lod_bias = 8.0
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if prefix == "A_":
        _make_front_badge(badges)


func _make_front_badge(badges: Texture2D) -> void:
    if _badge_mesh == null:
        _badge_mesh = QuadMesh.new()
        _badge_mesh.size = Vector2(.49, .458)
        var shader := Shader.new()
        shader.code = BADGE_CODE
        _badge_material = ShaderMaterial.new()
        _badge_material.shader = shader
        _badge_material.set_shader_parameter("badges", badges)
    _front_badge = MeshInstance3D.new()
    _front_badge.name = "ServiceBadge"
    _front_badge.mesh = _badge_mesh
    _front_badge.material_override = _badge_material
    _front_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    model.add_child(_front_badge)
    _front_badge.position = Vector3(-.82, 2.64, -7.519)
    _front_badge.rotation.y = PI


func show_car(plate: int, reversed: bool, route_badge: int, lamp: float) -> void:
    _model_side = -1 if reversed else 1
    model.rotation.y = PI if reversed else 0.0
    body.set_instance_shader_parameter("plate", plate)
    body.set_instance_shader_parameter("cab_end", lamp)
    body.set_instance_shader_parameter("route_badge", route_badge)
    if is_instance_valid(_front_badge):
        _front_badge.set_instance_shader_parameter("slot", route_badge)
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
