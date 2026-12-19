extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const STATION := "247"

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func terminal_run(service, route: String) -> Dictionary:
    for train in service._runs:
        if train.corridor.route != route: continue
        for index in train.legs.size():
            var leg: Dictionary = train.legs[index]
            if leg.kind == service.Leg.TURNBACK and leg.station_id == STATION:
                return {"run":train,"index":index,"phase":train.start_times[index]}
    return {}


func approach_at(service, train, at: float, departure: int) -> float:
    for index in train.legs.size():
        var leg: Dictionary = train.legs[index]
        if leg.kind != service.Leg.RUNNING or int(leg.direction) == departure: continue
        var start := float(leg.distance)
        var end := start+int(leg.direction)*float(leg.length)
        if at < minf(start,end) or at > maxf(start,end): continue
        var travelled := absf(at-start)
        var lo := 0.0
        var hi := float(leg.duration)
        for _step in 24:
            var half := .5*(lo+hi)
            if service._running_motion(leg,half).x < travelled: lo = half
            else: hi = half
        return float(train.start_times[index])+.5*(lo+hi)
    return INF


func inspect_rails(city, leader, follower) -> void:
    var service = city.traffic
    var junction: Node3D = city.track_mesh.get_node_or_null("RailCorridors/FlatbushAvApproach")
    expect(is_instance_valid(junction) and junction.get_child_count() == 2,
        "both authentic diagonals draw railheads")
    var paths: Array[PackedVector3Array] = service.terminal_mesh_paths(STATION)
    expect(paths.size() == 4,"terminal exposes two diagonal roads and both through tracks")
    if paths.size() != 4: return
    var two: Dictionary = leader.corridor.turnouts_by_station[STATION]
    var five: Dictionary = follower.corridor.turnouts_by_station[STATION]
    expect(two.berth_key == five.berth_key,"2 and 5 reserve one physical berth")
    var worst_fit := 0.0
    var worst_slope := 0.0
    var worst_render := 0.0
    for route: Dictionary in two.diagonals:
        var points: PackedVector3Array = route.points
        worst_fit = maxf(worst_fit,float(route.max_xy_fit_m))
        for index in points.size()-1:
            var delta := points[index+1]-points[index]
            worst_slope = maxf(worst_slope,absf(delta.y)/maxf(delta.slide(Vector3.UP).length(),.001))
    var departure: Dictionary = two.departure_road
    var other: Dictionary = five.departure_road
    var release := int(departure.direction)
    for i in departure.points.size():
        var point: Vector3 = departure.points[i]
        var chain := float(departure.metres[i])*release
        var along: Vector3 = service._track_point(leader.corridor,chain,release*2.0)
        worst_render = maxf(worst_render,point.distance_to(along))
        var share := INF
        for j in range(1,other.points.size()):
            var near := Geometry3D.get_closest_point_to_segment(point,other.points[j-1],other.points[j])
            share = minf(share,near.distance_to(point))
        worst_render = maxf(worst_render,share)
    expect(worst_fit < 1.50,"fitted road uses archived centreline with limited XY seam correction")
    expect(worst_slope < .045,"borrowed game rail height has a bounded slope")
    expect(worst_render < .06,"service 2, service 5 and rail mesh use the same path")
    print("Flatbush rail fit: %.3fm source fit, %.3f%% grade, %.3fm shared track." %
        [worst_fit,100.0*worst_slope,worst_render])


func inspect_platform(city, leader, leg_index: int) -> void:
    var service = city.traffic
    var corridor = leader.corridor
    var kit: Node3D = city._build_station_model(city.by_id[STATION],city)
    var deck: Dictionary = kit.boarding_geometry()
    kit.free()
    var stock := Stock.get_profile("R142")
    corridor.set_stock("R142")
    for leg: Dictionary in [leader.legs[leg_index-1],leader.legs[(leg_index+1)%leader.legs.size()]]:
        var direction := int(leg.direction)
        var side: float = service._physical_side(corridor,direction)
        var cars: Array[Transform3D] = service._physical_car_poses(corridor,float(leg.distance),direction,side)
        var cont: Transform3D = cars[0]
        var compatible := false
        for flank: int in [-1,1]:
            var door_count := 0
            for index in cars.size():
                var kind := Stock.car_kind("R142",index)
                var reversed := Stock.cab_reversed("R142",index)
                for z: float in Stock.door_slots("R142",kind,reversed,flank):
                    var sill := Passenger.platform_coordinates(cars[index]*Vector3(flank*stock.threshold_x,stock.floor_y,z),deck)
                    var outward := Passenger._platform_basis(sill.z,deck).inverse()*(cars[index].basis.x*flank)
                    var edge := signf(outward.x)*float(deck.edge)
                    var gap := (edge-sill.x)*signf(outward.x)
                    if gap > .025 and gap < .42 and absf(sill.y-float(deck.get("floor_y",Passenger.PLATFORM_Y))) < .18:
                        var local := sill+outward*((gap+.35)/absf(outward.x))
                        if Passenger._over_platform(local,deck,.26):
                            door_count += 1
            if door_count == 30: compatible = true
        expect(compatible and cars.size() == 10,"all thirty doors on one real side fit R142 during "+String(leg.call_kind))
        expect(service._rail_covers(corridor,float(leg.distance)-direction*corridor.half_body_centres),
            "whole R142 including its couplers remains within terminal rail")
        expect(cont.origin.is_finite(),"car pose is finite on the used rail")
    corridor.set_stock(Stock.LEGACY)


