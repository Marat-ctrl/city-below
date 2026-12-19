extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    expect(scene.citywide_mode and scene.stops.size() == 499,"496 public stations including SIR, plus three separate deck records")
    expect(scene.lines.size() == 29 and scene.camera.far >= 3000.0,"28 subway services plus separate railway; longer view")
    expect(scene.evidence.entries.size() == 2120,"both public entrance inventories were loaded")
    expect(scene.street_active and not scene.borough_map.opened,"city starts in the outdoor world")
    expect(scene.track_mesh.get_meta("streamed_chunks",0) <= 148,"rail mesh is bounded by the streaming cap")
    var covered := 0
    var names := {}
    for station: Dictionary in scene.stops:
        names[station.get("borough","M")] = true
        var arrived: Array = scene.traffic.next_arrivals(station["id"],6)
        if not arrived.is_empty():
            covered += 1
    expect(names.size() == 5,"all boroughs appear")
    expect(covered==499,"every modeled deck receives ETA results from real game runs (%d)" % covered)
    for id in ["142","A41","D43","R09","414","S31","S09"]:
        expect(scene.by_id.has(id),"playable location "+id)
        if not scene.by_id.has(id): continue
        scene.select_station(scene.by_id[id])
        for frame in 2: await physics_frame
        var at: Vector3 = scene.body.global_position
        var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(
            PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*.7,1,[scene.body.get_rid()]))
        expect(not hit.is_empty(),"walkable public platform "+id)
        expect(scene.terrain.visible or scene.stops[scene.current_index]["environment"]=="tunnel",
            "street ground for outdoor environment "+id)
        expect(scene.track_mesh.get_meta("streamed_chunks",0) > 0 and scene.track_mesh.get_meta("streamed_chunks",0) <= 148,
            "some local rails loaded, culling still bounded")
    var raw_entries: Array = scene.evidence.entries
    for id in ["D43","R09","414","S31"]:
        var entry := {}
        var complex: String = scene.stops[scene.by_id[id]]["complex"]
        for candidate: Dictionary in raw_entries:
            if candidate.get("stop_id","")==id:
                entry = candidate
                break
            elif entry.is_empty() and candidate.get("complex","") == complex:
                entry = candidate
        var before: Vector3 = scene.body.global_position
        expect(not entry.is_empty() and not scene.teleport_to_entrance(entry),"city disables the old teleport at "+id)
        expect(scene.body.global_position == before,"the old call never moves the player")
    print("Citywide play: %d stations, %d arrival boards, %d checks, %d failures." % [scene.stops.size(),covered,checks,failures])
    scene.queue_free()
    await process_frame
    await process_frame
    quit(failures)
