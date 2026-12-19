extends SceneTree

var checks := 0
var failures := 0
var max_step := 0.0


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if condition: return
    failures += 1
    print("FAIL ",label)


func travel(scene: Node3D, at: Vector3, finish: Callable = Callable()) -> bool:
    var ticks := ceili(scene.body.global_position.distance_to(at)*22.0)+85
    for tick in ticks:
        var remaining: Vector3 = at-scene.body.global_position
        remaining.y = 0.0
        if finish.is_valid() and finish.call(): return true
        if remaining.length()<.10: return not finish.is_valid()
        scene.body.global_rotation.y = atan2(-remaining.x,-remaining.z)
        await physics_frame
        var before: Vector3 = scene.body.global_position
        scene.walk_step(1.0/60,Vector2(0,-1),false)
        max_step = maxf(max_step,before.distance_to(scene.body.global_position))
    print("Blocked at ",scene.body.global_position," targeting ",at)
    for i in scene.body.get_slide_collision_count():
        var hit: KinematicCollision3D = scene.body.get_slide_collision(i)
        print("  hit ",hit.get_collider()," shape ",hit.get_collider_shape_index()," normal ",hit.get_normal())
    return false


func exercise(scene: Node3D, from: int, to: int) -> void:
    scene.select_station(from)
    scene.train_draw.clear()
    var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(from,to),[])
    expect(path.size()>=4,"paid hall exists in station coordinates")
    if path.size()<4: return
    var reversed: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(to,from),[]).duplicate()
    reversed.reverse()
    expect(reversed==path,"reverse transfer shares the same hall")
    var upper: Node3D = scene.station_nodes[scene.by_id["A32"]]
    var lower: Node3D = scene.station_nodes[scene.by_id["D20"]]
    var separation := upper.global_position.y-lower.global_position.y
    expect(absf(separation-7.417)<.012,"platform separation matches public escalator asset rise")
    for foot in path:
        expect(foot.y > lower.global_position.y+4.0 and foot.y < upper.global_position.y-2.75,"hall stays between rail levels")
    var station: Node3D = scene.station_nodes[from]
    expect(station.has_method("west_fourth_walk_points"),"platform access leads physically to the mezzanine")
    if not station.has_method("west_fourth_walk_points"): return
    var points: PackedVector3Array = station.west_fourth_walk_points(1)
    var portal: Node3D = scene.transfer_portals[from]
    var at: Vector3 = portal.trigger_point()
    var direction: Vector3 = portal.approach_direction()
    expect(points.size()>=4 and points[-1].distance_to(station.to_local(path[0]))<.02,"station entrance matches exact corridor endpoint")
    if points.is_empty(): return
    scene.body.global_position = station.to_global(points[0])+Vector3.UP*.036
    scene.body.velocity = Vector3.ZERO
    for frame in 7:
        await physics_frame
        scene.walk_step(1.0/60,Vector2.ZERO,false)
    for i in range(1,points.size()):
        var target := station.to_global(points[i])
        if not await travel(scene,target):
            expect(false,"walk from platform to paid mouth waypoint %d" % i)
            return
        expect(absf(scene.body.global_position.y-target.y)<.22,"platform approach follows its floor waypoint %d" % i)
    expect(await travel(scene,at+direction*.38,func(): return is_instance_valid(scene.active_passage)),
        "walk into signed transfer without a menu or interaction key")
    if not is_instance_valid(scene.active_passage): return
    expect(scene.active_passage.get_meta("level_variant","")=="west_fourth_mezzanine","evidence-backed mezzanine path selected")
    expect(not String(scene.active_passage.get_meta("level_source","")).is_empty(),"public source retained")
    var route: PackedVector3Array = scene.active_passage.walk_points()
    for i in range(1,route.size()):
        if not await travel(scene,route[i]):
            expect(false,"walk through paid hall to waypoint %d" % i)
            return
        expect(absf(scene.body.global_position.y-route[i].y)<.19,"paid hall floor waypoint %d" % i)
    var depart := route[-1]-route[-2]
    depart.y = 0.0
    expect(await travel(scene,route[-1]+depart.normalized()*.58),"walk out of corridor")
    expect(scene.current_index==to and not is_instance_valid(scene.active_passage),"destination platform streamed without teleport")
    station = scene.station_nodes[to]
    points = station.west_fourth_walk_points(-1)
    points.reverse()
    for i in range(1,points.size()):
        var target := station.to_global(points[i])
        if not await travel(scene,target):
            expect(false,"walk from mezzanine to opposite deck exit %d" % i)
            return
        expect(absf(scene.body.global_position.y-target.y)<.22,"destination approach follows floor waypoint %d" % i)


func run() -> void:
    Engine.max_fps = 0
    var scene := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var upper: int = scene.by_id["A32"]
    var lower: int = scene.by_id["D20"]
    await exercise(scene,upper,lower)
    await exercise(scene,lower,upper)
    expect(max_step<.18,"largest physical tick %.3f m" % max_step)
    print("West 4 St paid mezzanine: %d checks, %d failures, max step %.3f m." % [checks,failures,max_step])
    quit(failures)
