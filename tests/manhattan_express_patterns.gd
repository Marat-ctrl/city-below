extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var scene = (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    var called := {}
    for minute in 1100:
        for record: Dictionary in scene.traffic.map_snapshot(false):
            if record["dwell"] and not str(record["station_id"]).is_empty():
                if not called.has(record["route"]): called[record["route"]] = {}
                called[record["route"]][record["station_id"]] = true
        scene.traffic.advance(5.0)
    for route: String in ["R","N"]:
        var stations: Dictionary = called.get(route,{})
        expect(not stations.is_empty() and not stations.has("Q03") and not stations.has("Q04") and not stations.has("Q05"),
            route+" does not run through Q's Second Avenue branch")
    var f: Dictionary = called.get("F",{})
    expect(f.has("F11") and f.has("B06"),"F regular 53 St and overnight 63 St paths both run")
    expect(called.get("7X",{}).size() == 4,"Queens express retains its four Manhattan stops")
    expect(called.get("GS",{}).has("901") and called.get("GS",{}).has("902"),"42 St Shuttle calls at both stations")
    expect(called.get("A",{}).size() < 22,"daytime 8 Av A runs express, not the combined overnight union")
    expect(called.get("4",{}).size() == 9,"daytime Lexington 4 keeps nine Manhattan stops")
    print("Selected express/local/shuttle patterns: %d checks, %d failures." % [checks,failures])
    quit(failures)
