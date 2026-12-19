extends SceneTree
const City := preload("res://scripts/manhattan/city_scope.gd")
const Station := preload("res://scripts/manhattan/station_kit.gd")
const LOWER := "G06-JZ"
const UPPER := "G06"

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
    expect(path.size()>=4,"Sutphin has an in-world corridor")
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
    expect(await travel(scene,at+outward*.36,func(): return is_instance_valid(scene.active_passage)),
        "walk directly starts the dedicated escalator")
    expect(not scene.transfer_menu.visible,"single paid staircase requires no selection menu")
    expect(is_instance_valid(scene.active_passage),"paid escalator is instantiated in the city")
    if not is_instance_valid(scene.active_passage): return
    expect(scene.active_passage.get_meta("level_variant","")=="archer_flight","uses the modeled E–J/Z flight")
    expect(absf(absf(path[0].y-path[-1].y)-City.SUTPHIN_RISE)<.03,
        "public footings have the official ES436/437 separation")
    var horizontal := Vector2(path[0].x-path[-1].x,path[0].z-path[-1].z).length()
    expect(horizontal<30.0,"short, direct concourse in the shaft, not an outside tunnel")
    var waypoints: PackedVector3Array = scene.active_passage.walk_points()
    for k in range(1,waypoints.size()):
        if not await travel(scene,waypoints[k]):
            expect(false,"capsule walks Sutphin corridor waypoint %d" % k)
            return
        expect(true,"capsule walks Sutphin corridor waypoint %d" % k)
    var last_leg := waypoints[-1]-waypoints[-2]
    last_leg.y = 0.0
    expect(await travel(scene,waypoints[-1]+last_leg.normalized()*.58),"walk crosses destination seam")
    expect(scene.current_index==to and not is_instance_valid(scene.active_passage),"walk reaches other deck without teleport")

func exercise_mezzanine(scene: Node3D, upper: int) -> void:
    scene.select_station(upper)
    var model: Node3D = scene.station_nodes[upper]
    var floor_y := Station.PLATFORM_Y
    var upper_z := Station.ARCHER_EXIT_Z+Station.ARCHER_EXIT_HALF
    var lower_z := upper_z+Station.ARCHER_EXIT_RUN
    var before := model.to_global(Vector3(0,floor_y,lower_z+.60))
    var top := model.to_global(Vector3(0,floor_y+Station.ARCHER_MEZZANINE_RISE,upper_z-.30))
    var corner := model.to_global(Vector3(0,floor_y+Station.ARCHER_MEZZANINE_RISE,Station.ARCHER_EXIT_Z))
    var entry := model.to_global(Station.archer_street_landing()-Vector3.RIGHT*.70)
    for frame in 7:
        await physics_frame
        scene.walk_step(1.0/60,Vector2.ZERO,false)
    expect(await travel(scene,before),"settles at the actual platform foot of the exit stairs")
    expect(await travel(scene,top),"walk up the physical mezzanine ramp")
    expect(absf(scene.body.global_position.y-top.y)<.13,"walk rises by the ES434/435 height")
    expect(await travel(scene,corner) and await travel(scene,entry),"mezzanine floor continues to street-link mouth")
    expect(await travel(scene,corner) and await travel(scene,top) and await travel(scene,before),
        "walk back down from mezzanine to E platform")
    expect(absf(scene.body.global_position.y-before.y)<.13,"same platform foot after descent")

func run() -> void:
    Engine.max_fps = 0
    var network := City.assemble(City.read("res://data/manhattan_network.json"))
    var matches: Array[Dictionary] = []
    matches.assign(network.stations.filter(func(s: Dictionary):return s.complex=="279"))
    expect(matches.size()==2,"modeled separate E and J/Z decks inside one MTA complex")
    if matches.size()!=2:
        quit(failures)
        return
    var public_stops := City.public_stops(network.stations)
    var public_count: int = public_stops.filter(func(s: Dictionary):return s.complex=="279").size()
    expect(public_count==1 and public_stops.size()==496,"public map stays one Sutphin station marker")
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var upper: int = scene.by_id[UPPER]
    var lower: int = scene.by_id[LOWER]
    expect(scene.stops[upper].routes==["E"],"upper platform signed E only")
    expect(scene.stops[lower].routes==["J","Z"],"lower platform signed J/Z only")
    var gap: float = scene.placements[upper].origin.y-scene.placements[lower].origin.y
    expect(absf(gap-City.SUTPHIN_RISE)<.03,"lower deck physically below E, modeled gap %.2fm" % gap)
    var upper_arrivals: Array = scene.traffic.next_arrivals(UPPER,60)
    var lower_arrivals: Array = scene.traffic.next_arrivals(LOWER,60)
    expect(not upper_arrivals.is_empty() and upper_arrivals.all(func(row: Dictionary): return row.route=="E"),
        "upper schedule has only E")
    expect(not lower_arrivals.is_empty() and lower_arrivals.all(func(row: Dictionary): return row.route in ["J","Z"]),
        "lower schedule has only J/Z")
    await exercise(scene,upper,lower)
    await exercise(scene,lower,upper)
    await exercise_mezzanine(scene,upper)
    expect(longest_step<.22,"maximum player step %.3f m" % longest_step)
    print("Sutphin paid decks: %d checks, %d failed, max step %.3f m." % [checks,failures,longest_step])
    quit(failures)
