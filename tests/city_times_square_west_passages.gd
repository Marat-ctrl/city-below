extends "res://tests/city_times_square_transfer_walk.gd"

const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const IRT := "127"
const LINKS := {
    "A27": {"profile":"west_mezzanine", "limit":350.0, "drop":4.0, "grade":.095},
    "902": {"profile":"shuttle_concourse", "limit":190.0, "drop":6.8, "grade":.42},
}

var checks := 0


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func run() -> void:
    var city = preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    for id: String in LINKS:
        var spec: Dictionary = LINKS[id]
        for from: String in [IRT,id]:
            var to := id if from==IRT else IRT
            await check_link(city,from,to,spec)
    print("Times Square west and Shuttle passages: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)


func check_link(city: Node3D, from: String, to: String, spec: Dictionary) -> void:
    var i: int = city.by_id[from]
    var j: int = city.by_id[to]
    var label := from+" to "+to
    var selected_at := Time.get_ticks_msec()
    city.select_station(i)
    print("Station selection ",label,": ",Time.get_ticks_msec()-selected_at," ms")
    var portal: Node3D = city._transfer_portal_for(i,j)
    var out: Vector3 = portal.approach_direction()
    var other: Node3D = city._transfer_portal_for(j,i)
    var key := Vector2i(i,j)
    var path: PackedVector3Array = city._world_transfer_paths.get(key,PackedVector3Array())
    expect(path.size()>=4,label+" has a planned passage")
    if path.size()<4: return
    expect(path[0].distance_to(portal.global_position)<.02 and path[-1].distance_to(other.global_position)<.02,
        label+" joins the live station mouths")
    city.body.global_position = portal.trigger_point()+Vector3.UP*.025
    city.body.velocity = Vector3.ZERO
    var feet: Vector3 = city.body.global_position
    var started: bool = city.start_transfer(j)
    expect(started and city.body.global_position==feet,label+" opens in place")
    if not started: return
    var passage: Node3D = city.active_passage
    expect(passage.get_meta("level_variant","")==spec.profile and passage.get_meta("approximate_geometry",false),
        label+" identifies the modeled concourse")
    var route: PackedVector3Array = passage.walk_points()
    if city._world_passage_reversed: route.reverse()
    var run := 0.0
    var lowest := INF
    var steepest := 0.0
    var blocked := 0
    for k in range(1,route.size()):
        var a := route[k-1]
        var b := route[k]
        var horizontal := Vector2(a.x-b.x,a.z-b.z).length()
        run += horizontal
        lowest = minf(lowest,minf(a.y,b.y))
        if horizontal>.01: steepest = maxf(steepest,absf(a.y-b.y)/horizontal)
        var divisions := maxi(1,ceili(horizontal/.75))
        for step in divisions:
            if Passage.blocked_by_rails(a.lerp(b,float(step)/divisions),city.track_mesh): blocked += 1
    expect(run<float(spec.limit),"%s stays within complex: %.2f game metres" % [label,run])
    expect(lowest>=minf(path[0].y,path[-1].y)-float(spec.drop),label+" does not drop into the deep bypass")
    expect(steepest<=float(spec.grade),"%s grade %.3f" % [label,steepest])
    expect(blocked==0,"%s has no running-train envelope intersections (%d samples)" % [label,blocked])
    route.insert(0,path[0]-out*.70)
    route.append(path[-1]-other.approach_direction()*.70)
    await physics_frame
    await physics_frame
    expect(walk(city,route,label) and city.current_index==j and not is_instance_valid(city.active_passage),
        label+" walks across both seams with the player capsule")
    print("%s: %.2f game metres, lowest %.2f, max grade %.3f, %d rail envelope hits." % [label,run,lowest,steepest,blocked])
