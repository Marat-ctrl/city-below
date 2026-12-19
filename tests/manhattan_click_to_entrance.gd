extends SceneTree

var fails := 0
var checks := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        fails += 1

func run() -> void:
    var scene = (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    expect(scene.borough_map.opened, "F3 lands directly in the 2D map")
    expect(scene.current_index >= 0 and scene.camera.current, "closing the map reveals a station, not an atlas floor")
    if not scene.has_method("teleport_to_entrance"):
        expect(false,"map entrance callback exists")
        quit(1)
        return
    scene.set_physics_process(false)
    scene.borough_map.set_open(false)
    var known := []
    for row in scene.evidence.entries:
        if row.get("stop_id","") in ["142","R23","110","726","106","A05"] and not row["kind"] in known:
            known.append(row["kind"])
            var prior: Dictionary = scene.last_map_entry.duplicate()
            scene.borough_map.open_overview()
            expect(scene.teleport_to_entrance(row), "official pin can travel: "+row["id"])
            var geo: Vector2 = scene.position_on_map()
            expect(scene.street_active and scene.camera.current and is_instance_valid(scene.arrival_marker),
                "arrival has ground, marker and live 3D camera: "+row["id"])
            var exact: Vector3 = scene.project(row["lat"],row["lon"])
            expect(Vector2(scene.body.global_position.x,scene.body.global_position.z).distance_to(Vector2(exact.x,exact.z)) < .003,
                "body placed at the official point, not at station centroid")
            scene.show_overview()
            expect(scene.borough_map.opened and scene.last_map_entry["id"] == row["id"], "Home preserves the anchor")
            scene.borough_map.set_open(false)
            scene._exit_key()
            expect(scene.last_map_entry.is_empty() and not scene.street_active,"E/X returns to station")
            var forge: Dictionary = row.duplicate()
            forge["lon"] = float(row["lon"]) + .002
            expect(not scene.teleport_to_entrance(forge),"cannot substitute different coordinates into a known ID")
    expect(known.size() >= 5,"different official access types exercised")
    expect(not is_instance_valid(scene.get_node_or_null("ManhattanAtlas")),"separate 3D map removed")
    print("Map jump integration: %d checks, %d failures." % [checks,fails])
    quit(fails)
