extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const Feed := preload("res://scripts/manhattan/map_service_feed.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
    _run.call_deferred()


func _check(ok: bool, why: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",why)


func _project(lat: float, lon: float) -> Vector3:
    return Vector3(lon,0,lat)


func _level(_lat: float, _lon: float, _route: String) -> float:
    return -6.0


func _run() -> void:
    var line := {"id":"1","color":"#ee352e","paths":[[[0,0],[600,0],[1200,0]]],"turnback_stops":["A","C"]}
    var stops := [
        {"id":"A","name":"First","lat":78.0,"lon":0.0,"complex":"a","routes":["1"]},
        {"id":"B","name":"Middle","lat":600.0,"lon":0.0,"complex":"b","routes":["1"]},
        {"id":"C","name":"Last","lat":1122.0,"lon":0.0,"complex":"c","routes":["1"]},
    ]
    var local := Service.new()
    local.build([line],stops,_project,_level)
    if not local.has_method("next_arrivals"):
        _check(false,"network service does not expose arrivals")
        quit(1)
        return
    var north: Array = local.next_arrivals("B",3,[],1)
    var south: Array = local.next_arrivals("B",3,[],-1)
    _check(north.size()==1 and south.size()==1,"both directions serving same station")
    if north.is_empty() or south.is_empty():
        quit(1)
        return
    _check(north[0].destination=="Last" and south[0].destination=="First" and north[0].boards and south[0].boards,
        "directional destination names and normal boarding")
    _check(north[0].id==south[0].id and north[0].headway_seconds>30.0 and south[0].headway_seconds>30.0,
        "same vehicle rounds loop, each direction has actual recurrence")
    var due := float(north[0].seconds)
    local.advance(due+.002)
    var map_row := _map_train(local,north[0].id)
    var here: Array = local.next_arrivals("B",2,[],1)
    _check(map_row.get("station_id")=="B" and map_row.get("dwell",false) and map_row.get("direction")==1
        and not here.is_empty() and here[0].seconds==0.0 and float(here[0].departure_eta_seconds)>18.9,
        "predicted arrival exactly reaches the same runtime consist")
    var terminal_in: Dictionary = local.next_arrivals("C",1,[],1)[0]
    var terminal_out: Dictionary = local.next_arrivals("C",1,[],-1)[0]
    _check(terminal_in.id==terminal_out.id and not terminal_in.boards and terminal_out.boards and terminal_out.turnback
        and terminal_out.destination=="First" and terminal_in.destination_is_terminal,
        "terminating arrival and return departure use same train without false boarding")
    _check(absf(float(terminal_out.seconds)-float(terminal_in.seconds)-35.0)<.02,
        "reverse departure time includes inbound dwell and logical turn")
    local.advance(float(terminal_out.seconds)+.005)
    var outward := _map_train(local,terminal_out.id)
    var calls: Array = local.next_calls(terminal_out.id,3)
    _check(outward.get("station_id")=="C" and outward.get("direction")==-1
        and calls.size()>=2 and calls[0].station_id=="C" and calls[1].station_id=="B",
        "next calls follow same live ID past reversal")
    _check(local.next_calls("unknown",5).is_empty() and local.next_arrivals("unknown").is_empty()
        and local.next_arrivals("B",3,["Q"]).is_empty(),"unknown IDs and route mismatch do not invent arrivals")

    var clipped := Service.new()
    clipped.build([line],[stops[1]],_project,_level)
    var before := {}
    var prediction := {}
    for i in 1400:
        var rows := clipped.map_snapshot(false)
        if not rows.is_empty():
            before = rows[0]
        elif not before.is_empty():
            var next: Array = clipped.next_arrivals("B",1)
            if not next.is_empty(): prediction = next[0]
            break
        clipped.advance(.25)
    _check(not prediction.is_empty() and prediction.get("id")==before.get("id")
        and prediction.get("continues_off_map",false) and prediction.get("direction")==-int(before.get("direction",0)),
        "offstage reversal predicts only real modeled station, preserving train ID")
    if not prediction.is_empty():
        clipped.advance(float(prediction.seconds)+.005)
        var reentry := _map_train(clipped,prediction.id)
        _check(reentry.get("station_id")=="B" and reentry.get("direction")==prediction.direction,
            "no ETA drift across offstage layover")

    var guarded := Service.new()
    guarded.build([line],stops,_project,_level,Callable(),Callable(),Callable(),
        func(a: Vector3,_b: Vector3,_family: String) -> bool: return a.z<1000.0)
    _check(guarded.next_arrivals("C").is_empty() and not guarded.next_arrivals("B").is_empty(),
        "stations without a physical rail envelope do not have phantom local ETA rows")

    var overview := line.duplicate()
    overview.overview_only = true
    var viewed := Service.new()
    viewed.build([overview],stops,_project,_level)
    _check(not viewed.map_snapshot(false).is_empty() and viewed.next_arrivals("B").is_empty()
        and viewed.next_arrivals("B",4,[],0,true)[0].traffic_source=="overview_only",
        "map-only trains are absent from default platform board")
    var external := line.duplicate()
    external.traffic_source = "external_3d"
    var external_scene := Service.new()
    external_scene.build([external],stops,_project,_level)
    var platform: Array = external_scene.next_arrivals("B",2)
    _check(platform.size()==2 and platform[0].traffic_source=="external_3d" and platform[0].id==platform[0].train_id,
        "selected external playable service uses its physical ETA and stable ID")

    var network: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_network.json"))
    var manhattan := Service.new()
    manhattan.build(Feed.game_lines(Feed.geometry_lines(network.lines)),network.stations,Feed.project,_level)
    var boards := 0
    for stop: Dictionary in network.stations:
        var arrival_rows: Array = manhattan.next_arrivals(stop.id,8)
        if not arrival_rows.is_empty(): boards += 1
        var best := -INF
        for row in arrival_rows:
            _check(float(row.seconds)>=best and row.headway_seconds>0.0 and row.station_id==stop.id
                    and not row.destination_name.is_empty(),String(stop.id)+" ordered, named scheduled rows")
            best = row.seconds
    _check(boards==153,"all Manhattan station IDs have a schedule board")
    var overview_feed := Feed.make_service(Feed.read_city())
    var q_board: Array = overview_feed.next_arrivals("Q05",2,["Q"],0,true)
    _check(not q_board.is_empty() and q_board[0].traffic_source=="overview_only"
        and overview_feed.next_arrivals("Q05").is_empty(),
        "published Q05 call survives short source shape only in explicitly requested overview ETA")
    print("Station arrivals: %d Manhattan boards; %d checks, %d failures." % [boards,checks,failures])
    quit(1 if failures else 0)


func _map_train(service: RefCounted,id: String) -> Dictionary:
    for row: Dictionary in service.map_snapshot(false):
        if row.id==id: return row
    return {}
