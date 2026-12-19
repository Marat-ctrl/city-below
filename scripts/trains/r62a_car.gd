extends Node3D
## The GLB faces -Z. Keep the origin at top of rail between the two truck centres.
const HALF_TRUCK_SPACING := 5.4864
const HALF_WHEELBASE := 1.0414
const WHEEL_RADIUS := 0.4318
const LEAF_TRAVEL := 0.636
const LINK_REACH := 0.5832
const DOOR_PITCH := 4.8006
# Extra render layer for surfaces that see the car's fluorescent lamps.
const CABIN_LAYER := 1 << 1

var facing: int
var body: MeshInstance3D
var rear: Node3D
var front: Node3D
var north_link: Node3D
var south_link: Node3D
var axles: Array[Node3D] = []
var leaves: Array[Node3D] = []
var gates: Array[CollisionShape3D] = []
var cab_door: MeshInstance3D
var cab_gate: CollisionShape3D
var hull := StaticBody3D.new()

func configure(source: Node3D, index: int, direction: int) -> void:
    facing = direction
    var model := source.duplicate() as Node3D
    model.position = Vector3.ZERO
    add_child(model)
    var prefix := source.name.right(1) + "_"
    body = model.get_node(prefix + "Body")
    body.set_instance_shader_parameter("plate", index)
    north_link = model.get_node(prefix + ("LinkF" if facing == 1 else "LinkR"))
    south_link = model.get_node(prefix + ("LinkR" if facing == 1 else "LinkF"))
    rear = model.get_node(prefix + "Truck1")
    front = model.get_node(prefix + "Truck2")
    for truck in [rear, front]:
        for wheel in truck.get_children():
            axles.append(wheel)
    cab_door = model.get_node_or_null(prefix + "CabDoor")
    for suffix in ["LF", "LR", "RF", "RR"]:
        leaves.append(model.get_node(prefix + "Doors" + suffix))
    for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
        if part == body or part == cab_door or "Doors" in part.name or "Interior" in part.name or "Fixtures" in part.name:
            part.layers |= CABIN_LAYER
        if "Doors" in part.name or part == cab_door:
            part.lod_bias = 8.0
        elif "Truck" in part.name or "Underfloor" in part.name:
            part.lod_bias = 0.55
        elif "Interior" in part.name or "Fixtures" in part.name:
            part.lod_bias = 0.75
            if "Fixtures" in part.name:
                part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                part.visibility_range_end = 85.0
    _build_collision(prefix == "A_")

func _box(center: Vector3, size: Vector3) -> CollisionShape3D:
    var shape := BoxShape3D.new()
    shape.size = size
    var solid := CollisionShape3D.new()
    solid.shape = shape
    solid.position = center
    hull.add_child(solid)
    return solid

func _build_collision(cab: bool) -> void:
    hull.name = "Boarding"
    hull.collision_layer = 2
    hull.collision_mask = 0
    add_child(hull)
    _box(Vector3(0, 1.01125, 0), Vector3(2.62, 0.20, 14.96))
    _box(Vector3(0, 3.24, 0), Vector3(2.58, 0.22, 14.96))
    if cab:
        cab_gate = _box(Vector3(.82, 2.12, -6.443), Vector3(.79, 2.02, .062))
        _box(Vector3(.435, 2.12, -6.92), Vector3(.05, 2.04, .98))
        _box(Vector3(.82, 1.6, -7.18), Vector3(.79, 1.0, .45))
    for side in [-1, 1]:
        _box(Vector3(0, 2.1, side*7.405), Vector3(2.62, 2.0, 0.16))
        for end in [-1, 1]:
            # Side walls include the bench seats, with openings at each door pair.
            _box(Vector3(side*1.0, 2.1, end*2.4), Vector3(0.62, 2.0, 3.53))
            if cab and side == 1 and end == -1:
                _box(Vector3(1.26, 2.1, -6.44), Vector3(.1, 2.0, 2.02))
            else:
                _box(Vector3(side*1.0, 2.1, end*6.44), Vector3(0.62, 2.0, 2.02))
        if cab and side == -1:
            _box(Vector3(side*0.56, 2.1, -side*6.94), Vector3(0.33, 2.0, 1.06))
        for bay in [-1, 0, 1]:
            gates.append(_box(Vector3(side*1.25, 2.1, DOOR_PITCH*bay), Vector3(0.08, 2.0, 1.27)))

func set_doors(platform_side: int, amount: float) -> void:
    # Left/right are local to each car, including the two reversed A cars.
    var left := platform_side * facing < 0
    var opening := smoothstep(0.0, 1.0, amount)
    for i in leaves.size():
        var travel := LEAF_TRAVEL * opening if (i < 2) == left else 0.0
        leaves[i].position.z = -travel if i % 2 == 0 else travel
    for i in gates.size():
        gates[i].disabled = (i < 3) == left and amount >= 0.9

func _truck_pose(route: Curve3D, offset: float) -> Transform3D:
    var a := route.sample_baked(offset - HALF_WHEELBASE)
    var b := route.sample_baked(offset + HALF_WHEELBASE)
    var along := (b - a).normalized() * facing
    return Transform3D(Basis.looking_at(along), (a+b)*0.5 + Vector3.UP*WHEEL_RADIUS)

func place(route: Curve3D, center: float, distance: float) -> void:
    var a := _truck_pose(route, center - facing*HALF_TRUCK_SPACING)
    var b := _truck_pose(route, center + facing*HALF_TRUCK_SPACING)
    transform = Transform3D(Basis.looking_at(b.origin - a.origin), (a.origin+b.origin)*0.5 - Vector3.UP*WHEEL_RADIUS)
    rear.global_transform = a
    front.global_transform = b
    var angle := -facing * distance / WHEEL_RADIUS
    for wheel in axles:
        wheel.rotation.x = angle

func couple_to(next: Node3D) -> void:
    # Adjacent bodies can have different headings on a transition curve.
    # Pivot about the drawbar anchors and meet halfway between them.
    var half_span: Vector3 = (next.north_link.global_position - south_link.global_position)*0.5
    var reach := Vector3(1, 1, half_span.length()/LINK_REACH)
    south_link.global_basis = Basis.looking_at(-half_span * facing).scaled_local(reach)
    next.north_link.global_basis = Basis.looking_at(-half_span * next.facing).scaled_local(reach)
