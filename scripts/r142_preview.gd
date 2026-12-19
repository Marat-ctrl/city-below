extends Node3D

const STEEL = preload("res://materials/r142_steel.gdshader")
const DOOR_HALF_WIDTH := 0.675
const DOOR_TRAVEL := 0.63
const DOOR_REACH := 2.6
const FLOOR_Y := 1.2488
const CAB_GATE_Z := 5.99
const FRONT_GATE_Z := 7.59
const REAR_GATE_Z := -7.76

@export var intermediate := false

var doors: Dictionary = {}
var session_materials: Dictionary = {}
var body_bounds: AABB
var bogies: Dictionary = {}

func _ready() -> void:
    add_to_group("preview_train")
    _set_materials()
    _build_collision()

func _set_materials() -> void:
    var steel := _steel(Vector3(0.46, 0.48, 0.51), 1.0, false)
    var roof := _steel(Vector3(0.36, 0.39, 0.41), 1.0, true)
    var door_steel := _steel(Vector3(0.34, 0.37, 0.39), 0.68, false)
    var trim_steel := _steel(Vector3(0.46, 0.48, 0.51), 0.42, false)
    var glass := StandardMaterial3D.new()
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.cull_mode = BaseMaterial3D.CULL_BACK
    glass.albedo_color = Color(0.53, 0.64, 0.66, 0.20)
    glass.roughness = 0.15
    glass.metallic = 0.10
    glass.render_priority = 1
    var floor_mat := ShaderMaterial.new()
    floor_mat.shader = preload("res://materials/r142_floor.gdshader")
    session_materials = {
        "exterior wear": steel, "inherited patina": roof, "door stainless": door_steel,
        "satin stainless": trim_steel, "glazing": glass, "charcoal floor": floor_mat,
    }

    for mesh_node in $R142_A.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := mesh_node as MeshInstance3D
        var box := (global_transform.affine_inverse() * mesh_instance.global_transform) * mesh_instance.get_aabb()
        body_bounds = box if not body_bounds.has_volume() else body_bounds.merge(box)
        if mesh_instance.name in [&"BogiePositive", &"BogieNegative"]:
            bogies[String(mesh_instance.name)] = {
                "node": mesh_instance,
                "rest": to_local(mesh_instance.global_position),
            }
        var name_parts := String(mesh_instance.name).split("_")
        if name_parts.size() == 4 and name_parts[0] == "Door":
            var key := name_parts[1] + "_" + name_parts[2]
            if not doors.has(key):
                doors[key] = _door("side")
            mesh_instance.position.x += 0.028 if name_parts[1] == "L" else -0.028
            doors[key]["leaves"][name_parts[3]] = _leaf(mesh_instance)
        elif mesh_instance.name == "CabDoor":
            _add_hinged_door("CabDoor", mesh_instance, Vector3(-0.418, FLOOR_Y, 5.952))
        elif mesh_instance.name == "FrontDoor":
            _add_hinged_door("FrontDoor", mesh_instance, Vector3(0.422, FLOOR_Y, 7.573))
        elif name_parts.size() == 2 and name_parts[0] in ["RearDoor", "End1", "End2"]:
            var key := name_parts[0]
            if not doors.has(key):
                doors[key] = _door("rear")
            doors[key]["leaves"][name_parts[1]] = _leaf(mesh_instance)
        for i in mesh_instance.mesh.get_surface_count():
            var mat := mesh_instance.mesh.surface_get_material(i)
            if mat != null:
                var material_name := mat.resource_name.to_lower()
                for hint in session_materials:
                    if hint in material_name:
                        mesh_instance.set_surface_override_material(i, session_materials[hint])
                        break

func _steel(tone: Vector3, wear: float, roof: bool) -> ShaderMaterial:
    var material := ShaderMaterial.new()
    material.shader = STEEL
    material.set_shader_parameter("steel_tone", tone)
    material.set_shader_parameter("wear_strength", wear)
    material.set_shader_parameter("roof", roof)
    return material

func _door(kind: String) -> Dictionary:
    return {"kind": kind, "leaves": {}, "gate": null, "open": false, "slide": null}

func _leaf(mesh: MeshInstance3D) -> Dictionary:
    var center := to_local(mesh.to_global(mesh.get_aabb().get_center()))
    return {"node": mesh, "rest": mesh.position, "center": center}

func _add_hinged_door(key: String, mesh: MeshInstance3D, at: Vector3) -> void:
    var hinge := Node3D.new()
    hinge.name = key + "Hinge"
    add_child(hinge)
    hinge.position = at
    mesh.reparent(hinge)
    doors[key] = _door("hinged")
    doors[key]["hinge"] = hinge

func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
    var part := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    part.shape = shape
    body.add_child(part)
    part.position = at
    return part

