extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(value: bool, why: String) -> void:
    if value: return
    print("FAIL ", why)
    failures += 1

func run() -> void:
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built:
        await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    for pair: Array in [["902","D16"],["D16","902"],["127","A27"]]:
        var from: int = scene.by_id[pair[0]]
        var to: int = scene.by_id[pair[1]]
        scene.select_station(from)
        scene.body.global_position = scene._transfer_portal_for(from,to).trigger_point() + Vector3.UP*.025
        if not scene.start_transfer(to):
            expect(false, str(pair) + " passage opens")
            continue
        var passage: Node3D = scene.active_passage
        var mesh: ArrayMesh = passage.get_node("PassageFinishes").mesh
        var eastern: bool = "902" in pair
        var has_vertical_tile := false
        var has_white_tile := false
        var has_dark_floor := false
        var has_overhead_steel := false
        for i in mesh.get_surface_count():
            var material := mesh.surface_get_material(i) as ShaderMaterial
            if material == null: continue
            has_vertical_tile = has_vertical_tile or material.resource_name == "connector_striped_tile"
            has_white_tile = has_white_tile or material.resource_name == "connector_white_tile"
            has_overhead_steel = has_overhead_steel or material.resource_name == "connector_ceiling_steel"
            if material.resource_name == "connector_floor":
                var tint: Color = material.get_shader_parameter("tint")
                has_dark_floor = tint.get_luminance() < .28
        expect(has_vertical_tile == eastern, str(pair) + " one ceramic stripe wall")
        expect(has_white_tile == eastern, str(pair) + " separate white tile wall")
        expect(has_dark_floor == eastern, str(pair) + " dark tiled floor")
        expect(has_overhead_steel == eastern, str(pair) + " overhead framing")
        if eastern:
            var guides := passage.find_children("PassageGuide*", "Label3D", true, false)
            expect(guides.size() >= 6, str(pair) + " repeated signs across the long passage")
    print("Times Square connector finishes: 14 checks, ", failures, " failures.")
    quit(failures)
