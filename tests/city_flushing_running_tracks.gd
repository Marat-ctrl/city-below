extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const EXPRESS_STOPS := ["712","707","702"]
const OUTER_STOPS := ["716","715","714","713","712","711","710","709","708","707","706","705","702"]
const LOCAL_ONLY := ["716","715","714","713","711","710","709","708","706","705"]

var _failures := 0
var _checks := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    _checks += 1
    if not ok:
        _failures += 1
        print("FAIL ",label)

func mesh_section(rails: Node3D, frame: Transform3D) -> Array[Vector2]:
    var seen: Array[Vector2] = []
    var centre: Vector2i = rails._cell(Vector2(frame.origin.x,frame.origin.z),rails.MERGE_CELL)
    var inverse := frame.affine_inverse()
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in rails._merge_grid.get(centre+Vector2i(dx,dz),[]):
                if span.route not in ["7","7X"]: continue
                rails._prepare_running_lanes(span)
                rails._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var a: Vector3 = inverse*span.lane_sources[i].begin
                    var b: Vector3 = inverse*span.lane_sources[i].end
                    if a.z*b.z>0 or absf(a.z-b.z)<.001: continue
                    var t := -a.z/(b.z-a.z)
                    if not rails._inside_lane_part(span.lane_parts[i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i+1],t): continue
                    var at := a.lerp(b,t)
                    var transverse := Vector2(at.x,at.y)
                    if absf(at.x)>25.0: continue
                    if not seen.any(func(old: Vector2) -> bool: return old.distance_to(transverse)<.15):
                        seen.append(transverse)
    seen.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
    return seen

func lanes(traffic: RefCounted, corridor: RefCounted, frame: Transform3D) -> Array[Vector3]:
    var chain := INF
    var closest := INF
    var inverse := frame.affine_inverse()
    for i in range(1,corridor.points.size()):
        var a: Vector3 = inverse*corridor.points[i-1]
        var b: Vector3 = inverse*corridor.points[i]
        if a.z*b.z>0 or absf(a.z-b.z)<.001: continue
        var t := -a.z/(b.z-a.z)
        var x := absf(lerpf(a.x,b.x,t))
        if x>=closest: continue
        closest=x
        chain=lerpf(corridor.metres[i-1],corridor.metres[i],t)
    if is_inf(chain): return []
    return [inverse*traffic._track_point(corridor,chain,-1),inverse*traffic._track_point(corridor,chain,1)]

func grade_through(corridor: RefCounted, west: Vector3, east: Vector3) -> float:
    var worst := 0.0
    var bounds := Rect2(Vector2(west.x,west.z),Vector2.ZERO).expand(Vector2(east.x,east.z)).grow(84.0)
    for i in range(1,corridor.points.size()):
        var a: Vector3 = corridor.points[i-1]
        var b: Vector3 = corridor.points[i]
        if not bounds.has_point(Vector2(a.x,a.z)): continue
        var distance := Vector2(a.x-b.x,a.z-b.z).length()
        if distance>.25: worst = maxf(worst,absf(a.y-b.y)/distance)
    return worst

func check_boarding(city: Node3D, id: String) -> void:
    city.select_station(city.by_id[id])
    var deck: Dictionary = city._boarding_platform()
    if id=="702":
        expect(deck.platform_spans.size()==2,"Willets uses side and offset island for regular boarding")
    else:
        expect(deck.form=="dual","%s has the two public islands beside a single center rail" % id)
    for code in ["7","7X"]:
        var checked := {}
        for run_item in city.traffic._runs:
            if run_item.corridor.route!=code: continue
            for leg in run_item.legs:
                if leg.station_id!=id or leg.kind!=city.traffic.Leg.DWELL or checked.has(leg.direction): continue
                checked[leg.direction]=true
                var usable := 0
                for car in city.traffic.CAR_COUNT:
                    var pose: Transform3D = city.traffic._physical_car_pose(run_item.corridor,leg.distance,leg.direction,leg.direction,car)
                    if Passenger.platform_side(pose,deck)!=0: usable += 1
                expect(usable>=9,"%s %s direction %d has %d/10 cars with boardable platform edges" % [id,code,leg.direction,usable])
        expect(checked.size()==2,"%s %s retains two directional model calls" % [id,code])

