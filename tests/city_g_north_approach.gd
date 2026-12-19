extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Street := preload("res://scripts/manhattan/street_builder.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const DOCKS := {
    "G22":[Vector3(5938.328,-4.215926,-5082.353),Vector3(.882836,0,-.469681),10],
    "G24":[Vector3(5440.634,-6.388206,-4806.785),Vector3(.826667,0,-.562692),3],
    "G26":[Vector3(5041.870,-.589618,-3395.044),Vector3(-.126049,0,-.992024),6],
}

var failures := PackedStringArray()

func _initialize() -> void: run.call_deferred()

func expect(ok: bool,label: String) -> void:
    if not ok: failures.append(label)

func run() -> void:
    var city := City.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var g
    for run_item in service._runs:
        if run_item.corridor.route=="G":
            g = run_item
            break
    if g==null:
        push_error("The public G road is absent")
        city.queue_free()
        quit(2)
        return
    var road = g.corridor
    var stock := Service.Corridor.new()
    stock.route = "G"
    stock.points = road.points
    stock.metres = road.metres
    stock.track_rights = road.track_rights
    stock.track_widths = road.track_widths
    stock.hidden_spans = road.hidden_spans
    stock.set_stock("R211T")
    expect(road.profile.id==Stock.LEGACY,"unchanged live G profile")
    var stops := {}
    for id: String in DOCKS:
        var ix: int = city.by_id[id]
        var frame: Transform3D = city.placements[ix]
        var station: Dictionary = city.stops[ix]
        var deck: Dictionary = city._preview_stock_deck(id)
        var at: Vector2 = service._closest_along(road,frame.origin)
        stops[id] = at.x
        var pins := PackedStringArray()
        var min_street := INF
        for entry: Dictionary in Street.options(city,ix):
            min_street = minf(min_street,city.street_level(ix,entry)-frame.origin.y)
            var p: Vector3 = entry.point
            pins.append("%s:%.2f/%.2f/%.2f" % [entry.id,p.x,p.y,p.z])
        var checked := 0
        var trial_sides := 0
        var dock_name := String(station.name)
        expect(frame.origin.distance_to(DOCKS[id][0])<.025 and frame.basis.z.dot(DOCKS[id][1])>.9999,
            "%s keeps its prior station frame" % id)
        expect(at.y<.10,"%s track center stays on original platform axis" % id)
        expect(absf(min_street-8.09)<.03 and pins.size()==int(DOCKS[id][2]),
            "%s keeps its public entries and modeled street clearance" % id)
        for side in [-1,1]:
            var peer: Vector3 = Passenger.platform_coordinates(service._track_point(road,at.x,side),deck)
            expect(absf(peer.y)<.045,"%s keeps its boarding level on side %d" % [id,side])
            var expected_half := {"G22":4.646,"G24":4.629,"G26":1.905}
            expect(absf(absf(peer.x)-float(expected_half[id]))<.055,
                "%s keeps its existing track spacing on side %d" % [id,side])
            var poses: Array[Transform3D] = service._physical_car_poses(stock,at.x+stock.half_body_centres,1,side)
            if Passenger.formation_fits_platform(poses,deck,"R211T"): trial_sides += 1
            if id=="G24":
                var call_poses: Array[Transform3D] = service._physical_car_poses(stock,at.x+side*stock.half_body_centres,side,side)
                var issues := Passenger.platform_service_issues(call_poses,deck,"R211T")
                print("G24 R211T static directional berth ",side,": ",
                    "clear / all doors" if issues.is_empty() else str(issues))
            var doors := 0
            for i in road.car_count:
                var pose: Transform3D = service._physical_car_pose(road,at.x+road.half_body_centres,1,side,i)
                var left := Passenger.platform_door_slots(pose,-1,deck).size()
                var right := Passenger.platform_door_slots(pose,1,deck).size()
                doors += maxi(left,right)
            checked += doors
        print("%s %s: %d public entries, %.3fm minimum street clearance, %d legacy door bays, %d R211T sides" %
            [id,dock_name,pins.size(),min_street,checked,trial_sides])
        expect(checked==60,"%s still has all 60 legacy door bays, both directions" % id)
        if id=="G22": expect(trial_sides==2,"Court Sq still supports the two preverified R211T berths")
    var low := minf(stops.G24,stops.G26)
    var high := maxf(stops.G24,stops.G26)
    var maximum_grade := 0.0
    var maximum_bend := 0.0
    var maximum_body_yaw := 0.0
    var maximum_body_pitch := 0.0
    for side in [-1,1]:
        var last: Vector3 = service._track_point(road,low,side)
        var last_dir := Vector3.ZERO
        var last_pose: Transform3D = service._pose(stock,low,1,side)
        for step in range(1,floori((high-low)/2.0)):
            var at := low+2*step
            var p: Vector3 = service._track_point(road,at,side)
            var delta := p-last
            var grade := absf(delta.y)/maxf(.001,Vector2(delta.x,delta.z).length())
            maximum_grade = maxf(maximum_grade,grade)
            var direction := delta.normalized()
            if last_dir.length_squared()>.95:
                maximum_bend = maxf(maximum_bend,rad_to_deg(direction.angle_to(last_dir)))
            var pose: Transform3D = service._pose(stock,at,1,side)
            var heading := -pose.basis.z
            var previous := -last_pose.basis.z
            var a := Vector2(heading.x,heading.z)
            var b := Vector2(previous.x,previous.z)
            maximum_body_yaw = maxf(maximum_body_yaw,absf(rad_to_deg(a.angle_to(b))))
            maximum_body_pitch = maxf(maximum_body_pitch,absf(rad_to_deg(atan2(heading.y,a.length())-atan2(previous.y,b.length()))))
            last = p
            last_dir = direction
            last_pose = pose
    var creek_pin: Vector3 = city.project(40.7388,-73.9554)
    var creek: Vector2 = service._closest_along(road,creek_pin)
    var creek_y: float = service._sample_center(road,creek.x).y
    expect(creek_y<-9.0,"modeled creek rail stays below the water")
    var source_gap := source_residual(city,service,road,low,high)
    expect(source_gap<.75,"interior running axis keeps the public pair center (%.2fm residual)" % source_gap)
    expect(service._rail_covers_interval(stock,low,high),"actual rails cover both 92.202m trains and the full stopping interval")
    expect(maximum_grade<.055,"running grade %.2f%% (limit 5.5%%)" % (maximum_grade*100.0))
    expect(maximum_bend<7.0,"rail heading changed %.2f degrees / 2m (limit 7)" % maximum_bend)
    expect(maximum_body_yaw<2.8,"body yaw changed %.2f degrees / 2m (limit 2.8)" % maximum_body_yaw)
    expect(maximum_body_pitch<1.6,"body pitch changed %.2f degrees / 2m (limit 1.6)" % maximum_body_pitch)
    print("G 21 St–Greenpoint: %.2f%% grade, %.2f°/2m rail direction, %.2f° yaw and %.2f° pitch/2m body, %.2fm interior plan residual; %d failures." %
        [maximum_grade*100.0,maximum_bend,maximum_body_yaw,maximum_body_pitch,source_gap,failures.size()])
    for failure in failures: print("FAIL ",failure)
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)


func source_residual(city: Node3D,service: RefCounted,road: RefCounted,lo: float,hi: float) -> float:
    var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/mta_crosstown_north.json"))
    if not payload is Dictionary: return INF
    var source := PackedVector2Array()
    for value: Array in payload.coordinates:
        var p: Vector3 = city.project(value[0],value[1])
        source.append(Vector2(p.x,p.z))
    var worst := 0.0
    for step in range(210,floori(hi-lo)-195,9):
        var center: Vector3 = service._sample_center(road,lo+step)
        var point := Vector2(center.x,center.z)
        var nearest := INF
        for i in range(1,source.size()):
            var sample := Geometry2D.get_closest_point_to_segment(point,source[i-1],source[i])
            nearest = minf(nearest,sample.distance_to(point))
        worst = maxf(worst,nearest)
    return worst
