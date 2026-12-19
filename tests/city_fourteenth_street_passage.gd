extends SceneTree

var checks := 0
var failures := 0
var longest_step := 0.0

func _initialize() -> void: run.call_deferred()

func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ",label)

func travel(scene: Node3D, waypoint: Vector3, stop_when: Callable = Callable()) -> bool:
    var limit := ceili(scene.body.global_position.distance_to(waypoint)*22.0)+120
    for tick in limit:
        var remaining: Vector3 = waypoint-scene.body.global_position
        remaining.y = 0.0
        if stop_when.is_valid() and stop_when.call(): return true
        if remaining.length()<.115: return not stop_when.is_valid()
        scene.body.global_rotation.y = atan2(-remaining.x,-remaining.z)
        await physics_frame
        var position: Vector3 = scene.body.global_position
        scene.walk_step(1.0/60,Vector2(0,-1),false)
        longest_step = maxf(longest_step,scene.body.global_position.distance_to(position))
    return false

func exercise(scene: Node3D, from: int, to: int) -> void:
    scene.select_station(from)
    scene.train_draw.clear()
    await physics_frame
    var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(from,to),[])
    expect(path.size()>=4,"14 St walk has an in-world corridor")
    if path.size()<4: return
    var opposite: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(to,from),[]).duplicate()
    opposite.reverse()
    expect(opposite==path,"opposite walk uses the same corridor")
    var portal: Node3D = scene.transfer_portals[from]
    var at: Vector3 = portal.trigger_point()
    var outward: Vector3 = portal.approach_direction()
    scene.body.global_position = at-outward*1.35+Vector3.UP*.034
    scene.body.velocity = Vector3.ZERO
    for frame in 7:
        await physics_frame
        scene.walk_step(1.0/60,Vector2.ZERO,false)
    expect(await travel(scene,at+outward*.36,func(): return scene.transfer_menu.visible),
        "walk approaches signed station mouth")
    expect(scene.transfer_menu.visible,"transfer is offered by the physical mouth")
    if not scene.transfer_menu.visible: return
    var option: int = scene.transfer_targets.find(to)
    expect(option>=0,"other avenue appears in paid menu for this mouth")
    if option<0: return
    var before: Vector3 = scene.body.global_position
    scene.transfer_menu.id_pressed.emit(option)
    scene.transfer_menu.hide()
    expect(scene.body.global_position==before,"opening the corridor never moves the player")
    expect(is_instance_valid(scene.active_passage),"paid passage is instantiated in the city")
    if not is_instance_valid(scene.active_passage): return
    expect(scene.active_passage.get_meta("level_variant","")=="cross_town",
        "14 St keeps the documented cross-town concourse")
    var waypoints: PackedVector3Array = scene.active_passage.walk_points()
    var upper_y := maxf(path[0].y,path[-1].y)
    var lower_y := minf(path[0].y,path[-1].y)
    var upper_hall := 0.0
    var lowest := INF
    for k in waypoints.size():
        lowest = minf(lowest,waypoints[k].y)
        if k==0 or absf(waypoints[k].y-upper_y)>.05 or absf(waypoints[k-1].y-upper_y)>.05: continue
        upper_hall += waypoints[k].distance_to(waypoints[k-1])
    expect(upper_hall>150.0,"long level walking section before the change of level")
    expect(lowest>=lower_y-.02,"connection does not dive under both station halls")
    for k in range(1,waypoints.size()):
        if not await travel(scene,waypoints[k]):
            expect(false,"capsule walks 14 St corridor waypoint %d" % k)
            return
        expect(true,"capsule walks 14 St corridor waypoint %d" % k)
    var last_leg := waypoints[-1]-waypoints[-2]
    last_leg.y = 0.0
    expect(await travel(scene,waypoints[-1]+last_leg.normalized()*.58),"walk crosses destination seam")
    expect(scene.current_index==to and not is_instance_valid(scene.active_passage),
        "walk reaches other platforms, no teleport")

func run() -> void:
    Engine.max_fps = 0
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var seventh: int = scene.by_id["132"]
    var sixth: int = scene.by_id["D19"]
    await exercise(scene,seventh,sixth)
    await exercise(scene,sixth,seventh)
    expect(longest_step<.22,"maximum player step %.3f m" % longest_step)
    print("14 St paid passage: %d checks, %d failed, max step %.3f m." % [checks,failures,longest_step])
    quit(failures)
