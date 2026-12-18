extends SceneTree
const City := preload("res://scripts/manhattan/city_scope.gd")
const Station := preload("res://scripts/manhattan/station_kit.gd")
const Rider := preload("res://scripts/manhattan/passenger_ride.gd")
const UPPER := "G05"
const LOWER := "G05-JZ"
const UPPER_RISE := 3.3528
const LOWER_RISE := 8.5344
const STEP := 1.0/60.0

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
        scene.walk_step(STEP,Vector2(0,-1),false)
        largest_step = maxf(largest_step,scene.body.global_position.distance_to(before))
    return false

func exercise(scene: Node3D, source: int, target: int) -> void:
    scene.select_station(source)
    scene.train_draw.clear()
    await physics_frame
    var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(source,target),[])
    expect(path.size()>=4,"Jamaica Center has an in-world paid link")
    if path.size()<4: return
    var portal: Node3D = scene.transfer_portals[source]
    var threshold: Vector3 = portal.trigger_point()
    var forward: Vector3 = portal.approach_direction()
    scene.body.global_position = threshold-forward*1.52+Vector3.UP*.052
    scene.body.velocity = Vector3.ZERO
    for tick in 8:
        await physics_frame
        scene.walk_step(STEP,Vector2.ZERO,false)
    expect(await walk_to(scene,threshold+forward*.42,
        func(): return is_instance_valid(scene.active_passage)),
        "walk directly reaches the paid mezzanine branch")
    expect(not scene.transfer_menu.visible,"single paid branch does not ask for a map jump")
    expect(is_instance_valid(scene.active_passage),"physical corridor opened")
    if not is_instance_valid(scene.active_passage): return
    expect(scene.active_passage.get_meta("level_variant","")=="jamaica_mezzanine",
        "shared west mezzanine retained in geometry")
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

func _line_height(points: PackedVector3Array, point: Vector3) -> float:
    var closest := INF
    var y := NAN
    var plane := Vector2(point.x,point.z)
    for i in range(1,points.size()):
        var a := Vector2(points[i-1].x,points[i-1].z)
        var span := Vector2(points[i].x,points[i].z)-a
        var distance := span.length_squared()
        if distance<.00001: continue
        var t := clampf((plane-a).dot(span)/distance,0.0,1.0)
        var gap := plane.distance_squared_to(a+span*t)
        if gap>=closest: continue
        closest = gap
        y = lerpf(points[i-1].y,points[i].y,t)
    return y


func _check_rail(scene: Node3D, upper: int, lower: int) -> void:
    var sutphin: Dictionary = scene.stops[scene.by_id[City.SUTPHIN_UPPER]]
    var jamaica: Dictionary = scene.stops[upper]
    var trunk := {}
    for run in scene.traffic._runs:
        var route: String = run.corridor.route
        if route not in ["E","J","Z"] or trunk.has(route): continue
        if run.legs.any(func(leg: Dictionary): return leg.station_id in [UPPER,LOWER]):
            trunk[route] = run.corridor.points
    expect(trunk.size()==3,"all three terminal services have physical Archer corridors")
    if trunk.size()!=3: return
    var previous := Vector3.ZERO
    var previous_lower := Vector3.ZERO
    var min_gap := INF
    var max_gap := 0.0
    var steepest := 0.0
    var actual_min := INF
    var actual_max := 0.0
    for k in range(51):
        var t := float(k)/50.0
        var lat := lerpf(sutphin.lat,jamaica.lat,t)
        var lon := lerpf(sutphin.lon,jamaica.lon,t)
        var ground: Vector3 = scene.project(lat,lon)
        var top: float = scene._rail_level(lat,lon,"E","representative_weekday")
        var bottom: float = scene._rail_level(lat,lon,"J","representative_weekday")
        expect(is_equal_approx(bottom,scene._rail_level(lat,lon,"Z","representative_weekday")),
            "J and Z have the same Archer rail profile")
        var gap := top-bottom
        var actual_gap := _line_height(trunk["E"],ground)-_line_height(trunk["J"],ground)
        actual_min = minf(actual_min,actual_gap)
        actual_max = maxf(actual_max,actual_gap)
        min_gap = minf(min_gap,gap)
        max_gap = maxf(max_gap,gap)
        if k>0:
            var delta := ground.distance_to(previous)
            steepest = maxf(steepest,maxf(absf(top-previous_lower.x),absf(bottom-previous_lower.y))/delta)
        previous = ground
        previous_lower = Vector3(top,bottom,0)
    expect(min_gap>=5.16 and max_gap<=5.30,"rail separation retained over full Archer trunk: %.3f through %.3f m" % [min_gap,max_gap])
    expect(steepest<.05,"grade bounded below 5%% on both Archer levels (worst %.3f)" % steepest)
    expect(actual_min>=5.12 and actual_max<=5.34,
        "aligned train guideways remain separate on the whole corridor: %.3f through %.3f m" % [actual_min,actual_max])
    for endpoint: int in [upper,lower]:
        var station_id: String = scene.stops[endpoint].id
        var found: Dictionary = {}
        var tram = scene.traffic
        for run in tram._runs:
            if run.corridor.route not in scene.stops[endpoint].routes: continue
            for leg in run.legs:
                if leg.station_id!=station_id: continue
                if leg.kind==tram.Leg.TURNBACK: found[run.corridor.route+"_turns"] = true
                if leg.get("call_kind","")=="terminal_departure": found[run.corridor.route+"_boards"] = true
                if leg.get("call_kind","")=="terminal_arrival": found[run.corridor.route+"_arrives"] = true
        for route: String in scene.stops[endpoint].routes:
            expect(found.get(route+"_turns",false) and found.get(route+"_boards",false) and found.get(route+"_arrives",false),
                route+" terminal arrival, turnback and boarding are on its physical deck")

