extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")

var failures := PackedStringArray()

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
    if not ok: failures.append(label)

func run() -> void:
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var corridors := {}
    for trip in service._runs:
        var c = trip.corridor
        if c.route in ["1","2","3","A","B","C","D"]:
            corridors["%s/%d" % [c.route,c.index]] = c
    var first: Vector3 = city.placements[city.by_id["120"]].origin
    var local_stop: Vector3 = city.placements[city.by_id["119"]].origin
    var end_frame: Transform3D = city.placements[city.by_id["227"]]
    var end := end_frame.origin
    var deck_119: Node3D = city._build_station_model(city.by_id["119"],city)
    var deck: Dictionary = deck_119.boarding_geometry()
    var branch_count := 0
    var measurements := PackedStringArray()
    for label: String in corridors:
        var c = corridors[label]
        if c.route not in ["2","3"]: continue
        branch_count += 1
        var a: Vector2 = service._closest_along(c,first)
        var b: Vector2 = service._closest_along(c,end)
        var at: Vector2 = service._closest_along(c,local_stop)
        var position: Vector3 = service._sample_center(c,at.x)
        var offset := Vector2(position.x-local_stop.x,position.z-local_stop.z).length()
        check(offset>=18.0 and offset<=30.0,"%s: W103 public pair midpoint offset %.2f m" % [label,offset])
        check(position.y<local_stop.y-5.0,"%s: W103 branch is below the local platform" % label)
        check(a.y<.10 and b.y<.10,"%s: existing express boarding axes retained at 96 St and Central Park North" % label)
        var low := minf(a.x,b.x)
        var high := maxf(a.x,b.x)
        var blocked := 0
        for span: Vector2 in c.hidden_spans:
            if span.y>low and span.x<high: blocked+=1
        check(blocked==0,"%s: %d hidden spans between shared stations" % [label,blocked])
        var shape := sample(service,c,low,high,deck)
        var shared_gap := shared_pair(service,c,corridors["2/0"],a.x,b.x,first,end)
        check(shared_gap<.18,"%s: shares the physical Line 2 running pair (%.3fm maximum)" % [label,shared_gap])
        for station_end in [-76.0,76.0]:
            var deck_axis := end_frame*Vector3(0,0,station_end)
            var aligned: Vector2 = service._closest_along(c,deck_axis,b.x)
            var rail: Vector3 = service._sample_center(c,aligned.x)
            check(aligned.y<.0036 and absf(rail.y-end.y)<.15,
                "%s: existing Central Park North dock line/level at %.0fm (%.3fm/%.3fm)" %
                [label,station_end,sqrt(aligned.y),rail.y-end.y])
        var broadway := crossing(service,c,corridors["1/0"],city.project(40.7982,-73.96925))
        var eighth := crossing(service,c,corridors["A/0"],city.project(40.7968,-73.96113))
        var sixth := crossing(service,c,corridors["D/0"],city.project(40.7968,-73.96113))
        for road in [["Broadway local",broadway],["8 Av",eighth],["6 Av",sixth]]:
            check(road[1].x<6.0 and road[1].y>5.0,"%s: %s grade separation %.2fm laterally / %.2fm vertically" %
                [label,road[0],road[1].x,road[1].y])
        check(shape.grade<.060,"%s: branch grade %.2f%%" % [label,shape.grade*100.0])
        check(shape.bend<8.0,"%s: branch heading changed %.2f degrees / 2m at %.2f m of %.2f m (%s)" %
            [label,shape.bend,shape.bend_at,high-low,shape.bend_point])
        check(shape.deck_cuts==0,"%s: %d rail-lane samples within W103 platform height/width" %
            [label,shape.deck_cuts])
        measurements.append("%s: %.2f m lateral, %.2f m lower, %.2f%% grade, %.2f deg/2m, crossing gaps %.2f/%.2f/%.2f m" %
            [label,offset,local_stop.y-position.y,shape.grade*100.0,shape.bend,broadway.y,eighth.y,sixth.y])
    check(branch_count==3,"all three 2/3 geometries represented")
    check(corridors["1/0"].hidden_spans.is_empty(),"Line 1 still has continuous rail")
    for line in measurements: print(line)
    for failure in failures: print("FAIL ",failure)
    print("Lenox branch: %d approaches, %d failures." % [branch_count,failures.size()])
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)

func sample(service,c,lo: float,hi: float,deck: Dictionary) -> Dictionary:
    var at := lo+2.0
    var previous: Vector3 = service._sample_center(c,lo)
    var last_heading := Vector3.ZERO
    var bend := 0.0
    var bend_at := 0.0
    var bend_point := Vector3.ZERO
    var grade := 0.0
    var cuts := 0
    while at<hi:
        var p: Vector3 = service._sample_center(c,at)
        var delta := p-previous
        var run := Vector2(delta.x,delta.z).length()
        if run>.05:
            grade = maxf(grade,absf(delta.y)/run)
            var heading := delta.normalized()
            if last_heading.length_squared()>.99:
                var turn := rad_to_deg(last_heading.angle_to(heading))
                if turn>bend:
                    bend=turn
                    bend_at=at-lo
                    bend_point=p
            last_heading=heading
        for side in [-1,1]:
            var rail: Vector3 = service._track_point(c,at,side)
            var local := Passenger.platform_coordinates(rail,deck)
            if local.y>-.6 and local.y<1.6 and Passenger._over_platform(local,deck,0.0): cuts+=1
        previous = p
        at += 2.0
    return {"grade":grade,"bend":bend,"bend_at":bend_at,"bend_point":bend_point,"deck_cuts":cuts}


func crossing(service,branch,upper,pin: Vector3) -> Vector2:
    var branch_near: Vector2 = service._closest_along(branch,pin)
    var upper_near: Vector2 = service._closest_along(upper,pin)
    var lateral := INF
    var vertical := INF
    for step in range(-95,96,2):
        var below: Vector3 = service._sample_center(branch,branch_near.x+step)
        var closest: Vector2 = service._closest_along(upper,below,upper_near.x)
        lateral = minf(lateral,sqrt(closest.y))
        if closest.y<36.0:
            var above: Vector3 = service._sample_center(upper,closest.x)
            vertical = minf(vertical,above.y-below.y)
    return Vector2(lateral,vertical if is_finite(vertical) else -INF)


func shared_pair(service,branch,reference,first: float,last: float,south: Vector3,north: Vector3) -> float:
    var a: Vector2 = service._closest_along(reference,south)
    var b: Vector2 = service._closest_along(reference,north)
    var order := 1.0 if (last-first)*(b.x-a.x)>0.0 else -1.0
    var gap := 0.0
    for step in range(0,51):
        var t := float(step)/50.0
        var distance := lerpf(first,last,t)
        var point: Vector3 = service._sample_center(branch,distance)
        var match_on_line: Vector2 = service._closest_along(reference,point,lerpf(a.x,b.x,t))
        for side in [-1,1]:
            var sample_rail: Vector3 = service._track_point(branch,distance,side)
            var actual: Vector3 = service._track_point(reference,match_on_line.x,order*side)
            gap = maxf(gap,sample_rail.distance_to(actual))
    return gap
