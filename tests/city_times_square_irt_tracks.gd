extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const STATION := "127"
const ROUTES := ["1", "2", "3"]
const INNER_X := 2.08
const OUTER_X := 11.69

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ", label)


func drawn_lanes(rails: Node3D, station: Transform3D, z: float) -> Array[float]:
    var lanes: Array[float] = []
    var world := station * Vector3(0, 0, z)
    var cell: Vector2i = rails._cell(Vector2(world.x,world.z),rails.MERGE_CELL)
    var inverse := station.affine_inverse()
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in rails._merge_grid.get(cell+Vector2i(dx,dz),[]):
                if span.route not in ROUTES: continue
                rails._prepare_running_lanes(span)
                rails._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var a: Vector3 = inverse*span.lane_sources[i].begin
                    var b: Vector3 = inverse*span.lane_sources[i].end
                    if (a.z-z)*(b.z-z)>0.0 or absf(a.z-b.z)<.001: continue
                    var t := (z-a.z)/(b.z-a.z)
                    if not rails._inside_lane_part(span.lane_parts[i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i+1],t): continue
                    var at := a.lerp(b,t)
                    if absf(at.y)<.2 and not lanes.any(func(x: float) -> bool: return absf(x-at.x)<.12):
                        lanes.append(at.x)
    lanes.sort()
    return lanes


func run() -> void:
    var city := preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id[STATION])
    var deck: Dictionary = city._boarding_platform()
    var station: Transform3D = deck.frame
    expect(deck.form=="dual", "Times Square IRT keeps both islands")
    var traffic = city.traffic
    var calls := {}
    for run_item in traffic._runs:
        var corridor = run_item.corridor
        if corridor.route not in ROUTES: continue
        for leg: Dictionary in run_item.legs:
            if leg.kind!=traffic.Leg.DWELL or leg.station_id!=STATION: continue
            var direction := int(leg.direction)
            var key := "%s/%s/%d" % [corridor.route,corridor.variant,direction]
            if calls.has(key): continue
            calls[key] = true
            var expected_x := OUTER_X if corridor.route=="1" else INNER_X
            var docks := 0
            var usable := 0
            for car in traffic.CAR_COUNT:
                var pose: Transform3D = traffic._physical_car_pose(corridor,leg.distance,direction,direction,car)
                var x := (station.affine_inverse()*pose.origin).x
                if absf(absf(x)-expected_x)<.2: docks += 1
                var platform_side := Passenger.platform_side(pose,deck)
                if platform_side==0: continue
                var faces_out := (station.basis.inverse()*(pose.basis.x*platform_side)).x*x>0.0
                if faces_out==(corridor.route!="1"): usable += 1
            expect(docks==10, "%s stays on its assigned pair (%d/10 cars)" % [key,docks])
            expect(usable==10, "%s opens toward the island (%d/10 cars)" % [key,usable])
    for key in ["1/representative_weekday", "2/representative_weekday", "3/representative_weekday", "3/overnight_34th"]:
        for direction in [-1,1]:
            expect(calls.has("%s/%d" % [key,direction]), "%s keeps its %d platform call" % [key,direction])
    for z: float in [-101.0,-82.0,0.0,82.0,101.0]:
        var lanes := drawn_lanes(city.track_mesh,station,z)
        var centered := lanes.size()==4
        if centered:
            var expected := [-OUTER_X,-INNER_X,INNER_X,OUTER_X]
            for i in lanes.size(): centered = centered and absf(lanes[i]-expected[i])<.2
        expect(centered, "running railheads at %.1f are on all four lanes: %s" % [z,str(lanes)])
    await physics_frame
    await physics_frame
    var space := root.world_3d.direct_space_state
    for x: float in [-OUTER_X,-INNER_X,INNER_X,OUTER_X]:
        for edge: float in [-1.12,1.12]:
            var a := station*Vector3(x+edge,1.53,-101.0)
            var b := station*Vector3(x+edge,1.53,101.0)
            var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,[city.body.get_rid()]))
            expect(hit.is_empty(), "lane %.2f clears the station and both portals at %.2f" % [x,edge])
    city.select_station(city.by_id["725"])
    var flushing: Dictionary = city._boarding_platform()
    expect(flushing.form=="island" and absf(flushing.edge-4.56)<.01,"Flushing island between the surveyed track axes")
    var served := {}
    for item in traffic._runs:
        var line = item.corridor
        if line.route not in ["7","7X"]: continue
        for stop in item.legs:
            if stop.kind!=traffic.Leg.DWELL or stop.station_id!="725": continue
            var key := str(line.route,"/",stop.direction)
            if served.has(key): continue
            served[key] = true
            for car in line.car_count:
                var pose: Transform3D = traffic._physical_car_pose(line,stop.distance,stop.direction,stop.direction,car)
                var local: Vector3 = flushing.frame.affine_inverse()*pose.origin
                expect(absf(absf(local.x)-5.99)<.2 and Passenger.platform_side(pose,flushing)!=0,
                    "%s car %d reaches Flushing island, x=%.2f" % [key,car,local.x])
    expect(served.size()>=2,"Flushing service in both directions")
    print("Times Square IRT tracks: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
