extends Node3D
## Small cab dials on the original control stand. Only speed is a real measurement.
## The outer needles represent the brake / power input, not a pneumatic model.
var hands: Array[Node3D] = []

func _ready() -> void:
    var dial := StandardMaterial3D.new()
    dial.albedo_texture = preload("res://assets/trains/r62a_dials.png")
    dial.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    dial.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    dial.albedo_color = Color(0.88, 0.87, 0.82)
    var face := QuadMesh.new()
    face.size = Vector2(0.48, 0.16)
    face.material = dial
    var panel := MeshInstance3D.new()
    panel.mesh = face
    panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(panel)

    var hand := BoxMesh.new()
    hand.size = Vector3(0.003,0.048,0.001)
    var enamel := StandardMaterial3D.new()
    enamel.albedo_color = Color("ac2613")
    hand.material = enamel
    for i in 3:
        var pivot := Node3D.new()
        pivot.position = Vector3((i-1)*0.16,0,0.001)
        add_child(pivot)
        var needle := MeshInstance3D.new()
        needle.mesh = hand
        needle.position.y = 0.017
        needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        pivot.add_child(needle)
        hands.append(pivot)
    set_readings(0,0,false)

func set_readings(speed: float, power: float, braking: bool) -> void:
    hands[0].rotation.z = deg_to_rad(130 - 200 * float(braking or speed == 0.0))
    hands[1].rotation.z = deg_to_rad(130 - 260 * speed / (60*0.44704))
    hands[2].rotation.z = deg_to_rad(130 - 260 * power)
