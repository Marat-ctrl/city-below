extends SceneTree

const SCENE := preload("res://scenes/city_preview.tscn")
const SECONDS := 90


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var traffic = scene.traffic
    var conflicts := {}
    var visible_contacts := 0
    var routes := {}
    var stops := {}
    for step in range(SECONDS+1):
        traffic._refresh_heads()
        var grid := {}
        for head: Dictionary in traffic._head_rows:
            if not head.rail_visible or not traffic._has_rail(head): continue
            if head.dwell and not traffic._exit_only(head.call_kind):
                routes[head.run.corridor.route] = true
                stops[head.station_id] = true
            var a: Dictionary = traffic._spacing_sample(head)
            var key: Vector2i = traffic._spacing_cell(a.pose.origin)
            for x in range(-2,3):
                for z in range(-2,3):
                    var bin := key+Vector2i(x,z)
                    if not grid.has(bin): continue
                    for b: Dictionary in grid[bin]:
                        if a.pose.origin.distance_squared_to(b.pose.origin) > 190*190: continue
                        if not traffic._consists_touch(traffic._spacing_body(a),traffic._spacing_body(b)): continue
                        var id := str(head.run.id," ",b.head.run.id)
                        if conflicts.has(id): continue
                        conflicts[id] = true
                        print("Schedule conflict at ",step," s: ",id," near ",a.pose.origin)
                        var batch: Array = traffic.sample_near(a.pose.origin,350.0,95.0)
                        for i in batch.size():
                            for j in i:
                                if traffic._consists_touch(batch[i],batch[j]):
                                    visible_contacts += 1
            if not grid.has(key): grid[key]=[]
            grid[key].append(a)
        if step<SECONDS: traffic.advance(1.0)
    print("Traffic audit: ",SECONDS," seconds, 1 Hz, ",traffic._runs.size()," runs, ",
        routes.size()," routes and ",stops.size()," stops accepting passengers, ",
        conflicts.size()," conflicting schedule pairs, ",visible_contacts," overlaps in 3D samples.")
    scene.queue_free()
    await process_frame
    await process_frame
    # Raw schedule conflicts are reported separately from the visible-fleet regression.
    quit(1 if visible_contacts>0 else 0)
