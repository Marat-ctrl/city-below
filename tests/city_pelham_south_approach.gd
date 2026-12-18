extends SceneTree

const World := preload("res://scenes/city_preview.tscn")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const STEP := .095

var checks := 0
var failures := 0

func _initialize() -> void:
    verify.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if not ok: failures+=1
    print(("PASS " if ok else "FAIL ")+label)

func interstation_legs(unit: RefCounted) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for i in unit.legs.size()-2:
        var start: Dictionary = unit.legs[i]
        var run: Dictionary = unit.legs[i+1]
        var stop: Dictionary = unit.legs[i+2]
        if start.kind!=Service.Leg.DWELL or run.kind!=Service.Leg.RUNNING or stop.kind!=Service.Leg.DWELL: continue
        if start.station_id=="619" and stop.station_id=="621" or start.station_id=="621" and stop.station_id=="619":
            result.append(run)
    return result

func maximums(traffic: RefCounted, unit: RefCounted, leg: Dictionary) -> Vector2:
    var max_step := 0.0
    var max_yaw := 0.0
    var direction := int(leg.direction)
    var road: float=traffic._physical_side(unit.corridor,direction)
    for i in range(1,ceili(float(leg.duration)/STEP)):
        var prev: Vector2=traffic._running_motion(leg,(i-1)*STEP)
        var next: Vector2=traffic._running_motion(leg,i*STEP)
        var old := float(leg.distance)+direction*prev.x
        var at := float(leg.distance)+direction*next.x
        for car in Service.CAR_COUNT:
            var before: Transform3D=traffic._physical_car_pose(unit.corridor,old,direction,road,car)
            var now: Transform3D=traffic._physical_car_pose(unit.corridor,at,direction,road,car)
            max_step=maxf(max_step,before.origin.distance_to(now.origin))
            max_yaw=maxf(max_yaw,before.basis.z.angle_to(now.basis.z))
    return Vector2(max_step,rad_to_deg(max_yaw))


func rail_support(mesh: Node3D, at: Vector3) -> float:
    var best := INF
    var cell: Vector2i=mesh._cell(Vector2(at.x,at.z),mesh.MERGE_CELL)
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in mesh._merge_grid.get(cell+Vector2i(dx,dz),[]):
                if span.route not in ["6","6X"]: continue
                mesh._prepare_running_lanes(span)
                mesh._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var lane = span.lane_sources[i]
                    var local := Geometry3D.get_closest_point_to_segment(at,lane.begin,lane.end)
                    var t: float = local.distance_to(lane.begin)/maxf(.001,lane.begin.distance_to(lane.end))
                    if not mesh._inside_lane_part(span.lane_parts[i],t): continue
                    if not mesh._inside_lane_part(span.head_parts[2*i],t): continue
                    if not mesh._inside_lane_part(span.head_parts[2*i+1],t): continue
                    best=minf(best,local.distance_to(at))
    return best

func check_shared_surface(city: Node3D, corridor: RefCounted, label: String) -> void:
    var seen := 0
    var farthest := 0.0
    var tightest := INF
    var widest := 0.0
    for i in range(1,corridor.points.size(),3):
        var midpoint: Vector3=corridor.points[i-1].lerp(corridor.points[i],.5)
        if midpoint.x<6760.0 or midpoint.x>7210.0 or midpoint.z< -12460.0 or midpoint.z> -11950.0: continue
        var chain := lerpf(corridor.metres[i-1],corridor.metres[i],.5)
        var left: Vector3=city.traffic._track_point(corridor,chain,-1.0)
        var right: Vector3=city.traffic._track_point(corridor,chain,1.0)
        var delta := left.distance_to(right)
        tightest=minf(tightest,delta)
        widest=maxf(widest,delta)
        farthest=maxf(farthest,maxf(rail_support(city.track_mesh,left),rail_support(city.track_mesh,right)))
        seen+=1
    print(label," shared outer samples=",seen," track-center separation range=",[tightest,widest]," farthest from emitted rail center=",farthest)
    expect(seen>=12 and tightest>3.70 and widest<3.90,label+" keeps both existing outer running lanes separated")
    expect(farthest<.14,label+" each simulated road follows both emitted rail heads")


func verify() -> void:
    var city:=World.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var traffic: RefCounted=city.traffic
    for code: String in ["6","6X"]:
        var unit: RefCounted=traffic._runs_by_id[code+":0:0"]
        check_shared_surface(city,unit.corridor,code)
        var legs := interstation_legs(unit)
        expect(legs.size()==2,code+" serves both ways between the two stations")
        for leg: Dictionary in legs:
            var metrics := maximums(traffic,unit,leg)
            var label := "%s direction %d" % [code,leg.direction]
            print(label," max car step (metres) / heading change (degrees) at 95ms: ",metrics)
            expect(metrics.x<1.83,label+" retains a bounded physical car step")
            expect(metrics.y<8.5,label+" car heading has no step over 8.5 degrees in 95ms")
        for stop: String in ["619","621"]:
            city.select_station(city.by_id[stop])
            var deck: Dictionary=city._boarding_platform()
            var dirs := {}
            for call: Dictionary in traffic._calls_by_station.get(stop,[]):
                if call.run!=unit or not call.has_rail: continue
                var hold: Dictionary=unit.legs[call.index]
                var dir := int(hold.direction)
                if dirs.has(dir): continue
                dirs[dir]=true
                var road: float=traffic._physical_side(unit.corridor,dir)
                var at_least := 0
                for car in Service.CAR_COUNT:
                    var at: Transform3D=traffic._physical_car_pose(unit.corridor,hold.distance,dir,road,car)
                    var side := Passenger.platform_side(at,deck)
                    if side and not Passenger.platform_door_slots(at,side,deck).is_empty(): at_least += 1
                expect(at_least>=7,"%s %s direction %d has %d/10 real platform-side doors" % [code,stop,dir,at_least])
            expect(dirs.size()==2,"%s %s retains both station calls" % [code,stop])
    print("Pelham shared approach: ",checks," checks, ",failures," failures.")
    quit(int(failures>0))
