extends SceneTree

var checks := 0
var failures := 0
var largest_step := 0.0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func walk_to(scene: Node3D, at: Vector3, tolerance: float = .10) -> bool:
    var ticks := ceili(scene.body.global_position.distance_to(at)*23)+165
    for tick in ticks:
        var motion: Vector3 = at-scene.body.global_position
        motion.y = 0.0
        if motion.length() < tolerance: return true
        scene.body.rotation.y = atan2(-motion.x,-motion.z)
        await physics_frame
        var before: Vector3 = scene.body.global_position
        scene.walk_step(1.0/60,Vector2(0,-1),false)
        largest_step = maxf(largest_step,scene.body.global_position.distance_to(before))
    return false

func run() -> void:
    Engine.max_fps = 30
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene._spawn_on_city_street()
    scene.set_process(false)
    scene.set_physics_process(false)
    expect(scene.street_active and scene.stops[scene.current_index].id=="R26","Rector street fixture is ready")
    if is_instance_valid(scene.street_entrance):
        var stair: Node3D = scene.street_entrance
        print("Screened linked street entries: ",scene._street_links.values().map(func(e): return e.get_meta("official_id")))
        var path: PackedVector3Array = stair.walk_points()
        expect(stair.get_meta("official_id","") == "row-g37w-4fb8~bifh","screened public pin is the exact MTA record")
        for i in range(path.size()-1,-1,-1):
            expect(await walk_to(scene,path[i]),"street→Rector reachable waypoint %d" % i)
        var into_platform: Vector3 = stair.station_position()-stair.station_out()*.62
        expect(await walk_to(scene,into_platform) and not scene.street_active and not scene._inside_street_entrance,
            "street walk hands off on the platform without moving the observer")
        for i in range(path.size()):
            expect(await walk_to(scene,path[i]),"Rector→street reachable waypoint %d" % i)
        var above: Vector3 = stair.street_position()+stair.street_out()*.62
        expect(await walk_to(scene,above) and scene.street_active,"can exit to the same physical sidewalk")
    var source: int = scene.by_id["235"]
    var target: int = scene.by_id["R31"]
    scene.select_station(source)
    var portal: Node3D = scene.transfer_portals.get(source)
    expect(portal != null and target in scene._walkable_transfer_targets(source),"Atlantic D/N/R world passage fits")
    if portal != null:
        var forward: Vector3 = portal.approach_direction()
        var threshold: Vector3 = portal.trigger_point()
        scene.body.global_position = threshold-forward*1.72+Vector3.UP*.075
        scene.body.velocity = Vector3.ZERO
        for frame in 7:
            await physics_frame
            scene.walk_step(1.0/60,Vector2.ZERO,false)
        expect(await walk_to(scene,threshold+forward*.20),"walking reaches Atlantic transfer chooser")
        var option: int = scene.transfer_targets.find(target)
        expect(option >= 0 and scene.transfer_menu.visible,"only accepted Atlantic branches shown")
        if option >= 0:
            var position: Vector3 = scene.body.global_position
            scene.transfer_menu.id_pressed.emit(option)
            scene.transfer_menu.hide()
            expect(scene.body.global_position == position and scene.transfer_offset == Vector3.ZERO,
                "selecting world branch never moves the observer")
        if is_instance_valid(scene.active_passage):
            var path: PackedVector3Array = scene.active_passage.walk_points()
            for i in range(1,path.size()):
                expect(await walk_to(scene,path[i]),"Atlantic path waypoint %d is continuous" % i)
            var into: Vector3 = path[-1]-path[-2]
            into.y = 0.0
            expect(await walk_to(scene,path[-1]+into.normalized()*.58,.10)
                and scene.current_index == target and scene.active_passage == null,"walks into Atlantic destination platform in place")
        else:
            expect(false,"Atlantic live corridor instantiated")
    expect(largest_step < .24,"maximum step <0.24m, got %.3fm" % largest_step)
    print("Physical city continuity: %d checks, %d failures; max step %.3f m." % [checks,failures,largest_step])
    quit(failures)
