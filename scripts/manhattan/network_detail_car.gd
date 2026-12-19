extends Node3D

const LEAF_TRAVEL := .636
const DOOR_SECONDS := .9
const WHEEL_RADIUS := .4318
const HALF_TRUCK_SPACING := 5.4864
const HALF_LINK_SPACING := 7.24
const COUPLER_HEIGHT := .771525
const COUPLER_REACH := .5832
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
var _trucks: Array[Node3D] = []
var _truck_home: Array[Transform3D] = []
var _links: Array[Node3D] = []
var _link_home: Array[Transform3D] = []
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
    for suffix in ["Truck1","Truck2"]:
        var truck := model.get_node(prefix+suffix) as Node3D
        _trucks.append(truck)
        _truck_home.append(truck.transform)
        for node in truck.get_children():
            wheels.append(node)
    for suffix in ["LinkF","LinkR"]:
        var coupler := model.get_node(prefix+suffix) as Node3D
        _links.append(coupler)
        _link_home.append(coupler.transform)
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


func follow_track(travel_front: Transform3D, travel_rear: Transform3D, direction: int) -> void:
    var fore := travel_front.origin.distance_squared_to(global_position)
    var aft := travel_rear.origin.distance_squared_to(global_position)
    if fore > 8.5*8.5 or aft > 8.5*8.5 or fore < 9.0 or aft < 9.0:
        reset_trucks()
        return
    var reversed := direction*_model_side < 0
    var front := travel_rear if reversed else travel_front
    var rear := travel_front if reversed else travel_rear
    _place_truck(_trucks[0],rear,reversed)
    _place_truck(_trucks[1],front,reversed)


func _place_truck(truck: Node3D, rail: Transform3D, reversed: bool) -> void:
    var frame := rail.basis.rotated(rail.basis.y.normalized(),PI) if reversed else rail.basis
    truck.global_transform = Transform3D(frame,rail.origin+rail.basis.y*WHEEL_RADIUS)


func reset_trucks() -> void:
    for i in _trucks.size():
        _trucks[i].transform = _truck_home[i]


func follow_couplers(previous: Vector3, next: Vector3) -> void:
    _aim_coupler(0,previous if _model_side == 1 else next,-1)
    _aim_coupler(1,next if _model_side == 1 else previous,1)


func _aim_coupler(index: int, joint: Vector3, extension: int) -> void:
    var link := _links[index]
    var half := .5*(joint-link.global_position)
    if not joint.is_finite() or half.length_squared() < .09 or half.length_squared() > 1.44:
        link.transform = _link_home[index]
        return
    var reach := Vector3(1,1,half.length()/COUPLER_REACH)
    link.global_basis = Basis.looking_at(-half*extension,global_basis.y).scaled_local(reach)


static func distance_to_surface(point: Vector3, pose: Transform3D) -> float:
    var local := pose.affine_inverse() * point
    var bounds := Vector3(BODY_HALF_WIDTH, ROOF_LEVEL * .5, BODY_HALF_LENGTH)
    return ((local - Vector3.UP * bounds.y).abs() - bounds).max(Vector3.ZERO).length()


static func hull_blocks_step(from: Vector3, to: Vector3, radius: float, platform_side: int,
        door_slots: Array[float] = DOOR_BAYS, half_width := BODY_HALF_WIDTH,
        half_length := BODY_HALF_LENGTH, floor_y := FLOOR_LEVEL, roof_y := ROOF_LEVEL,
        door_half_width := DOOR_HALF_WIDTH, door_height := INF, height_margin := .34) -> bool:
    var start := Vector2(from.x, from.z)
    var motion := Vector2(to.x-from.x, to.z-from.z)
    if motion.length_squared() < .00000001:
        return false
    var bounds := Vector2(half_width + radius, half_length + radius)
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
    if foot >= roof_y or foot + WALKER_HEIGHT <= floor_y:
        return false
    var at := start + motion * first
    if (face == 0 and platform_side != 0 and at.x*platform_side > 0.0
            and absf(foot-floor_y) < height_margin and foot+WALKER_HEIGHT <= floor_y+door_height):
        for centre in door_slots:
            if absf(at.y-centre) <= door_half_width-radius:
                return false
    return true
