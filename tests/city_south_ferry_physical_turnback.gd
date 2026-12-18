extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func sample(service: RefCounted, run_id: String, station: Vector3, phase: float) -> Dictionary:
    var run = service._runs_by_id[run_id]
    service._clock = phase-run.shift+run.delay+2.0*run.cycle
    service._stale = true
    for row in service.sample_near(station,185.0,4.8,["1"],[run_id]):
        if row.id==run_id: return row
    return {}

func point_index(corridor: RefCounted, guide: Vector3) -> int:
    for i in corridor.points.size():
        if corridor.points[i].distance_squared_to(guide)<.000030: return i
    return -1

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id["142"])
    var service = city.traffic
    var link: Node3D = city._authored_link
    expect(is_instance_valid(link),"South Ferry scissors are present as authored game rails")
    if not is_instance_valid(link):
        quit(failures)
        return
    var chosen: RefCounted
    var reversal := -1
    for train in service._runs:
        if train.corridor.route!="1": continue
        for i in train.legs.size():
            if train.legs[i].kind!=service.Leg.TURNBACK or train.legs[i].station_id!="142": continue
            chosen=train
            reversal=i
            break
        if reversal>=0: break
    expect(reversal>=0,"line 1 true South Ferry station terminus exists")
    if reversal<0:
        quit(failures)
        return
    var station: Vector3 = city.placements[city.by_id["142"]].origin
    var starts: float = chosen.start_times[reversal]
    var arrival := sample(service,chosen.id,station,starts-.05)
    expect(not arrival.is_empty() and arrival.exit_only,"arrival is visible and exit-only")
    var previous := {}
    for i in service.CAR_COUNT:
        previous[i]=service.ride_state(chosen.id,i).pose
    for elapsed in [.05,2.50,3.75,5.50,7.75,9.0,10.75]:
        var row := sample(service,chosen.id,station,starts+elapsed)
        expect(not row.is_empty() and row.turnaround and not row.dwell and not row.boards,
            "time %.2f sec renders the same stationary closed train in its one real berth" % elapsed)
        for i in service.CAR_COUNT:
            var state: Dictionary = service.ride_state(chosen.id,i)
            var pose: Transform3D = state.pose
            expect(pose.origin.distance_to(previous[i].origin)<.025,
                "cab change keeps the physical location of car %d at time %.2f sec" % [i,elapsed])
    var departure := sample(service,chosen.id,station,float(chosen.start_times[reversal+1])+.15)
    expect(not departure.is_empty() and departure.dwell and departure.boards,"departure boards on the matching actual public platform")
    for i in service.CAR_COUNT:
        var state: Dictionary = service.ride_state(chosen.id,i)
        var pose: Transform3D = state.pose
        expect(pose.origin.distance_to(previous[i].origin)<.025,"departure stop still contains car %d in the arrival berth" % i)
    var corridor: RefCounted = chosen.corridor
    var layout = link.layout
    for along: int in [55,64,76,83,89,92,94,96]:
        var center: Vector3 = layout.sf_point(along,0.0)
        var vertex := point_index(corridor,center)
        expect(vertex>=0,"authored South Ferry station arc sample %d exists" % along)
        if vertex<0: continue
        var first_road: Vector3 = layout.sf_point(along,5.2133)
        var second_road: Vector3 = layout.sf_point(along,-5.2133)
        var a: Vector3 = service._track_point(corridor,corridor.metres[vertex],1.0)
        var b: Vector3 = service._track_point(corridor,corridor.metres[vertex],-1.0)
        var error := maxf(minf(a.distance_to(first_road),a.distance_to(second_road)),
            minf(b.distance_to(first_road),b.distance_to(second_road)))
        expect(error<.045,"station curve follows both native rail centers at %dm: %.3fm" % [along,error])
    var west: Vector3 = layout.center[layout.diamond_begin]
    var east: Vector3 = layout.center[layout.diamond_end]
    var crossing_right := (east-west).normalized().cross(Vector3.UP)
    var first := point_index(corridor,west)
    var last := point_index(corridor,east)
    expect(first>=0 and last>=0 and first!=last,"service shares both authored crossover endpoints")
    if first>=0 and last>=0 and first!=last:
        var direction := signf(last-first)
        var approach_right: Vector3 = corridor.track_rights[first]
        var approach_side := signf(approach_right.dot(crossing_right)*-direction)
        for n in 19:
            var along := lerpf(first,last,n/18.0)
            var start := floori(along)
            var end := mini(start+1,corridor.metres.size()-1)
            var distance: float = lerpf(corridor.metres[start],corridor.metres[end],along-start)
            var guide: Vector3 = service._sample_center(corridor,distance)+crossing_right*approach_side*1.905*(1.0-2.0*smoothstep(0.0,1.0,n/18.0))
            var on_track: Vector3 = service._track_point(corridor,distance,2.0*direction)
            expect(guide.distance_to(on_track)<.037,"car centre follows the drawn turnout at sample %d geometry gap %.3fm" % [n,guide.distance_to(on_track)])
    print("South Ferry physical turnback: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
