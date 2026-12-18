extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(label: String, condition: bool) -> void:
    print("PASS " if condition else "FAIL ",label)
    if not condition: failures += 1

func grade(a: Vector3,b: Vector3) -> float:
    return absf(a.y-b.y)/maxf(.001,Vector2(a.x-b.x,a.z-b.z).length())

func run() -> void:
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    var shape_by_route := {}
    for line: Dictionary in scene.lines: shape_by_route[line.id] = line.paths
    check("Line 1 has a refined alignment north of Rector",shape_by_route["1"][0].size()>145)
    check("Both Flushing services use the refined Hudson Yards curve",
        shape_by_route["7"][0].size()>150 and shape_by_route["7X"][0].size()>150)
    var quartz_worst := 0.0
    var traffic_hudson_worst := 0.0
    var traffic_sections := {}
    for run_variant in scene.traffic._runs:
        var corridor = run_variant.corridor
        if not String(corridor.route) in ["7","7X"]: continue
        if traffic_sections.has(corridor.route): continue
        traffic_sections[corridor.route] = true
        var points: PackedVector3Array = corridor.points
        for i in range(1,points.size()):
            var a := points[i-1]
            var b := points[i]
            if absf(a.x-12892.0)<35.0 and absf(a.z+5470.5)<35.0:
                quartz_worst = maxf(quartz_worst,grade(a,b))
            if maxf(a.x,b.x)<2100.0:
                traffic_hudson_worst = maxf(traffic_hudson_worst,grade(a,b))
    check("7 and 7X dispatch on both updated corridors",traffic_sections.size()==2)
    check("No height jump east of Junction Blvd (%.2f pct)" % (100*quartz_worst),quartz_worst<.06)
    check("Hudson Yards final traffic approach (%.2f pct)" % (100*traffic_hudson_worst),traffic_hudson_worst<.05)
    var rail_726: Vector3 = scene.placements[scene.by_id["726"]].origin
    var ground: float = scene.evidence.ground_by_station["726"]
    check("Hudson Yards preserves documented 125 ft platform depth",
        absf(ground-(rail_726.y+scene.PLATFORM_Y)-38.1)<.15)
    var rail_138: Vector3 = scene.placements[scene.by_id["138"]].origin
    var ground_138: float = scene.evidence.ground_by_station["138"]
    check("WTC Cortlandt preserves its 20 ft platform-depth anchor",
        absf(ground_138-(rail_138.y+scene.PLATFORM_Y)-6.096)<.15)
    var source_worst := 0.0
    var hudson_worst := 0.0
    for route: String in ["7","7X","FX"]:
        var points: PackedVector3Array = scene.track_mesh._sample_path(shape_by_route[route][0],route,scene.project,scene._rail_level)
        for i in range(1,points.size()):
            var g := grade(points[i-1],points[i])
            source_worst = maxf(source_worst,g)
            if route != "FX" and minf(points[i-1].x,points[i].x)<2200.0:
                hudson_worst = maxf(hudson_worst,g)
    check("7, 7 Express and F Express no longer have >40 percent source grades (%.2f pct)" % (100*source_worst),source_worst<.40)
    check("Hudson Yards approach modeled grade below 5 percent (%.2f pct)" % (100*hudson_worst),hudson_worst<.05)
    var worst_n := 0.0
    var notes: Array = shape_by_route["N"][1]
    for i: int in range(1,notes.size()-1):
        if float(notes[i][0])<40.718 or float(notes[i][0])>40.721: continue
        var pa: Vector3 = scene.project(notes[i-1][0],notes[i-1][1])
        var p: Vector3 = scene.project(notes[i][0],notes[i][1])
        var pb: Vector3 = scene.project(notes[i+1][0],notes[i+1][1])
        worst_n = maxf(worst_n,(p-pa).angle_to(pb-p))
    check("Night N path has no reversal around Canal St (%.1f degrees)" % rad_to_deg(worst_n),worst_n<deg_to_rad(80))
    quit(failures)