func flyover_train(city: Node3D, train: RefCounted) -> bool:
    city.select_station(city.by_id["705"])
    var service = city.traffic
    var deck: Transform3D = city.placements[city.current_index]
    var center := float(service._closest_along(train.corridor,deck.origin).x)
    for i in train.legs.size():
        var leg: Dictionary = train.legs[i]
        if leg.kind!=service.Leg.RUNNING: continue
        var target: float = (center-float(leg.distance))*int(leg.direction)+4.0*service.CAR_PITCH
        if target<0.0 or target>float(leg.length): continue
        var elapsed := 0.0
        while elapsed<float(leg.duration) and service._running_motion(leg,elapsed).x<target:
            elapsed += .18
        service._clock = fposmod(train.start_times[i]+elapsed-train.shift+train.delay,train.cycle)
        service._stale = true
        var row: Dictionary = service.ride_state(train.id,4)
        if not row.get("physical",false): continue
        var local := deck.affine_inverse()*(row.pose as Transform3D).origin
        if absf(local.z)>10.0 or local.y<6.0: continue
        city.train_draw.clear()
        for frame in 5: city._render_station_trains(.065)
        expect(not row.get("dwell",false) and not row.get("boards",false),
            "the 111 St flyover train does not stop or open doors")
        expect(Passenger.platform_side(row.pose,city._boarding_platform())==0,
            "the upper track cannot be boarded from the lower platforms")
        expect(service.next_arrivals("705",10,["7X"]).is_empty()
            and not service.ride_candidates("705").any(func(call: Dictionary) -> bool: return call.route=="7X"),
            "a passing 7X is absent from both arrivals and boarding at 111 St")
        return city.train_draw.visible_consist_ids().has(train.id)
    return false

func check_runtime(city: Node3D, out: Array) -> void:
    expect(out.size()==1,"only one representative 7X consist may use the reversible center")
    if out.size()!=1: return
    var run_item = out[0]
    var service = city.traffic
    var directions := {}
    for i in int(ceil(run_item.cycle/31.0)):
        service._clock = 31.0*i
        service._stale = true
        service._refresh_heads()
        var center_users := 0
        for head: Dictionary in service._head_rows:
            if head.run.corridor.route!="7X" or not head.rail_visible: continue
            if absf(city.flushing.spacing(head.pose.origin,"7X"))>.015: continue
            center_users += 1
            directions[int(head.direction)] = true
        if center_users>1:
            expect(false,"no opposing 7X trains on the same road")
            return
    expect(directions.size()==2,"the corridor is traversed by real 7X poses in both directions at different times")

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var corridor := {}
    var express_units := []
    var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mta_flushing_running_tracks.json"))
    for run_item in city.traffic._runs:
        if run_item.corridor.route in ["7","7X"]:
            corridor[run_item.corridor.route] = run_item.corridor
        if run_item.corridor.route=="7X": express_units.append(run_item)
    for id in OUTER_STOPS:
        var frame: Transform3D = city.placements[city.by_id[id]]
        var local := lanes(city.traffic,corridor["7"],frame)
        var express := lanes(city.traffic,corridor["7X"],frame)
        var visible := mesh_section(city.track_mesh,frame)
        print(id," mesh=",visible," express=",express," local=",local)
        expect(visible.size()==3,"%s has one center track and two local outer tracks" % id)
        expect(express.size()==2 and express[0].distance_to(express[1])<.15,"%s has only one shared express lane, not two" % id)
        if express.size()==2:
            var x := float(source.stops[id].middle_toward_flushing_m)
            expect(absf(express[0].x-x)<.18,"%s retains native MTA center position %.3f m" % [id,x])
        if local.size()==2:
            var width := absf(local[0].x-local[1].x)
            expect(absf(width-2.0*float(source.stops[id].width))<.25,"%s retains native MTA outer axis spacing %.3f m" % [id,width])
            for lane: Vector3 in local+express:
                expect(visible.any(func(at: Vector2) -> bool: return at.distance_to(Vector2(lane.x,lane.y))<.13),
                    "%s physical wheel poses match visible rails: %s" % [id,lane])
        if id=="705" and express.size()==2 and local.size()==2:
            expect(minf(express[0].y,express[1].y)>maxf(local[0].y,local[1].y)+4.0,
                "111 St express rails pass above the two local revenue tracks")
    var scheduled := {}
    for run_item in city.traffic._runs:
        if run_item.corridor.route!="7X": continue
        for leg: Dictionary in run_item.legs:
            if leg.kind==city.traffic.Leg.DWELL: scheduled[leg.station_id]=true
    for id in LOCAL_ONLY: expect(not scheduled.has(id),"%s is a normal 7X bypass, not a local call" % id)
    for id in EXPRESS_STOPS: expect(scheduled.has(id),"%s retains express boarding" % id)
    for id in EXPRESS_STOPS: check_boarding(city,id)
    var west: Vector3 = city.placements[city.by_id["718"]].origin
    var east: Vector3 = city.placements[city.by_id["702"]].origin
    for route in ["7","7X"]:
        var grade := grade_through(corridor[route],west,east)
        print(route," modeled maximum grade ",snappedf(100.0*grade,.01),"%")
        expect(grade<.082,"%s approaches do not introduce a vertical kink" % route)
    check_runtime(city,express_units)
    if express_units.size()==1:
        expect(flyover_train(city,express_units[0]),"a non-stopping 7X is visible on the upper route from the 111 St platform")
    print("Flushing rail checks: ",_checks," failures=",_failures," active express consists=",express_units.size())
    quit(_failures)
