extends SceneTree

const Jump := preload("res://scripts/manhattan/entrance_jump.gd")
const ENTRANCES := "res://data/manhattan_public_entrances.json"
const NETWORK := "res://data/manhattan_network.json"

var checks := 0
var failures := 0


func _initialize() -> void:
    _run.call_deferred()


func _check(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",description)


func _project(lat: float, lon: float) -> Vector3:
    return Vector3((lon+74.01419)*111320.0*cos(deg_to_rad(40.70078)),0.0,-(lat-40.70078)*111047.0)


func _run() -> void:
    var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(ENTRANCES)).entries
    var stops: Array = JSON.parse_string(FileAccess.get_file_as_string(NETWORK)).stations
    var by_id := _index(stops)
    var exact := 0
    var fallback := 0
    var exit_only := 0
    var hits := {}
    for official: Dictionary in entries:
        var click := {"id":official.id,"complex":official.complex,"stop_id":official.stop_id,
            "lat":official.lat,"lon":official.lon}
        var destination := Jump.resolve(click,entries,stops,by_id,_project)
        var label := String(official.id)
        _check(not destination.is_empty(),label+" resolves")
        if destination.is_empty(): continue
        hits[label] = true
        var i := int(destination.index)
        _check(i >= 0 and i < stops.size(),label+" valid station index")
        if i<0 or i>=stops.size(): continue
        _check(stops[i].complex==official.complex and stops[i].id==destination.stop_id,label+" correct complex")
        var point: Vector3 = destination.position
        _check(point==_project(official.lat,official.lon),label+" exact X/Z")
        _check(destination.entry==official,label+" canonical metadata")
        if official.stop_id in by_id and stops[by_id[official.stop_id]].complex==official.complex:
            exact += 1
            _check(destination.match=="exact_stop" and destination.stop_id==official.stop_id,label+" exact stop wins")
        else:
            fallback += 1
            var candidate := INF
            for stop: Dictionary in stops:
                if stop.complex==official.complex:
                    candidate=minf(candidate,point.distance_squared_to(_project(stop.lat,stop.lon)))
            _check(destination.match=="complex_nearest" and
                point.distance_squared_to(_project(stops[i].lat,stops[i].lon)) <= candidate+.0001,
                label+" nearest fallback")
        if String(official.name).ends_with(" (exit only)"): exit_only += 1
    _check(hits.size()==868 and exact==856 and fallback==12 and exit_only==28,"all source rows retained, including exit only")
    var row: Dictionary = entries[0].duplicate(true)
    var resolved := Jump.resolve(row,entries,stops,by_id,_project)
    resolved.entry.lon += .001
    _check(entries[0].lon==row.lon and not Jump.resolve(row,entries,stops,by_id,_project).is_empty(),
        "returned metadata cannot change the official entrance")
    var spoof := row.duplicate(true)
    spoof.id = "row-not-a-real-entrance"
    _check(Jump.resolve(spoof,entries,stops,by_id,_project).is_empty(),"unknown ID cannot be inferred from coordinates")
    var drift := row.duplicate(true)
    drift.lat += .0000001
    _check(Jump.resolve(drift,entries,stops,by_id,_project).is_empty(),"same entrance ID rejects changed GPS")
    var wrong_complex := row.duplicate(true)
    wrong_complex.complex = "wrong"
    _check(Jump.resolve(wrong_complex,entries,stops,by_id,_project).is_empty(),"same ID rejects changed complex")
    var wrong_stop := row.duplicate(true)
    wrong_stop.stop_id = "142"
    _check(Jump.resolve(wrong_stop,entries,stops,by_id,_project).is_empty(),"same ID rejects changed stop")
    var coordinate := row.duplicate(true)
    coordinate.lon = NAN
    _check(Jump.resolve(coordinate,entries,stops,by_id,_project).is_empty(),"NaN coordinate rejected")
    _check(Jump.resolve(row,[row,row],stops,by_id,_project).is_empty(),"duplicate canonical ID ambiguous")
    var tie_row := {"id":"tie","complex":"1","stop_id":"","lat":0.0,"lon":0.0}
    var tie_stops := [{"id":"B","complex":"1","lat":0.0,"lon":10.0},
        {"id":"A","complex":"1","lat":0.0,"lon":-10.0},
        {"id":"0","complex":"2","lat":0.0,"lon":0.0}]
    var linear := func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat)
    var tie := Jump.resolve(tie_row,[tie_row],tie_stops,_index(tie_stops),linear)
    tie_stops.reverse()
    var reverse := Jump.resolve(tie_row,[tie_row],tie_stops,_index(tie_stops),linear)
    _check(tie.get("stop_id")=="A" and reverse.get("stop_id")=="A","tie is independent of source iteration order")
    var no_members := [{"id":"a","complex":"2","lat":0.0,"lon":0.0}]
    _check(Jump.resolve(tie_row,[tie_row],no_members,_index(no_members),linear).is_empty(),
        "an entrance cannot jump to a nearby different complex")
    print("Entrance jump: %d official entrances, %d exact, %d complex matches, %d exit-only; %d checks, %d failures." %
        [hits.size(),exact,fallback,exit_only,checks,failures])
    quit(1 if failures else 0)


func _index(stops: Array) -> Dictionary:
    var index := {}
    for i in stops.size():
        index[stops[i].id] = i
    return index
