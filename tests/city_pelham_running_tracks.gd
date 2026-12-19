extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const EXPRESS_STOPS := ["619","613","608"]
const INNER_STOPS := ["619","618","617","616","615","614","613","612","611","610","609","608"]
const SHARED_STOPS := ["607","606","604","603","602","601"]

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
                if span.route not in ["6","6X"]: continue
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

func sample_profile(corridor: RefCounted, poses: Array[Vector3]) -> float:
    var worst := 0.0
    for i in range(1,corridor.points.size()):
        var a: Vector3 = corridor.points[i-1]
        var b: Vector3 = corridor.points[i]
        var delta := b-a
        var run := Vector2(delta.x,delta.z).length()
        if run<.3: continue
        for at: Vector3 in poses:
            if Vector2(at.x-a.x,at.z-a.z).length()>330.0: continue
            worst=maxf(worst,absf(delta.y)/run)
            break
    return worst

func check_express_runtime(city: Node3D, express_units: Array) -> void:
    expect(express_units.size()==1,"the shared center lane has only one representative express unit")
    if express_units.size()!=1: return
    var seen := {}
    var service = city.traffic
    var run_item = express_units[0]
    for i in int(ceil(run_item.cycle/37.0)):
        service._clock = 37.0*i
        service._stale = true
        service._refresh_heads()
        var center_users := 0
        for head: Dictionary in service._head_rows:
            if head.run.corridor.route!="6X" or not head.rail_visible: continue
            var at: Vector3 = head.pose.origin
            if absf(city.pelham.spacing(at,"6X"))>.015: continue
            center_users += 1
            seen[int(head.direction)]=true
        if center_users>1:
            expect(false,"no opposing 6X consists may occupy the center lane")
            return
    expect(seen.size()==2,"runtime physically uses the center lane in both directions at different times")
    var express_scheduled := {}
    for leg: Dictionary in run_item.legs:
        if leg.kind==service.Leg.DWELL: express_scheduled[leg.station_id]=true
    for id in INNER_STOPS:
        expect(express_scheduled.has(id)==(id in EXPRESS_STOPS),"%s scheduled express stops match its actual public boarding platforms" % id)

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var corridor := {}
    var express_units := []
    for run_item in city.traffic._runs:
        if run_item.corridor.route in ["6","6X"]: corridor[run_item.corridor.route] = run_item.corridor
        if run_item.corridor.route=="6X": express_units.append(run_item)
    for id in INNER_STOPS+SHARED_STOPS:
        var frame: Transform3D = city.placements[city.by_id[id]]
        var local := lanes(city.traffic,corridor["6"],frame)
        var express := lanes(city.traffic,corridor["6X"],frame)
        var visible := mesh_section(city.track_mesh,frame)
        print(id," mesh=",visible," express=",express," local=",local)
        if id in INNER_STOPS:
            expect(visible.size()==3,"%s has exactly one middle rail and two local outer rails" % id)
            if express.size()==2:
                expect(express[0].distance_to(express[1])<.15,"%s peak service has one shared center lane, not two" % id)
            else:
                expect(false,"%s express train corridor missing" % id)
        else:
            expect(visible.size()==2,"%s uses two outer public running rails north of Parkchester" % id)
            if express.size()==2 and local.size()==2:
                local.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.x<b.x)
                express.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.x<b.x)
                expect(maxf(local[0].distance_to(express[0]),local[1].distance_to(express[1]))<.16,
                    "%s express shares the same ordinary local rails" % id)
    for id in EXPRESS_STOPS:
        city.select_station(city.by_id[id])
        var deck: Dictionary = city._boarding_platform()
        expect(deck.form=="dual","%s has two island platforms, not side platforms beside a fabricated pair" % id)
        for code in ["6","6X"]:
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
    var grade_sites: Array[Vector3] = []
    for id in ["613","612","611","609","608"]:
        grade_sites.append(city.placements[city.by_id[id]].origin)
    for code in ["6","6X"]:
        var grade := sample_profile(corridor[code],grade_sites)
        print(code," maximum measured Pelham station approach grade ",grade*100.0,"%")
        expect(grade<.085,"%s has no abrupt joining grades at the portal, bridge or Parkchester" % code)
    check_express_runtime(city,express_units)
    print("Pelham rail checks: ",_checks," failures=",_failures," active express consists=",express_units.size())
    quit(_failures)
