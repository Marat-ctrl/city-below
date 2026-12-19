extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Street := preload("res://scripts/manhattan/street_builder.gd")
const IDS := ["G26","G28","G29","G30","G31","G32","G33"]
const DATA := "res://data/mta_crosstown_middle.json"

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
    var road
    for run_item in service._runs:
        if run_item.corridor.route=="G":
            road=run_item.corridor
            break
    if road==null:
        push_error("The public G road is absent")
        city.queue_free()
        quit(2)
        return
    expect(road.profile.id=="R62A","no live R211T activation")
    var trial := Service.Corridor.new()
    trial.route = "G"
    trial.points = road.points
    trial.metres = road.metres
    trial.track_rights = road.track_rights
    trial.track_widths = road.track_widths
    trial.hidden_spans = road.hidden_spans
    trial.set_stock("R211T")
    var positions := {}
    var doors := 0
    for id: String in IDS:
        var index: int = city.by_id[id]
        var frame: Transform3D = city.placements[index]
        var stop: Dictionary = city.stops[index]
        var public_pin: Vector3 = city.project(stop.lat,stop.lon)
        var mark: Vector2 = service._closest_along(road,frame.origin)
        positions[id] = mark.x
        expect(Vector2(frame.origin.x-public_pin.x,frame.origin.z-public_pin.z).length()<.02 and mark.y<.10,
            "%s keeps its existing centered station frame" % id)
        var public_entries: Array = Street.options(city,index)
        expect(not public_entries.is_empty(),"%s keeps at least one public entry" % id)
        for entry: Dictionary in public_entries:
            expect(city.street_level(index,entry)>frame.origin.y+2,"%s retains rail below public street" % id)
        var deck: Dictionary = city._preview_stock_deck(id)
        for side in [-1,1]:
            var local := frame.affine_inverse()*(service._track_point(road,mark.x,side) as Vector3)
            expect(absf(local.y)<.045 and absf(absf(local.x)-1.905)<.07,
                "%s legacy board level and lane spacing on side %d" % [id,side])
            for i in road.car_count:
                var pose: Transform3D = service._physical_car_pose(road,mark.x+road.half_body_centres,1,side,i)
                var n := maxi(Passenger.platform_door_slots(pose,-1,deck).size(),Passenger.platform_door_slots(pose,1,deck).size())
                expect(n==3,"%s kept legacy car %d doors on track %d (%d/3)" % [id,i+1,side,n])
                doors += n
    var sources: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
    for i in range(1,IDS.size()):
        var first: String = IDS[i-1]
        var last: String = IDS[i]
        var lo := minf(positions[first],positions[last])
        var hi := maxf(positions[first],positions[last])
        var label := first+"–"+last
        var peak := motion(service,road,trial,lo,hi)
        expect(service._rail_covers_interval(trial,lo,hi),label+" provides physical rails to both ends")
        expect(peak[0]<.055,label+" rail grade %.2f%%" % (peak[0]*100.0))
        expect(peak[1]<7.0,label+" rail direction step %.2f°/2m" % peak[1])
        expect(peak[2]<3.0,label+" body direction step %.2f°/2m" % peak[2])
        var fidelity := Vector2(INF,INF)
        if sources is Dictionary:
            fidelity = compare(city,service,road,lo,hi,sources.sections[i-1].coordinates)
        expect(fidelity.x<1.10,label+" max interior public midpoint error %.2fm" % fidelity.x)
        expect(fidelity.y<.23,label+" max interior public half-spacing error %.2fm" % fidelity.y)
        print("%s: %.2f%% grade, %.2f° rail and %.2f° body direction/2m, %.2f/%.2fm interior plan/half-spacing error" %
            [label,peak[0]*100,peak[1],peak[2],fidelity.x,fidelity.y])
    print("G Greenpoint–Bedford: %d legacy door bays, %d failures." % [doors,failures.size()])
    for failure in failures: print("FAIL ",failure)
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)

func motion(service: RefCounted,road: RefCounted,trial: RefCounted,lo: float,hi: float) -> Vector3:
    var values := Vector3.ZERO
    for side in [-1,1]:
        var prev: Vector3 = service._track_point(road,lo,side)
        var previous := Vector3.ZERO
        var previous_car: Vector3 = service._pose(trial,lo,1,side).basis.z
        for i in range(1,floori((hi-lo)/2)):
            var at := lo+i*2.0
            var point: Vector3 = service._track_point(road,at,side)
            var delta := point-prev
            var track := delta.normalized()
            var car: Vector3 = service._pose(trial,at,1,side).basis.z
            values.x = maxf(values.x,absf(delta.y)/maxf(.001,Vector2(delta.x,delta.z).length()))
            if previous.length_squared()>.99: values.y = maxf(values.y,rad_to_deg(track.angle_to(previous)))
            values.z = maxf(values.z,rad_to_deg(car.angle_to(previous_car)))
            prev = point
            previous = track
            previous_car = car
    return values

func compare(city: Node3D,service: RefCounted,road: RefCounted,lo: float,hi: float,survey_rows: Array) -> Vector2:
    var survey := PackedVector2Array()
    for row: Array in survey_rows:
        var v: Vector3 = city.project(row[0],row[1])
        survey.append(Vector2(v.x,v.z))
    var largest := Vector2.ZERO
    for step in range(226,floori(hi-lo)-226,10):
        var at := lo+step
        var center: Vector3 = service._sample_center(road,at)
        var xy := Vector2(center.x,center.z)
        var nearest := INF
        var width := 0.0
        for i in range(1,survey.size()):
            var tangent := survey[i]-survey[i-1]
            var t := clampf((xy-survey[i-1]).dot(tangent)/maxf(.001,tangent.length_squared()),0.0,1.0)
            var r := xy.distance_to(survey[i-1]+tangent*t)
            if r>=nearest: continue
            nearest = r
            width = lerpf(survey_rows[i-1][2],survey_rows[i][2],t)
        var a: Vector3 = service._track_point(road,at,-1)
        var b: Vector3 = service._track_point(road,at,1)
        var physical := a.distance_to(b)*.5
        largest.x = maxf(largest.x,nearest)
        largest.y = maxf(largest.y,absf(physical-width))
    return largest
