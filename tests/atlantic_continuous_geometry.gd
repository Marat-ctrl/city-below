extends SceneTree

const Transfer := preload("res://scripts/manhattan/transfer_kit.gd")
const PUBLIC := "https://esd.ny.gov/sites/default/files/media/document/2014-AY-4D-Operational-Transportation.pdf#page=82"
var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",label)


func walk_to(scene: Node3D, at: Vector3) -> bool:
    var outset: Vector3 = scene.body.global_position
    var ticks := ceili(Vector2(outset.x-at.x,outset.z-at.z).length()*16.0)+60
    for tick in ticks:
        var movement: Vector3 = at-scene.body.global_position
        movement.y = 0.0
        if movement.length() < .087: return true
        await physics_frame
        var velocity: Vector3 = scene.body.velocity
        velocity.y = -.21 if scene.body.is_on_floor() else velocity.y-.26
        velocity.x = movement.normalized().x*4.25
        velocity.z = movement.normalized().z*4.25
        scene.body.velocity = velocity
        scene.body.move_and_slide()
        if scene.body.global_position.y < -34:
            break
    return false


func run() -> void:
    Engine.max_fps = 0
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var first: int = scene.by_id["235"]
    var last: int = scene.by_id["R31"]
    scene.select_station(first)
    var a_model: Node3D = scene.station_nodes[first]
    var b_model: Node3D = scene.station_nodes[last]
    b_model.process_mode = Node.PROCESS_MODE_INHERIT
    b_model.visible = true
    for index in [first,last]:
        var old: Node3D = scene.transfer_portals.get(index)
        if is_instance_valid(old):
            old.get_parent().remove_child(old)
            old.queue_free()
    var passage := Transfer.new()
    scene.add_child(passage)
    var a: Vector3 = scene._landing(a_model)
    var b: Vector3 = scene._landing(b_model)
    var ao: Vector3 = a_model.global_basis.x
    var bo: Vector3 = b_model.global_basis.x
    var recipe: Dictionary = scene.evidence.pair("235","R31").duplicate()
    recipe.merge({"source":PUBLIC,"underpass_depth":7.0,"underpass_flight_end":.29},true)
    var boxes: Array = []
    for i in scene.stops.size():
        var station: Dictionary = scene.stops[i]
        var finish: Dictionary = scene._finish(station)
        boxes.append({"frame":scene.placements[i],
            "half_length":.5*clampf(float(finish.get("platform_m",166 if String(station.preview_route).is_valid_int() else 182)),145.0,187.0)})
    var rail_blocked := func(point:Vector3) -> bool: return Transfer.blocked_by_rails(point,scene.track_mesh)
    var route := passage.plan_continuous(a,b,ao,bo,boxes,recipe,"235","R31",rail_blocked)
    expect(not route.is_empty(),"whole Atlantic underpass fits against modeled rail and station volumes")
    if route.is_empty():
        quit(failures)
        return
    recipe["continuous_route"] = route
    passage.build(a,b,"Atlantic Av–Barclays","schematic",ao,bo,recipe,"235","R31")
    expect(passage.get_meta("level_variant") == "public distribution underpass","ESD concept uses lower game concourse")
    var points := passage.walk_points()
    expect(points[0].is_equal_approx(a) and points[-1].is_equal_approx(b),"source and target seam endpoints")
    scene.body.collision_mask = 1
    scene.body.global_position = a-ao*.58+Vector3.UP*.055
    scene.body.velocity = Vector3.ZERO
    await physics_frame
    await physics_frame
    for sign: int in [1,-1]:
        var aimed := points.duplicate()
        if sign < 0: aimed.reverse()
        for i in range(aimed.size()):
            var ok := await walk_to(scene,aimed[i])
            expect(ok and scene.body.global_position.distance_to(aimed[i])<.43,
                "walk sample %d direction %+d at %s expected %s" % [i,sign,scene.body.global_position,aimed[i]])
            if not ok: break
        if failures > 0: break
        var final := b-bo*.55 if sign>0 else a-ao*.55
        expect(await walk_to(scene,final) and scene.body.is_on_floor(),"walk enters live station floor without position reset")
    print("Atlantic in-place two-way passenger walk: %d checks, %d failures." % [checks,failures])
    scene.queue_free()
    await process_frame
    await process_frame
    quit(failures)
