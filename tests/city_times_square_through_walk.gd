extends SceneTree

const HUB_CHAIN := ["A27", "127", "902", "D16", "724"]

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built:
        await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var first: int = scene.by_id[HUB_CHAIN[0]]
    scene.select_station(first)
    scene.body.global_position = scene.transfer_portals[first].trigger_point() + Vector3.UP*.025
    await physics_frame
    var checks := 0
    var steps := 0
    var max_step := 0.0
    for i in range(1,HUB_CHAIN.size()):
        var from: int = scene.by_id[HUB_CHAIN[i-1]]
        var to: int = scene.by_id[HUB_CHAIN[i]]
        var edge_name: String = HUB_CHAIN[i-1] + " to " + HUB_CHAIN[i]
        var before: Vector3 = scene.body.global_position
        if scene.current_index != from or not scene.start_transfer(to) or before != scene.body.global_position:
            fail(edge_name + " could not start walking from the previous landing")
            return
        var route: PackedVector3Array = scene.active_passage.walk_points()
        var path: PackedVector3Array = scene._world_transfer_paths[Vector2i(from, to)]
        if route[0].distance_to(path[-1]) < route[0].distance_to(path[0]): route.reverse()
        route.append(path[-1]-scene.transfer_portals[to].approach_direction()*.75)
        await physics_frame
        for k in range(1,route.size()):
            var limit := ceili(scene.body.global_position.distance_to(route[k])*17)+32
            for tick in limit:
                before = scene.body.global_position
                var motion := route[k] - before
                motion.y = 0.0
                if motion.length() < .10: break
                scene.body.global_rotation.y = atan2(-motion.x,-motion.z)
                scene.walk_step(1./60,Vector2(0,-1),false,true)
                var stride: float = before.distance_to(scene.body.global_position)
                steps += 1
                max_step = maxf(max_step,stride)
                if tick == limit - 1 or stride > .24:
                    fail(edge_name + " blocked or moved discontinuously at " + str(before))
                    return
        if scene.current_index != to or is_instance_valid(scene.active_passage):
            fail(edge_name + " did not arrive in the next station")
            return
        checks += 1
    print("Port Authority to 5 Av: ", checks, " transfers, ", steps, " walking steps, maximum displacement ", max_step, " m.")
    quit()

func fail(reason: String) -> void:
    printerr("FAIL ", reason)
    quit(1)
