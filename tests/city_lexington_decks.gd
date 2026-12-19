extends SceneTree
const City := preload("res://scripts/manhattan/city_scope.gd")
const UPPER := "629"
const TRANSVERSE := "R11"
const LOWER := "629-45"
const EXPRESS_RISE := 15.24
const BROADWAY_RISE := 5.7912

var checks := 0
var failures := 0
var largest_step := 0.0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func walk_to(scene: Node3D, at: Vector3, interrupted: Callable = Callable()) -> bool:
    var ticks := ceili(scene.body.global_position.distance_to(at)*22)+125
    for tick in ticks:
        var remaining: Vector3 = at-scene.body.global_position
        remaining.y = 0.0
        if interrupted.is_valid() and interrupted.call(): return true
        if remaining.length()<.10: return not interrupted.is_valid()
        scene.body.rotation.y = atan2(-remaining.x,-remaining.z)
        await physics_frame
        var before: Vector3 = scene.body.global_position
        scene.walk_step(1.0/60,Vector2(0,-1),false)
        largest_step = maxf(largest_step,scene.body.global_position.distance_to(before))
    return false

func exercise(scene: Node3D, source: int, target: int) -> void:
    scene.select_station(source)
    scene.train_draw.clear()
    await physics_frame
    var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(source,target),[])
    expect(path.size()>=4,"paid hall exists between %s and %s" % [scene.stops[source].id,scene.stops[target].id])
    if path.size()<4: return
    var portal: Node3D = scene.transfer_portals[source]
    var threshold: Vector3 = portal.trigger_point()
    var forward: Vector3 = portal.approach_direction()
    scene.body.global_position = threshold-forward*1.52+Vector3.UP*.052
    scene.body.velocity = Vector3.ZERO
    for tick in 8:
        await physics_frame
        scene.walk_step(1.0/60,Vector2.ZERO,false)
    expect(await walk_to(scene,threshold+forward*.42,
        func(): return scene.transfer_menu.visible or is_instance_valid(scene.active_passage)),
        "physical signed approach is reachable")
    if scene.transfer_menu.visible:
        var option: int = scene.transfer_targets.find(target)
        expect(option>=0,"target deck signed as paid")
        if option<0: return
        var feet: Vector3 = scene.body.global_position
        scene.transfer_menu.id_pressed.emit(option)
        scene.transfer_menu.hide()
        expect(scene.body.global_position==feet,"branch selection preserves feet")
    expect(is_instance_valid(scene.active_passage),"physical corridor opened")
    if not is_instance_valid(scene.active_passage): return
    var route: PackedVector3Array = scene.active_passage.walk_points()
    for i in range(1,route.size()):
        if not await walk_to(scene,route[i]):
            expect(false,"could not walk checkpoint %d (feet %s vs route %s)" % [i,scene.body.global_position,route[i]])
            return
        expect(true,"walk reaches checkpoint %d" % i)
    var direction := route[-1]-route[-2]
    direction.y = 0.0
    expect(await walk_to(scene,route[-1]+direction.normalized()*.58),"physical destination apron reached")
    expect(scene.current_index==target and not is_instance_valid(scene.active_passage),"arrives on other deck without teleport")

func run() -> void:
    Engine.max_fps = 0
    var network := City.assemble(City.read("res://data/manhattan_network.json"))
    var decks: Array = network.stations.filter(func(s: Dictionary):return s.complex=="613")
    expect(decks.size()==3,"separate local, express, and transverse station records")
    if decks.size()!=3:
        quit(failures)
        return
    expect(City.public_stops(network.stations).size()==496,
        "public map count unchanged; internal deck records are not extra stations")
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var upper: int = scene.by_id[UPPER]
    var subway: int = scene.by_id[TRANSVERSE]
    var lower: int = scene.by_id[LOWER]
    expect(absf(scene.placements[upper].origin.y-scene.placements[lower].origin.y-EXPRESS_RISE)<.03,
        "local–express rise agrees with ES211/212")
    expect(absf(scene.placements[upper].origin.y-scene.placements[subway].origin.y-BROADWAY_RISE)<.03,
        "Broadway–local rise agrees with ES215")
    var lines: Dictionary = {}
    for line: Dictionary in network.lines: lines[line.id] = line
    var four: Dictionary = lines["4"]
    expect(LOWER in four.path_call_ids[0] and UPPER not in four.path_call_ids[0],
        "representative express 4 uses lower deck")
    expect(UPPER in four.path_call_ids[1] and LOWER not in four.path_call_ids[1],
        "overnight local 4 uses upper deck")
    expect(LOWER in lines["5"].path_call_ids[0] and UPPER in lines["6"].path_call_ids[0],
        "5 and 6 remain on their documented decks")
    for pair: Vector2i in [Vector2i(upper,subway),Vector2i(subway,upper),Vector2i(upper,lower),Vector2i(lower,upper)]:
        await exercise(scene,pair.x,pair.y)
    expect(scene.by_id["B08"] not in scene.available_transfers(upper),
        "no paid tunnel to Lexington Av/63 St")
    expect(largest_step<.22,"max player step %.3f m" % largest_step)
    print("Lexington 59 St: %d checks, %d failed, max step %.3f m." % [checks,failures,largest_step])
    quit(failures)
