extends SceneTree

const SCENE := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Original := preload("res://scripts/manhattan/authored_line_one.gd")
const RECORDS := 499
const Station := preload("res://scripts/manhattan/station_kit.gd")
const Flatbush := preload("res://scripts/manhattan/flatbush_tracks.gd")
const Flushing := preload("res://scripts/manhattan/flushing_tracks.gd")
const QueensBoulevard := preload("res://scripts/manhattan/queens_boulevard_tracks.gd")

var checks := 0
var failed := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks+=1
    if not ok:
        failed+=1
        print("FAIL ",label)


func run() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var tram = scene.traffic
    expect(tram.CAR_COUNT == 10,"the city uses one fixed ten-car consist size across all route variants")
    expect(scene.stops.size() == RECORDS,"all five boroughs plus Staten Island Railway")
    var deck := {}
    for i in scene.stops.size():
        var station: Dictionary = scene.stops[i]
        var id := String(station.id)
        var frame: Transform3D = scene.placements[i]
        if scene.citywide_mode and Original.supports(id):
            var model := Original.new()
            scene.add_child(model)
            model.transform=frame
            model.build(station)
            deck[id]=model.boarding_geometry()
            continue
        var finish: Dictionary = scene._finish(station)
        var has_special_deck := bool(finish.get("brighton_tracks",false)) \
            or bool(finish.get("fourth_tracks",false)) or bool(finish.get("culver_tracks",false)) \
            or bool(finish.get("pelham_tracks",false)) or id in Flatbush.IRT_STOPS+Flatbush.BRIGHTON_STOPS+QueensBoulevard.STOPS+Flushing.STOPS
        if has_special_deck or id=="D43":
            var model: Node3D = scene._build_station_model(i,scene)
            deck[id]=model.boarding_geometry()
            model.free()
            continue
        var form := "side" if station.environment != "tunnel" else String(finish.form)
        if form=="island" and float(finish.through_offset)<3.4: form="side"
        var numbered := String(station.preview_route) in ["1","2","3","4","5","6","6X","7","7X","GS"]
        var length := clampf(float(finish.get("platform_m",166.0 if numbered else 182.0)),145.0,187.0)
        var edge := float(finish.through_offset)-1.43 if form=="island" else 3.335
        # Conservatively include the stair wells even for unopened connections.
        var z := -36.0 if form=="side" else Station.passage_z(id)
        var wells: Array[Rect2] = []
        for x: float in ([0.0] if form=="island" else [-5.28,5.28]):
            wells.append(Rect2(x-Station.WELL_HALF-.08,z-Station.HALL_HALF-.1,
                2*Station.WELL_HALF+.16,Station.RUN+2*Station.HALL_HALF+.1))
        deck[id]={"frame":frame,"form":form,"edge":edge,"outer":6.63,"half_length":length*.5,
            "stair_bounds":wells}
    var keys := {}
    var reach := {}
    var boarded := {}
    var lines := {}
    var count := 0
    var unrunnable := []
    var failures := []
    var all_cars := 0
    var physical := 0
    var planned := 0
    for run_item in tram._runs:
        var corridor = run_item.corridor
        for leg: Dictionary in run_item.legs:
            if leg.kind != tram.Leg.DWELL: continue
            var id := String(leg.station_id)
            if not deck.has(id): continue
            var dir := int(leg.direction)
            var key := "%s/%d/%s/%d/%s" % [corridor.route,corridor.index,id,dir,leg.call_kind]
            if keys.has(key): continue
            keys[key]=true
            planned+=1
            var dist := float(leg.distance)
            if not tram._rail_covers(corridor,dist-dir*tram.HALF_BODY_CENTRES):
                unrunnable.append(key)
                continue
            physical+=1
            var doors := 0
            var entered := false
            var cars := 0
            var platform: Dictionary = deck[id]
            for i in tram.CAR_COUNT:
                var pose: Transform3D = tram._physical_car_pose(corridor,dist,dir,dir,i)
                var left := Passenger.platform_door_slots(pose,-1,platform)
                var right := Passenger.platform_door_slots(pose,1,platform)
                var n := maxi(left.size(),right.size())
                if n>0: cars+=1
                doors+=n
                if n==0 or entered or tram._exit_only(leg.call_kind): continue
                var side := -1 if left.size() >= right.size() else 1
                var slots := left if side == -1 else right
                for z in slots:
                    var feet := Passenger.doorway_landing(pose,side,z,platform)
                    var car := {"id":run_item.id,"route":corridor.route,"pose":pose,"side":side,
                        "slots":slots,"car_index":i,"opening":1.0,"boards":true}
                    var rider := Passenger.new()
                    var choice := rider.walking_entry([car],platform,feet,-pose.basis.x*side*.35)
                    if choice.is_empty(): continue
                    rider.begin_boarding(choice)
                    for frame_index in 30:
                        feet = rider.advance_threshold(feet,pose,1.0/30.0)
                        if not rider.transitioning(): break
                    if rider.transitioning() or not rider.is_aboard(): continue
                    boarded[id] = true
                    lines[corridor.route] = true
                    entered = true
                    count+=1
                    break
            if not entered and not tram._exit_only(leg.call_kind): failures.append("walk "+key)
            if cars==tram.CAR_COUNT: all_cars+=1
            if doors>0: reach[id]=true
            if doors==0: failures.append(key)
    var missed := []
    for id in deck:
        if not reach.has(id): missed.append("%s %s" % [id,scene.stops[scene.by_id[id]].name])
    print("Walk-in calls ",count,", stations ",boarded.size(),", lines ",lines.keys())
    expect(boarded.size()==RECORDS,"at least one walk-in call per platform record")
    for line in scene.lines:
        expect(lines.has(line.id),"walk-in service on "+str(line.id))
    expect(planned >= 2300,"published modeled shape / direction / station combinations retained")
    expect(unrunnable.is_empty(),"every modeled call has rail underneath the whole consist: "+str(unrunnable))
    expect(failures.is_empty(),"each modeled arrival or departure exposes a real usable door: "+str(failures))
    expect(missed.is_empty() and reach.size() == RECORDS,"every modeled station has an accessible service: "+str(missed))
    expect(all_cars > 2000 and all_cars < physical,
        "usual platforms accommodate all ten cars; shorter or limited-edge locations keep some doors closed")
    print("Ten-car city coverage: %d stations, %d/%d calls with rail and doors, all cars usable at %d. %d checks, %d failures." %
        [reach.size(),physical-failures.size(),planned,all_cars,checks,failed])
    scene.queue_free()
    await process_frame
    await process_frame
    quit(failed)
