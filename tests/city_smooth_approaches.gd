extends SceneTree

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)


func nearest_grade(points: PackedVector3Array, center: Vector2, radius: float) -> float:
    var worst := 0.0
    var segments := 0
    for i in range(1,points.size()):
        var midpoint := points[i].lerp(points[i-1],.5)
        if Vector2(midpoint.x,midpoint.z).distance_to(center) > radius: continue
        var change := points[i]-points[i-1]
        var run := Vector2(change.x,change.z).length()
        if run < .05: continue
        worst = maxf(worst,absf(change.y)/run)
        segments += 1
    return worst if segments >= 4 else INF


func run() -> void:
    var city = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var by_shape := {}
    for run_item in city.traffic._runs:
        var c = run_item.corridor
        by_shape["%s:%d" % [c.route,c.index]] = c
    for sample: Array in [
        ["F:0", Vector2(3144.3,4994.7), 390.0, .055, "Prospect Park F local approach"],
        ["F:1", Vector2(3144.3,4994.7), 390.0, .055, "Prospect Park opposite F local"],
        ["G:0", Vector2(3144.3,4994.7), 390.0, .055, "Prospect Park G local approach"],
        ["Z:0", Vector2(8269.0,1622.0), 150.0, .080, "Chauncey to Gates via Halsey express grade"],
        ["6X:0",Vector2(12431.7,-14541.1),54.0,.13,"Parkchester express approach"],
    ]:
        var c = by_shape.get(sample[0])
        var grade := nearest_grade(c.points,sample[1],sample[2]) if c != null else INF
        expect(grade <= float(sample[3]), "%s: %.2f%% (limit %.1f%%)" % [sample[4],grade*100.0,sample[3]*100.0])
        if is_finite(grade): print("%s: %.2f%% max measured profile" % [sample[4],grade*100.0])
    for key in ["F:0","F:1","G:0"]:
        var c = by_shape[key]
        for id in ["F25","F26"]:
            var frame: Transform3D = city.placements[city.by_id[id]]
            var near: Vector2 = city.traffic._closest_along(c,frame.origin)
            var landing: Vector3 = city.traffic._sample_center(c,near.x)
            expect(frame.origin.distance_to(landing)<.05,"%s station %s remains exactly aligned to its existing deck" % [key,id])
    var halsey: Transform3D = city.placements[city.by_id["J29"]]
    for key in ["J:0","Z:0"]:
        var c = by_shape[key]
        var near: Vector2 = city.traffic._closest_along(c,halsey.origin)
        var rail: Vector3 = city.traffic._sample_center(c,near.x)
        expect(absf(rail.y-halsey.origin.y)<.12,"%s follows the modeled Halsey railbed even when the service skips the stop" % key)
    print("City approach continuity: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
