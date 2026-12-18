extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func walk_to(scene: Node3D, at: Vector3, tolerance: float = .09) -> void:
    var ticks := ceili(scene.body.global_position.distance_to(at)*22.0)+75
    for tick in ticks:
        var motion: Vector3 = at-scene.body.global_position
        motion.y = 0.0
        if motion.length() < tolerance: break
        scene.body.rotation.y = atan2(-motion.x,-motion.z)
        await physics_frame
        scene.walk_step(1.0/60.0,Vector2(0,-1),false)

func run() -> void:
    Engine.max_fps = 0
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    if not scene.has_method("_walk_station_portal"):
        expect(false,"the playable platform connects to a walk-through public portal")
        quit(failures)
        return
    scene.set_process(false)
    scene.set_physics_process(false)
    var source: int = scene.by_id["235"]
    var target: int = scene.by_id["R31"]
    scene.select_station(source)
    var mouth: Node3D = scene.transfer_portals.get(source)
    expect(is_instance_valid(mouth),"Atlantic Av–Barclays transfer has a visible mouth")
    if not is_instance_valid(mouth):
        quit(failures)
        return
    var through: Vector3 = mouth.approach_direction()
    var threshold: Vector3 = mouth.trigger_point()
    scene.body.global_position = threshold-through*1.72+Vector3.UP*.075
    scene.body.velocity = Vector3.ZERO
    for frame in 9:
        await physics_frame
        scene.walk_step(1.0/60,Vector2.ZERO,false)
    expect(scene.body.is_on_floor(),"station approach starts on a physical platform or landing")
    await walk_to(scene,threshold+through*.20)
    expect(scene.transfer_menu.visible,"walking through the mouth at this multi-route complex opens destination choice")
    expect(target in scene.transfer_targets and scene.active_passage == null,"the D/N/R branch is listed, not selected arbitrarily")
    var option: int = scene.transfer_targets.find(target)
    if option < 0:
        quit(failures)
        return
    scene.transfer_menu.id_pressed.emit(option)
    scene.transfer_menu.hide()
    expect(is_instance_valid(scene.active_passage),"selected branch opens actual corridor")
    if not is_instance_valid(scene.active_passage):
        quit(failures)
        return
    var points: PackedVector3Array = scene.active_passage.walk_points()
    for i in range(1,points.size()):
        await walk_to(scene,points[i])
        expect(scene.body.is_on_floor() and scene.body.global_position.distance_to(points[i]) < .4,
            "walked corridor waypoint %d with collision: at %s, expected %s, floor %s" % [i,scene.body.global_position,points[i],scene.body.is_on_floor()])
    var last: Vector3 = points[-1]-points[-2]
    last.y = 0.0
    var finish_at: Vector3 = points[-1]+last.normalized()*.50
    for tick in 17:
        if not is_instance_valid(scene.active_passage): break
        var motion: Vector3 = finish_at-scene.body.global_position
        scene.body.rotation.y = atan2(-motion.x,-motion.z)
        await physics_frame
        scene.walk_step(1.0/60.0,Vector2(0,-1),false)
    expect(scene.current_index == target and scene.active_passage == null,"walking past threshold enters D/N/R platform without E")
    for frame in 8:
        await physics_frame
        scene.walk_step(1.0/60,Vector2.ZERO,false)
    expect(scene.body.is_on_floor(),"the opposite portal deposits the player on physical floor")
    print("Atlantic Av walk-through transfer: %d checks, %d failures." % [checks,failures])
    scene.queue_free()
    await process_frame
    await process_frame
    quit(failures)
