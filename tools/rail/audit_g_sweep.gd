extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Rails := preload("res://scripts/manhattan/network_tracks.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Gangway := preload("res://scripts/manhattan/r211t_gangway.gd")
const STEP := 2.0
const AXLE_HALF_M := 82*.0254*.5
const GAUGE_HALF_M := 1.435*.5
const COUPLER_Z := 9.2202
const COUPLER_Y := .79
const CELL := 24.0

var service: RefCounted
var faults := {}
var stops: Array[Dictionary] = []
var roads := {}
var railheads := {}
var deck_grid := {}
var route_grid := {}

func _initialize() -> void: run.call_deferred()

func run() -> void:
    var city := City.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    service = city.traffic
    var network := {}
    var g_run
    for run_item in service._runs:
        var road = run_item.corridor
        network[[road.route,road.index]] = road
        if road.route=="G" and g_run==null: g_run = run_item
    if g_run==null:
        push_error("No G geometry was built")
        city.queue_free()
        quit(2)
        return
    var live = g_run.corridor
    var trial := Service.Corridor.new()
    trial.route = live.route
    trial.index = live.index
    trial.points = live.points
    trial.metres = live.metres
    trial.track_rights = live.track_rights
    trial.track_widths = live.track_widths
    trial.hidden_spans = live.hidden_spans
    trial.set_stock("R211T")
    var ids: Array = []
    for line: Dictionary in city.lines:
        if line.id=="G":
            ids = line.path_variants[trial.index].stops
            break
    if ids.size()!=21 or ids[0]!="G22" or ids[-1]!="F27":
        push_error("Expected 21 public stops from Court Sq to Church Av")
        city.queue_free()
        quit(2)
        return
    for id: String in ids:
        var ix: int = city.by_id[id]
        var frame: Transform3D = city.placements[ix]
        stops.append({"id":id,"name":city.stops[ix].name,
            "at":service._closest_along(trial,frame.origin).x})
    var public_sign := 1.0 if float(stops[-1].at)>float(stops[0].at) else -1.0
    var lo := minf(stops[0].at,stops[-1].at)
    var hi := maxf(stops[0].at,stops[-1].at)
    for span: Vector2 in trial.hidden_spans:
        if span.y>=lo and span.x<=hi: issue("hidden_rail",.5*(span.x+span.y),span.y-span.x,0)
    var endpoints := {}
    for endpoint: Dictionary in [stops[0],stops[-1]]:
        var id: String = endpoint.id
        var modeled: bool = live.turnouts_by_station.has(id)
        endpoints[id] = {"called_turnback":false,"modeled_turnout":modeled}
        if not modeled: issue("missing_turnout:"+id,endpoint.at,1.0,0)
    var scheduled_gaps := 0
    for leg: Dictionary in g_run.legs:
        if int(leg.kind)==Service.Leg.TURNBACK and endpoints.has(leg.station_id):
            endpoints[leg.station_id].called_turnback = true
        if int(leg.kind)!=Service.Leg.RUNNING: continue
        var start: float = float(leg.distance)-int(leg.direction)*live.half_body_centres
        if not service._rail_covers_interval(live,start,start+int(leg.direction)*float(leg.length)):
            scheduled_gaps += 1
    var probes := PackedFloat64Array()
    for k in range(ceili((hi-lo)/STEP)+1):
        var at := minf(hi,lo+k*STEP)
        probes.append(at)
        var point: Vector3 = service._sample_center(trial,at)
        route_grid[cell(point)] = true
    build_deck_grid(city)
    build_road_grid(network,lo,hi)
    build_railhead_grid(city.track_mesh)
    var leg_metrics := []
    var path_samples := {}
    for side in [-1,1]:
        leg_metrics.append(sweep(trial,probes,side))
        var points := []
        for at: float in probes:
            var p: Vector3 = service._track_point(trial,at,side)
            points.append([at,p.x,p.y,p.z])
        path_samples[str(side)] = points if public_sign>0.0 else reversed(points)
    var station_fits := []
    var certified_bays := 0
    for stop: Dictionary in stops:
        var deck: Dictionary = city._preview_stock_deck(stop.id)
        for side in [-1,1]:
            var at: float = stop.at
            var poses := formation(trial,at,side)
            var covered: bool = service._rail_covers(trial,at)
            var fits := Passenger.formation_fits_platform(poses,deck,"R211T")
            if covered and fits: certified_bays += 1
            station_fits.append({"station":stop.id,"side":side,"rail":covered,"platform":fits})
            if not covered or not fits:
                issue("station_fit:"+String(stop.id),at,1.0,side)
    var report := {"route":"G","active_stock":live.profile.id,"service_source":live.traffic_source,
        "trial_stock":trial.profile.id,"length_m":hi-lo,"step_m":STEP,"schedule_legs_missing_rail":scheduled_gaps,
        "endpoints":endpoints,"stations":stops,"station_fits":station_fits,"station_passes":certified_bays,
        "running_sides":leg_metrics,"flags":faults,"lanes":path_samples}
    var output := "user://g-swept-audit.json"
    for arg: String in OS.get_cmdline_user_args():
        if arg.begins_with("--out="): output=arg.trim_prefix("--out=")
    var file := FileAccess.open(output,FileAccess.WRITE)
    if file==null:
        push_error("Could not write "+output)
        city.queue_free()
        quit(2)
        return
    file.store_string(JSON.stringify(report))
    file.close()
    print("G sweep: %.1f m, %d m step, %d public stops, %d/42 static stock fits, %d timetable legs missing rail, %d finding buckets" %
        [hi-lo,STEP,stops.size(),certified_bays,scheduled_gaps,faults.size()])
    print("Audit: "+output)
    city.queue_free()
    await process_frame
    quit(1 if "--strict" in OS.get_cmdline_user_args() and not faults.is_empty() else 0)

func reversed(items: Array) -> Array:
    items.reverse()
    return items

func cell(point: Vector3) -> Vector2i:
    return Vector2i(floori(point.x/CELL),floori(point.z/CELL))

func xz(point: Vector3) -> Vector2:
    return Vector2(point.x,point.z)

func near_route(key: Vector2i) -> bool:
    for dx in range(-1,2):
        for dz in range(-1,2):
            if route_grid.has(key+Vector2i(dx,dz)): return true
    return false

func build_deck_grid(city: Node3D) -> void:
    for index in city.stops.size():
        var frame: Transform3D = city.placements[index]
        var centre := cell(frame.origin)
        var near := false
        for k in range(-5,6):
            if near_route(cell(frame*Vector3(0,0,k*CELL))):
                near = true
                break
        if not near: continue
        var id: String = city.stops[index].id
        var deck: Dictionary = city._preview_stock_deck(id)
        if deck.is_empty(): continue
        var radius := float(deck.half_length)+absf(float(deck.get("stagger_m",0)))+11.0
        var cells := {}
        for k in range(-ceili(radius/CELL),ceili(radius/CELL)+1):
            centre = cell(frame*Vector3(0,0,k*CELL))
            for dx in range(-1,2):
                for dz in range(-1,2):
                    var at := centre+Vector2i(dx,dz)
                    if not near_route(at): continue
                    cells[at] = true
        for at: Vector2i in cells:
            if not deck_grid.has(at): deck_grid[at] = []
            deck_grid[at].append([id,deck])

func build_road_grid(network: Dictionary,lo: float,hi: float) -> void:
    for key: Array in network:
        var road = network[key]
        for i in range(1,road.points.size()):
            if road.route=="G" and (road.metres[i]<lo-12.0 or road.metres[i-1]>hi+12.0): continue
            var center: Vector3 = (road.points[i-1]+road.points[i])*.5
            if not near_route(cell(center)): continue
            for side in [-1,1]:
                var a: Vector3 = service._track_point(road,road.metres[i-1],side)
                var b: Vector3 = service._track_point(road,road.metres[i],side)
                var at := cell(a.lerp(b,.5))
                if not roads.has(at): roads[at] = []
                roads[at].append([a,b,String(road.route),side,road.index,road.metres[i-1],road.metres[i]])

func formation(c: RefCounted,at: float,side: int) -> Array[Transform3D]:
    return service._physical_car_poses(c,at+float(c.half_body_centres),1,side)

func region(at: float) -> String:
    for i in range(1,stops.size()):
        if at>=minf(stops[i-1].at,stops[i].at) and at<=maxf(stops[i-1].at,stops[i].at):
            return "%s–%s" % [stops[i-1].id,stops[i].id]
    return "terminal_lead"

func issue(kind: String,at: float,score: float,side: int) -> void:
    var section := region(at)
    var key := kind+"@"+section
    if not faults.has(key):
        faults[key] = {"kind":kind,"segment":section,"n":0,"max":-INF,"at":at,"side":side}
    var row: Dictionary = faults[key]
    row.n += 1
    if score<=float(row.max): return
    row.max = score
    row.at = at
    row.side = side

func sweep(c: RefCounted,probes: PackedFloat64Array,side: int) -> Dictionary:
    var stats := {"side":side,"grade":0.0,"bend":0.0,"body_yaw_step":0.0,"truck_yaw_step":0.0,
        "truck_relative_yaw":0.0,"shown_wheel_error":0.0,"ideal_wheel_error":0.0,"body_pin_error":0.0,
        "coupler_gap":0.0,"coupler_step":0.0,"distance_step":0.0,"gangway_closed":0,
        "railhead_gap":0.0,"railhead_misses":0,"body_pitch_step":0.0,"truck_pitch_step":0.0}
    var last: Array[Transform3D] = []
    var last_trucks: Array[Vector3] = []
    var last_couplers := PackedVector3Array()
    var prev_rail := Vector3.ZERO
    var prev_heading := Vector3.ZERO
    for at: float in probes:
        var rail: Vector3 = service._track_point(c,at,side)
        var forward: Vector3 = service._track_point(c,at+1.0,side)
        var backward: Vector3 = service._track_point(c,at-1.0,side)
        var heading := (forward-backward).normalized()
        check_adjacent(rail,heading,at,side)
        var right_rail := heading.cross(Vector3.UP).normalized()*Rails.RAIL_OFFSET
        for hand in [-1,1]:
            var separation := railhead_gap(rail+hand*right_rail)
            if separation>.22:
                stats.railhead_misses += 1
                peak(stats,"railhead_gap",separation,at,side,.22)
        if at>probes[0]:
            var step := rail-prev_rail
            var grade := absf(step.y)/maxf(.001,xz(step).length())
            var bend := rad_to_deg(prev_heading.angle_to(heading))
            peak(stats,"grade",grade,at,side,.06)
            peak(stats,"bend",bend,at,side,7.0)
        prev_rail = rail
        prev_heading = heading
        if at-float(c.half_consist)<0.0 or at+float(c.half_consist)>float(c.metres[-1]): continue
        var poses := formation(c,at,side)
        var trucks: Array[Vector3] = []
        var couplers := PackedVector3Array()
        for i in poses.size():
            var pose := poses[i]
            var car_at := at+float(c.half_body_centres)-i*float(c.car_pitch)
            if not pose.is_finite():
                issue("nonfinite_pose",at,1.0,side)
                continue
            if last.size()==poses.size():
                peak(stats,"distance_step",pose.origin.distance_to(last[i].origin),at,side,2.25)
                peak(stats,"body_yaw_step",yaw(pose.basis.z,last[i].basis.z),at,side,5.0)
                peak(stats,"body_pitch_step",pitch(pose.basis.z,last[i].basis.z),at,side,3.0)
            check_deck(pose,at,side)
            for end in [-1,1]:
                var pivot_at: float = car_at+end*float(c.half_truck_span)
                var shown: Transform3D = service._pose(c,pivot_at,1,side)
                var front: Vector3 = service._track_point(c,pivot_at+AXLE_HALF_M,side)
                var rear: Vector3 = service._track_point(c,pivot_at-AXLE_HALF_M,side)
                var axis := (front-rear).normalized()
                var right := axis.cross(Vector3.UP).normalized()
                var ideal := Transform3D(Basis(right,right.cross(axis),-axis),(front+rear)*.5)
                trucks.append(-shown.basis.z)
                if last_trucks.size()==2*poses.size():
                    var previous := last_trucks[trucks.size()-1]
                    peak(stats,"truck_yaw_step",yaw(trucks[-1],previous),at,side,6.0)
                    peak(stats,"truck_pitch_step",pitch(trucks[-1],previous),at,side,3.0)
                peak(stats,"truck_relative_yaw",yaw(axis,-pose.basis.z),at,side,14.0)
                peak(stats,"shown_wheel_error",wheel_error(c,shown,pivot_at,side),at,side,.025)
                peak(stats,"ideal_wheel_error",wheel_error(c,ideal,pivot_at,side),at,side,.025)
                peak(stats,"body_pin_error",(pose*Vector3(0,0,-end*float(c.half_truck_span))).distance_to(ideal.origin),at,side,.08)
            if i>=poses.size()-1: continue
            var next := poses[i+1]
            var gap := next*Vector3(0,COUPLER_Y,-COUPLER_Z)-pose*Vector3(0,COUPLER_Y,COUPLER_Z)
            var local_gap := pose.basis.inverse()*gap
            couplers.append(local_gap)
            peak(stats,"coupler_gap",gap.length(),at,side,.18)
            if last_couplers.size()==poses.size()-1:
                peak(stats,"coupler_step",local_gap.distance_to(last_couplers[i]),at,side,.07)
            if Gangway.fit(poses,i).is_empty():
                stats.gangway_closed += 1
                issue("gangway_closed",at,rad_to_deg(pose.basis.z.angle_to(next.basis.z)),side)
        last = poses
        last_trucks = trucks
        last_couplers = couplers
    return stats

func peak(stats: Dictionary,label: String,value: float,at: float,side: int,limit: float) -> void:
    stats[label] = maxf(float(stats[label]),value)
    if value>limit: issue(label,at,value,side)

func wheel_error(c: RefCounted,pose: Transform3D,at: float,side: int) -> float:
    var worst := 0.0
    for z in [-1,1]:
        var chain: float = at+z*AXLE_HALF_M
        var wheel_center: Vector3 = service._track_point(c,chain,side)
        var fore: Vector3 = service._track_point(c,chain+.35,side)
        var aft: Vector3 = service._track_point(c,chain-.35,side)
        var guide := (fore-aft).cross(Vector3.UP).normalized()
        for x in [-1,1]:
            var wheel := pose*Vector3(x*GAUGE_HALF_M,0,-z*AXLE_HALF_M)
            worst = maxf(worst,wheel.distance_to(wheel_center+guide*x*GAUGE_HALF_M))
    return worst

func check_deck(pose: Transform3D,at: float,side: int) -> void:
    var nearby: Array = deck_grid.get(cell(pose.origin),[])
    if nearby.is_empty(): return
    for row: Array in nearby:
        var shape: Dictionary = row[1]
        var frame: Transform3D = shape.frame
        if absf(pose.origin.y-frame.origin.y)>1.65: continue
        var center := Passenger.platform_coordinates(pose.origin,shape)
        if absf(center.x)>15.0 or absf(center.z)>float(shape.half_length)+17.0: continue
        var touched := false
        for z in range(-6,7):
            for x in [-1,0,1]:
                var point := pose*Vector3(x*1.49225,1.10,z*8.97/6.0)
                var p := Passenger.platform_coordinates(point,shape)
                if absf(p.y-float(shape.get("floor_y",1.1)))<.24 and Passenger._over_platform(p,shape,.012,false):
                    touched = true
                    break
            if touched: break
        if touched: issue("swept_deck:"+String(row[0]),at,1.0,side)

func check_adjacent(p: Vector3,direction: Vector3,at: float,side: int) -> void:
    var key := cell(p)
    var nearest := {}
    for dx in range(-1,2):
        for dz in range(-1,2):
            for row: Array in roads.get(key+Vector2i(dx,dz),[]):
                var name: String = row[2]
                if name=="G" and row[3]==side and at>float(row[5])-18.0 and at<float(row[6])+18.0: continue
                var a: Vector3 = row[0]
                var b: Vector3 = row[1]
                var d := xz(b-a)
                var t := clampf(xz(p-a).dot(d)/maxf(.0001,d.length_squared()),0.0,1.0)
                var projected := a.lerp(b,t)
                var lateral := xz(p-projected).length()
                if lateral>=3.048 or absf(p.y-projected.y)>=3.6652: continue
                var lane_id := [name,row[4],row[3]]
                if nearest.has(lane_id) and lateral>=float(nearest[lane_id][0]): continue
                var aligned := absf(xz(direction).normalized().dot(d.normalized()))>.97
                nearest[lane_id] = [lateral,absf(p.y-projected.y),aligned]
    var hits := {}
    for lane_id: Array in nearest:
        var road: Array = nearest[lane_id]
        if lane_id[0] in ["F","FX"] and road[0]<.18 and road[1]<.13 and road[2]: continue
        var label := "adjacent_rail:"+String(lane_id[0])
        hits[label] = maxf(float(hits.get(label,0)),3.048-float(road[0]))
    for label: String in hits:
        issue(label,at,hits[label],side)


func yaw(a: Vector3,b: Vector3) -> float:
    return absf(rad_to_deg(xz(a).angle_to(xz(b))))

func pitch(a: Vector3,b: Vector3) -> float:
    return absf(rad_to_deg(atan2(a.y,xz(a).length())-atan2(b.y,xz(b).length())))

func build_railhead_grid(mesh: Node3D) -> void:
    for bucket: Array in mesh._render_grid.values():
        for span in bucket:
            if not near_route(cell(span.begin.lerp(span.end,.5))): continue
            mesh._prepare_running_lanes(span)
            mesh._prepare_rail_heads(span)
            for i in span.head_parts.size():
                var lane = span.lane_sources[i >> 1]
                var head = mesh._shift_lane(lane,Rails.RAIL_OFFSET*(-1 if i%2==0 else 1))
                for part: Vector2 in span.head_parts[i]:
                    var a: Vector3 = head.begin.lerp(head.end,part.x)
                    var b: Vector3 = head.begin.lerp(head.end,part.y)
                    var key := cell(a.lerp(b,.5))
                    if not railheads.has(key): railheads[key] = []
                    railheads[key].append([a,b])

func railhead_gap(guide: Vector3) -> float:
    var best := 12.0
    var key := cell(guide)
    for dx in range(-1,2):
        for dz in range(-1,2):
            for head: Array in railheads.get(key+Vector2i(dx,dz),[]):
                var a: Vector3 = head[0]
                var b: Vector3 = head[1]
                var point := Geometry3D.get_closest_point_to_segment(guide,a,b)
                best = minf(best,point.distance_to(guide))
    return best