func _seek(tram: RefCounted, run: RefCounted, leg: int, elapsed: float) -> void:
    tram._clock = fposmod(run.start_times[leg]+elapsed-run.shift+run.delay,run.cycle)
    tram._stale = true


func exercise_boarding(scene: Node3D, index: int, route: String) -> void:
    scene.select_station(index)
    scene.train_draw.clear()
    await physics_frame
    var tram = scene.traffic
    var station_id: String = scene.stops[index].id
    var platform: Dictionary = scene._boarding_platform()
    for run in tram._runs:
        if run.corridor.route!=route: continue
        var departure := -1
        var turn := -1
        for i in run.legs.size():
            var leg: Dictionary = run.legs[i]
            if leg.station_id!=station_id: continue
            if leg.kind==tram.Leg.TURNBACK: turn = i
            if leg.get("call_kind","")=="terminal_departure": departure = i
        if departure<0 or turn<0: continue
        _seek(tram,run,turn,.7)
        var waiting: Dictionary = tram.ride_state(run.id,4)
        expect(waiting.get("phase","")=="turnback" and not waiting.get("boards",true),
            route+" terminal turnback keeps doors closed")
        _seek(tram,run,departure,1.3)
        var car: Dictionary = {}
        var feet := Vector3.INF
        var forward := Vector3.ZERO
        for car_index: int in [5,4,6,3,7,2,8,1,9,0]:
            var standing: Dictionary = tram.ride_state(run.id,car_index)
            if not standing.get("physical",false) or not standing.get("boards",false): continue
            var pose: Transform3D = standing.pose
            var side := Rider.platform_side(pose,platform)
            if side==0: continue
            var slots := Rider.platform_door_slots(pose,side,platform)
            if slots.is_empty(): continue
            feet = Rider.doorway_landing(pose,side,slots[0],platform)
            if not feet.is_finite(): continue
            forward = -pose.basis.x*side
            car = standing
            break
        expect(not car.is_empty(),route+" terminal departure exposes a real usable doorway")
        if car.is_empty(): return
        scene.body.global_position = feet - forward*.12 + Vector3.UP*.026
        scene.body.rotation.y = atan2(-forward.x,-forward.z)
        scene.body.velocity = Vector3.ZERO
        for frame in 7:
            await physics_frame
            scene.walk_step(STEP,Vector2.ZERO,false)
        for frame in 20:
            scene._render_station_trains(.065)
        var rendered: Array = scene.train_draw.boardable_cars()
        expect(rendered.any(func(row: Dictionary):return row.id==run.id),
            route+" ready train is actually visible with animated open doors")
        for frame in 85:
            await physics_frame
            scene.walk_step(STEP,Vector2(0,-1),false)
            if scene.passenger.is_aboard() and not scene.passenger.transitioning(): break
        expect(scene.passenger.is_aboard() and scene.passenger.train_id==run.id,
            route+" terminal passenger boards by walking without a button")
        return
    expect(false,route+" terminal boarding fixture is available")

