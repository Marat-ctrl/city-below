extends SceneTree

const RENDERER := "res://scripts/manhattan/network_train_visuals.gd"
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    if not ResourceLoader.exists(RENDERER):
        print("Network train renderer is missing")
        quit(1)
        return
    var painter: Node3D = load(RENDERER).new()
    root.add_child(painter)
    var routes := ["1", "A", "N", "L", "5", "J", "B", "F"]
    var rows: Array = []
    for i in routes.size():
        rows.append({"id": "inbound%d" % i, "route": routes[i], "position": Vector3(0, 0, -(i * 71 + 9)), "basis": Basis.IDENTITY, "cars": 4})
    painter.update_trains(rows, Vector3.ZERO)
    expect(painter.get_meta("visible_trains") == 6, "six closest consists")
    expect(painter.get_meta("visible_cars") == 24, "four cars per displayed consist")
    var meshes := painter.find_children("*", "MultiMeshInstance3D", true, false)
    expect(meshes.size() == 6, "one batch per detail tier and wagon form")
    var triangles: Array[int] = []
    var route_slots := {}
    var tier_uses := PackedInt32Array([0,0,0])
    var native := DisplayServer.get_name() != "headless"
    for node: MultiMeshInstance3D in meshes:
        expect(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no NPC shadow map " + String(node.name))
        var batch := node.multimesh
        tier_uses[triangles.size()%3] += batch.visible_instance_count
        var triangle_count := 0
        for surface in batch.mesh.get_surface_count():
            triangle_count += batch.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size()/3
        triangles.append(triangle_count)
        if native:
            for i in batch.visible_instance_count:
                route_slots[roundi(batch.get_instance_custom_data(i).r)] = true
    for tier in tier_uses.size():
        expect(tier_uses[tier] > 0,"proxy tier %d is used in the camera sweep" % tier)
    for index in [0,3]:
        expect(triangles[index] > triangles[index+1]*2 and triangles[index+1] > triangles[index+2]*2
            and triangles[index+2] < 2600,"genuine near/mid/far reductions for both wagon forms %s" % str(triangles))
    if native:
        for state: Dictionary in painter._detailed.values():
            var car = state.node
            route_slots[int(car.body.get_instance_shader_parameter("route_badge"))] = true
        expect(route_slots.size() == 6, "six visible routes have separate glyphs")
    expect(painter._route_slot("6") != painter._route_slot("6X"), "local and express have distinct badge shapes")
    painter.clear()
    expect(painter.get_meta("visible_cars") == 0, "scene switch clears cars")
    for node: MultiMeshInstance3D in meshes:
        expect(node.multimesh.visible_instance_count == 0, "no stale batch after clear")
    painter.update_trains([{"id":"other", "route":"1", "position":Vector3(0,0,-30), "basis":Basis.IDENTITY, "cars":2}],Vector3.ZERO,
        func(_train_id: String, offset: float) -> Transform3D:
            return Transform3D(Basis.IDENTITY, Vector3(0 if offset < 1 else -7, 0, -30 + offset)))
    expect(absf(painter.car_pose("other", 1).origin.x + 7.0) < .01, "trail car uses sampled curve pose")
    print("NPC train check: triangle levels %s, %d failures" % [str(triangles), failures])
    quit(mini(1,failures))

func expect(ok: bool, label: String) -> void:
    if not ok:
        print("FAIL ", label)
        failures += 1
