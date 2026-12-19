extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var scene = (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    for i in 45:
        if scene.network_built: break
        await process_frame
    expect(scene.network_built,"network startup")
    if not scene.network_built:
        quit(1)
        return
    var ids := {}
    var complexes := {}
    var track_lines := 0
    var playable_transfers := 0
    expect(scene.stops.size() >= 145 and scene.stops.size() <= 156,"Manhattan stop count")
    for station: Dictionary in scene.stops:
        ids[station["id"]] = true
        complexes[scene._complex_key(station)] = true
    expect(ids.size() == scene.stops.size(),"unique MTA parent IDs")
    for id in ["142","139","Q05","B06","106"]:
        expect(ids.has(id),"station present: "+id)
    for line: Dictionary in scene.lines:
        if not line["paths"].is_empty(): track_lines += 1
        for path: Array in line["paths"]:
            expect(path.size() >= 2,"non-empty running geometry "+String(line["id"]))
    expect(track_lines >= 19,"valid passenger services")
    for edge: Dictionary in scene.official_transfers:
        expect(ids.has(edge["from"]) and ids.has(edge["to"]),"transfer within Manhattan")
    var label := ""
    var reached_complexes := {}
    var linked_complexes := 0
    for i in scene.stops.size():
        scene.select_station(i)
        for j in 5: await physics_frame
        var station: Dictionary = scene.stops[i]
        label = station["name"]
        expect(scene.current_index==i,"select "+label)
        var at: Vector3 = scene.body.global_position
        var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(
            PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*.6,1,[scene.body.get_rid()]))
        expect(not hit.is_empty(),"walkable floor "+label)
        if not reached_complexes.has(scene.loaded_complex):
            reached_complexes[scene.loaded_complex] = true
            playable_transfers += scene.corridor_count
            if scene.corridor_count > 0: linked_complexes += 1
    expect(linked_complexes >= 12,"major interchange complexes have corridors")
    expect(scene.track_ready,"3D rail kit generated")
    expect(scene.find_children("NYCBuildingShells","MeshInstance3D",true,false).is_empty(),"no exterior buildings")
    var current: int = scene.current_index
    scene.show_overview()
    expect(scene.borough_map.opened and scene.current_index==current and scene.camera.current,"overview opens the map without moving the player")
    print("Manhattan: %d stops, %d complexes, %d routed services, %d schematic corridors across %d complexes; %d checks, %d failures." % [scene.stops.size(),complexes.size(),track_lines,playable_transfers,linked_complexes,checks,failures])
    scene.queue_free()
    for i in 6: await process_frame
    quit(failures)