func _build_collision() -> void:
    var body := $Body as StaticBody3D
    _box(body, Vector3(0.0, FLOOR_Y - 0.09, 0.0), Vector3(2.62, 0.18, 15.43))
    _box(body, Vector3(0.0, 3.19, 0.0), Vector3(2.56, 0.12, 14.8))
    if intermediate:
        _crosswall(body, "End1", 7.68, -0.49, 0.49)
        _crosswall(body, "End2", -7.68, -0.49, 0.49)
    else:
        _crosswall(body, "CabDoor", CAB_GATE_Z, -0.418, 0.285)
        _crosswall(body, "FrontDoor", FRONT_GATE_Z, -0.435, 0.435)
        _crosswall(body, "RearDoor", REAR_GATE_Z, -0.49, 0.49)
    for side in ["L", "R"]:
        var x := -1.29 if side == "L" else 1.29
        var a := -7.62
        var pairs: Array[Dictionary] = []
        for key in doors:
            if key.begins_with(side + "_"):
                var door: Dictionary = doors[key]
                var leaves: Array = door["leaves"].values()
                if leaves.size() != 2:
                    continue
                var center: Vector3 = (leaves[0]["center"] + leaves[1]["center"]) * 0.5
                door["center_z"] = center.z
                pairs.append(door)
        pairs.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return left["center_z"] < right["center_z"])
        for door in pairs:
            var z: float = door["center_z"]
            var b := z - DOOR_HALF_WIDTH
            _box(body, Vector3(x, 2.19, (a + b) * 0.5), Vector3(0.10, 2.09, b - a))
            door["gate"] = _box(body, Vector3(x, 2.19, z), Vector3(0.13, 2.09, DOOR_HALF_WIDTH * 2.0))
            a = z + DOOR_HALF_WIDTH
        _box(body, Vector3(x, 2.19, (a + 7.62) * 0.5), Vector3(0.10, 2.09, 7.62 - a))

func _crosswall(body: StaticBody3D, key: String, z: float, left: float, right: float) -> void:
    var side := 1.305
    _box(body, Vector3((left - side) * 0.5, 2.19, z), Vector3(left + side, 2.09, 0.12))
    _box(body, Vector3((right + side) * 0.5, 2.19, z), Vector3(side - right, 2.09, 0.12))
    var gate := _box(body, Vector3((left + right) * 0.5, 2.19, z), Vector3(right - left, 2.09, 0.12))
    if doors.has(key):
        doors[key]["gate"] = gate

func closest_door(world_position: Vector3, view: Vector3 = Vector3.ZERO) -> Dictionary:
    var player := to_local(world_position)
    var nearest: Dictionary = {}
    var best_score := INF
    for key in doors:
        var door: Dictionary = doors[key]
        var gate := door["gate"] as CollisionShape3D
        if gate == null:
            continue
        var offset := Vector2(gate.position.x - player.x, gate.position.z - player.z)
        var distance := offset.length()
        if distance >= DOOR_REACH:
            continue
        if door["kind"] != "side":
            if absf(offset.x) > 0.92 or distance > 1.85:
                continue
            if key == "CabDoor" and player.y < FLOOR_Y - 0.30:
                continue
        var aim := 0.0
        if not view.is_zero_approx() and distance > 0.10:
            var direction := Vector3(view.x, 0.0, view.z).normalized()
            var to_door := (global_basis * Vector3(offset.x, 0.0, offset.y)).normalized()
            aim = direction.dot(to_door)
        var score := distance - 0.55 * aim
        if score < best_score:
            best_score = score
            nearest = {"door": door, "score": score}
    return nearest

func toggle_doors_at(world_position: Vector3) -> String:
    var candidate := closest_door(world_position)
    if candidate.is_empty():
        return "Подойди ближе к двери"
    return toggle_door(candidate["door"], world_position)

func toggle_door(nearest: Dictionary, world_position: Vector3) -> String:
    var player := to_local(world_position)
    var gate := nearest["gate"] as CollisionShape3D
    var opening: bool = not nearest["open"]
    var width := (gate.shape as BoxShape3D).size.x
    var in_opening := absf(player.x - gate.position.x) < width * 0.5 + 0.28 and absf(player.z - gate.position.z) < 0.45
    if nearest["kind"] == "side":
        in_opening = absf(player.x - gate.position.x) < 0.48 and absf(player.z - gate.position.z) < DOOR_HALF_WIDTH + 0.22
    if not opening and in_opening:
        return "Отойди от проёма, чтобы закрыть двери"

    return _set_door(nearest, opening)

func secure_exterior_doors() -> bool:
    var waiting := false
    for key in doors:
        var door: Dictionary = doors[key]
        if key == "CabDoor":
            continue
        if door["open"]:
            _set_door(door, false)
            waiting = true
        else:
            var slide := door["slide"] as Tween
            waiting = waiting or (slide != null and slide.is_running())
    return waiting

func _set_door(door: Dictionary, opening: bool) -> String:
    var gate := door["gate"] as CollisionShape3D
    door["open"] = opening
    var current := door["slide"] as Tween
    if current and current.is_valid():
        current.kill()
    var slide := create_tween().set_parallel(true)
    door["slide"] = slide
    slide.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    if opening and door["kind"] == "hinged":
        slide.finished.connect(func() -> void: gate.set_deferred("disabled", true))
    else:
        gate.set_deferred("disabled", opening)
    if door["kind"] == "hinged":
        var hinge := door["hinge"] as Node3D
        slide.tween_property(hinge, "rotation:y", -deg_to_rad(100.0) if opening else 0.0, 0.64)
        return "Дверь открыта" if opening else "Дверь закрыта"

    for half in door["leaves"]:
        var leaf: Dictionary = door["leaves"][half]
        var rest: Vector3 = leaf["rest"]
        if door["kind"] == "rear":
            var end_x := rest.x
            if opening:
                var center: Vector3 = leaf["center"]
                end_x += 0.51 * signf(center.x)
            slide.tween_property(leaf["node"], "position:x", end_x, 0.64)
            continue
        var end_z := rest.z
        if opening:
            var center: Vector3 = leaf["center"]
            end_z += DOOR_TRAVEL * signf(center.z - float(door["center_z"]))
        slide.tween_property(leaf["node"], "position:z", end_z, 0.64)
    if door["kind"] == "rear":
        return "Межвагонная дверь открыта" if opening else "Межвагонная дверь закрыта"
    return "Двери открыты" if opening else "Двери закрыты"