func inspect_traffic(service, leader, follower, turn_phase: float) -> void:
    var departure: Dictionary = leader.corridor.turnouts_by_station[STATION]
    var arrival: Dictionary = follower.corridor.turnouts_by_station[STATION]
    var approach_distance := .5*float(follower.corridor.car_pitch)+28.0
    var approach := approach_at(service,follower,float(arrival.gate)+int(arrival.departure)*approach_distance,arrival.departure)
    expect(is_finite(approach),"5 can approach the shared terminal berth")
    if not is_finite(approach): return
    service._runs.assign([leader,follower])
    service._clock = 2.0*maxf(leader.cycle,follower.cycle)
    service._stale = true
    service._spacing_until = 0.0
    service._paced_runs.clear()
    leader.shift = turn_phase+4.0-service._clock
    follower.shift = approach-service._clock
    leader.delay = 0.0
    follower.delay = 0.0
    leader.pace = 1.0
    follower.pace = 1.0
    service.advance(.05)
    expect(follower.pace < .80,"queued 5 brakes while 2 holds the occupied road")
    var min_clearance := INF
    var overlaps := 0
    var released := false
    var pos := Vector3.INF
    var max_step := 0.0
    var heading := Vector3.ZERO
    var max_yaw := 0.0
    for _tick in 800:
        service.advance(.095)
        service._refresh_heads()
        var leader_head: Dictionary = service._spotted.get(leader.id,{})
        var follower_head: Dictionary = service._spotted.get(follower.id,{})
        if leader_head.is_empty() or follower_head.is_empty(): continue
        var leader_clear: float = service._berth_clearance(leader_head,departure)
        var follower_clear: float = service._berth_clearance(follower_head,arrival)
        if leader_clear <= 0.0:
            min_clearance = minf(min_clearance,follower_clear)
            if follower_clear < -.01: overlaps += 1
        elif follower_clear < 0: released = true
        var car: Transform3D = service.ride_state(leader.id,0).pose
        if pos.is_finite():
            max_step = maxf(max_step,pos.distance_to(car.origin))
            max_yaw = maxf(max_yaw,rad_to_deg(heading.angle_to(car.basis.z)))
        pos = car.origin
        heading = car.basis.z
        if released and leader_clear > 100.0: break
    expect(overlaps == 0 and min_clearance >= 2.0,"both consists clear the same protected berth")
    expect(released,"5 enters after the departing 2 clears")
    expect(max_step < 1.60 and max_yaw < 5.0,"switch movement is physically continuous")
    print("Flatbush shared berth: %d overlaps, %.2fm minimum, %.3fm/%.3f° max per 95ms." %
        [overlaps,min_clearance,max_step,max_yaw])


func run() -> void:
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id[STATION])
    var service = city.traffic
    var two := terminal_run(service,"2")
    var five := terminal_run(service,"5")
    expect(not two.is_empty() and not five.is_empty(),"both authentic services call at Flatbush")
    if not two.is_empty() and not five.is_empty():
        var run_two: RefCounted = two.run
        var run_five: RefCounted = five.run
        var bound: bool = run_two.corridor.turnouts_by_station.has(STATION) and run_five.corridor.turnouts_by_station.has(STATION)
        expect(bound,"real terminal geometry is physically bound for both services")
        if bound:
            inspect_rails(city,run_two,run_five)
            inspect_platform(city,run_two,int(two.index))
            inspect_traffic(service,run_two,run_five,float(two.phase))
    print("Flatbush physical turnback: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    quit(failures)