func exercise_upper_hall(scene: Node3D, upper: int) -> void:
    scene.select_station(upper)
    var model: Node3D = scene.station_nodes[upper]
    var facing: float = model.archer_z_sign()
    var local_top := (Station.ARCHER_EXIT_Z+Station.ARCHER_EXIT_HALF)*facing
    var local_foot := local_top+Station.ARCHER_EXIT_RUN*facing
    var approach := model.to_global(Vector3(0,Station.PLATFORM_Y,local_foot+.60*facing))
    var top := model.to_global(Vector3(0,Station.PLATFORM_Y+UPPER_RISE,local_top-.30*facing))
    var bend := model.to_global(Vector3(0,Station.PLATFORM_Y+UPPER_RISE,Station.ARCHER_EXIT_Z*facing))
    var exit := model.to_global(model.transfer_landing()-Vector3.RIGHT*.70)
    for frame in 7:
        await physics_frame
        scene.walk_step(STEP,Vector2.ZERO,false)
    expect(await walk_to(scene,approach),"walk on E platform to the public mezzanine stairs")
    expect(await walk_to(scene,top) and absf(scene.body.global_position.y-top.y)<.13,"walk up the ES443/444 rise")
    expect(await walk_to(scene,bend) and await walk_to(scene,exit),"same public hall reaches the exit fork")
    expect(await walk_to(scene,bend) and await walk_to(scene,top) and await walk_to(scene,approach),
        "walk back from the common mezzanine to E platform")
    expect(absf(scene.body.global_position.y-approach.y)<.13,"descent reaches original E floor")


func check_identity_signs(scene: Node3D, upper: int, lower: int) -> void:
    for index in [upper,lower]:
        scene.select_station(index)
        var model: Node3D = scene.station_nodes[index]
        var name: String = scene.stops[index].name
        var overhead := 0
        var wall_plates := 0
        var aisle_plates := 0
        for sign: Label3D in model.find_children("*","Label3D",true,false):
            if sign.get_meta("station_text","") != name: continue
            var at := model.to_local(sign.global_position)
            if String(sign.name).begins_with("PlatformMarker"):
                if at.y-Station.PLATFORM_Y>=2.4: overhead += 1
            elif absf(at.x)>Station.WALL_X-.32 and at.y-Station.PLATFORM_Y>=2.35:
                wall_plates += 1
            else:
                aisle_plates += 1
        expect(aisle_plates==0,name+" identity plates do not float at eye height in walking space")
        expect(overhead>=4,name+" keeps suspended station and route boards for both track sides")
        expect(wall_plates==(2 if index==lower else 0),name+" uses the documented lower track-wall mounting")


func run() -> void:
    Engine.max_fps = 0
    var network := City.assemble(City.read("res://data/manhattan_network.json"))
    var decks: Array = network.stations.filter(func(s: Dictionary):return s.complex=="278")
    expect(decks.size()==2,"Jamaica Center models separate E and J/Z terminal platforms")
    if decks.size()!=2:
        quit(failures)
        return
    expect(City.public_stops(network.stations).size()==496,"public atlas still counts 496 stations")
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var upper: int = scene.by_id[UPPER]
    var lower: int = scene.by_id[LOWER]
    expect(scene.stops[upper].routes==["E"],"upper terminal is E only")
    expect(scene.stops[lower].routes==["J","Z"],"lower terminal is J/Z only")
    var gap: float = scene.placements[upper].origin.y-scene.placements[lower].origin.y
    expect(absf(gap-(LOWER_RISE-UPPER_RISE))<.03,"153rd St escalator inventory determines the deck spacing")
    _check_rail(scene,upper,lower)
    check_identity_signs(scene,upper,lower)
    await exercise(scene,upper,lower)
    await exercise(scene,lower,upper)
    await exercise_upper_hall(scene,upper)
    await exercise_boarding(scene,upper,"E")
    await exercise_boarding(scene,lower,"J")
    await exercise_boarding(scene,lower,"Z")
    expect(largest_step<.22,"max player step %.3f m" % largest_step)
    print("Jamaica Center: %d checks, %d failed, max step %.3f m." % [checks,failures,largest_step])
    quit(failures)
