extends SceneTree

const Map := preload("res://scripts/manhattan/borough_map.gd")
const Selector := preload("res://scripts/manhattan/network_selector.gd")
const HERE := Vector2(40.702, -74.0139)

var checks := 0
var failures := 0
var travel_calls := 0
var intended := -1
var exit_travel_requests: Array[String] = []

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)

func run() -> void:
    root.size = Vector2i(1440,810)
    var map := Map.new()
    add_map(map)
    var selector := Selector.new()
    root.add_child(selector)
    selector.setup(stops(),func(index): intended=index,Callable(),Callable(),true)
    selector.set_current_station(0)
    selector._choose_row(1)
    expect(intended == 1 and selector.current_index == 0,"selector opens map target without changing occupied station")
    expect(not selector._back_to_demo.visible,"game does not offer a shortcut out of the main city scene")
    map.open_overview()
    expect(map.focus_station("B"),"station search focuses the requested point")
    expect(map.opened and map._surface.select_stop().id=="B","map shows selected station")
    expect(map._entrance_travel_button.disabled,"station selection alone cannot enable fast travel")
    expect(map._entrances.size() == 2, "both source points remain loaded as evidence")
    expect(map._surface.entrances.is_empty() and map._entrance_list.item_count == 0,
        "an unmodeled source point is absent from both map and entrance list")
    map.set_walkable_entrance_ids(["entry"])
    expect(map._surface.entrances.size() == 1 and map._entrance_list.item_count == 1,
        "only the walkable entrance appears")
    if map._surface.entrances.is_empty():
        quit(failures)
        return
    var entry: Variant = map._surface.entrances[0]
    expect(entry.row.id == "entry" and map._surface.nearest_entrances() == [entry],
        "the station evidence card lists only the playable entrance")
    for i in 3: await process_frame
    expect(map._surface.visible_entrances().size() == 1, "only one entrance is painted at map zoom")
    var unbuilt := Map.MapSurface.geo_to_map(Vector2(40.709, -74.013))
    click_map(map._surface, unbuilt)
    expect(map._surface.selected_entrance == null, "unmodeled source point cannot be clicked")
    click_map(map._surface, entry.point)
    expect(map._surface.selected_entrance == entry, "mouse click selects the playable entrance")
    expect(travel_calls==0 and map.opened,"click and activation never call old world movement")
    expect(map._entrance_travel_button.is_visible_in_tree() and not map._entrance_travel_button.disabled,
        "an explicit fast travel button becomes available for the selected public exit")
    expect(map._minimap.chart.goal.is_equal_approx(entry.point),"selected entrance remains a waypoint")
    map._entrance_list.item_activated.emit(0)
    map._entrance_list.item_clicked.emit(0,Vector2.ZERO,MOUSE_BUTTON_LEFT)
    map._surface.entrance_activated.emit(entry)
    expect(exit_travel_requests.is_empty(),"list and map activation never request fast travel")
    for i in 3: await process_frame
    click_at(map._entrance_travel_button.get_global_rect().get_center())
    expect(exit_travel_requests==["entry"] and travel_calls==0 and map.opened,
        "button sends only the selected ID and keeps the map open for the controller")
    expect(map._minimap.chart.goal.is_equal_approx(entry.point),"request leaves the walking waypoint intact")
    expect(map.has_method("set_fast_travel_status"),"map exposes runtime fast travel status")
    if map.has_method("set_fast_travel_status"):
        map.set_fast_travel_status("Перемещение недоступно: у выхода нет безопасной точки.")
        expect(map._entrance_travel_status.is_visible_in_tree() and "недоступно" in map._entrance_travel_status.text,
            "a runtime refusal is readable without closing the map")
    map._entrance_references.button_pressed = true
    expect(map._surface.entrances.size()==2,"MTA overlay exposes both official points on request")
    var shown_ref: Variant = map._surface.entrances.filter(func(dot): return dot.row.id=="unbuilt")[0]
    expect(shown_ref.row.not_modeled and "не смоделирован" in map._surface.entrance_caption(shown_ref),
        "the MTA reference is explicitly marked unmodeled")
    map._map_entrance_picked(shown_ref)
    map._entrance_travel_button.pressed.emit()
    expect(map._entrance_focus_button.disabled and map._entrance_travel_button.disabled
        and not map._minimap.chart.goal.is_finite() and travel_calls==0 and exit_travel_requests.size()==1,
        "reference-only point cannot guide or request fast travel")
    if map.has_method("set_fast_travel_status"):
        expect(not map._entrance_travel_status.is_visible_in_tree(),"changing selection clears the prior failure")
    map._entrance_references.button_pressed = false
    click_map(map._surface,entry.point)
    map.set_open(false)
    await process_frame
    var chart = map._minimap.chart
    var point: Vector2 = chart.map_center
    expect(chart.project(point).is_equal_approx(chart.size*.5),"player stays centered when rotating")
    chart.set_heading(PI*.5)
    var west: Vector2 = chart.project(point+Vector2.LEFT)
    var north: Vector2 = chart.project(point+Vector2.UP)
    expect(west.y < chart.size.y*.5 and absf(west.x-chart.size.x*.5)<.02,"facing west makes west map-up")
    expect(north.x > chart.size.x*.5 and absf(north.y-chart.size.y*.5)<.02,"north moves right when facing west")
    expect(is_equal_approx(chart.ink.rotation,chart.heading),"train/land transforms agree")
    var a: Vector2 = map._surface.project(entry.point)
    chart.set_heading(PI)
    expect(a.is_equal_approx(map._surface.project(entry.point)),"full map stays north-up")
    root.size = Vector2i(960,540)
    await process_frame
    expect(chart.project(chart.map_center).is_equal_approx(chart.size*.5),"minimap remains centered on resize")
    map.set_walkable_entrance_ids([])
    expect(not chart.goal.is_finite() and map._surface.selected_entrance == null,
        "a deleted playable entrance no longer remains a waypoint")
    expect(map._entrances.size() == 2, "playable filter never deletes source records")
    verify_reference_lifts(map)
    await verify_fast_travel_exits(map)
    print("City wayfinding and heading: ",checks," checks, ",failures," failures.")
    map.queue_free()
    selector.queue_free()
    await process_frame
    quit(failures)

func verify_reference_lifts(map: CanvasLayer) -> void:
    var shuttle := {"id":"row-kc9g~z2dt_4y8r","lat":40.7561022,"lon":-73.9864587,
        "stop_id":"902","complex":"611","name":"Times Sq-42 St","kind":"Elevator","accessible":true}
    var bryant := {"id":"row-x3iq~d3qq-wk9j","lat":40.7551429,"lon":-73.9841152,
        "stop_id":"D16","complex":"609","name":"42 St-Bryant Pk","kind":"Elevator","accessible":true}
    map.set_evidence([shuttle,bryant],{})
    map.set_open(true)
    map.set_walkable_entrance_ids([shuttle.id,bryant.id])
    expect(map._surface.entrances.size()==1,"reference lifts cannot become gameplay waypoints")
    map._entrance_references.button_pressed = true
    expect(map._surface.entrances.size()==2,"both archival lift points can be viewed")
    for dot in map._surface.entrances:
        if dot.row.id==shuttle.id: continue
        var caption: String = map._surface.entrance_caption(dot)
        expect(dot.row.get("not_modeled",false) and "не смоделирован" in caption and "ADA" not in caption,
            "a reference lift never receives a gameplay ADA badge")
        map._map_entrance_picked(dot)
        var details: String = map._entrance_description.text
        var comment := "к S ведёт лестница" if dot.row.id==shuttle.id else "строит"
        expect(comment in details,"lift details distinguish actual access from planned platform lifts")
        map._use_entrance(dot)
        expect(map._entrance_focus_button.disabled and map._entrance_travel_button.disabled
            and not map._minimap.chart.goal.is_finite() and travel_calls==0,
            "reference-only lift cannot guide or move the player")
    for source: Dictionary in [shuttle,bryant]:
        expect(source.accessible and not source.has("not_modeled"),"map does not mutate archive facts")

func verify_fast_travel_exits(map: CanvasLayer) -> void:
    map.set_evidence([
        {"id":"out","lat":40.7088,"lon":-74.013,"stop_id":"B","complex":"B","name":"Exit only",
            "kind":"Stair","entry_allowed":false,"exit_allowed":true},
        {"id":"in","lat":40.709,"lon":-74.013,"stop_id":"B","complex":"B","name":"Entrance only",
            "kind":"Stair","entry_allowed":true,"exit_allowed":false},
    ],{})
    map.set_walkable_entrance_ids(["in","out"])
    map.set_open(true)
    var exit_only: Variant = map._surface.entrances.filter(func(dot): return dot.row.id=="out")[0]
    var entrance_only: Variant = map._surface.entrances.filter(func(dot): return dot.row.id=="in")[0]
    for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
        root.size = resolution
        map._map_entrance_picked(exit_only)
        for i in 3: await process_frame
        var button: Button = map._entrance_travel_button
        expect(button.is_visible_in_tree() and map._entrance_dock.get_global_rect().encloses(button.get_global_rect()),
            "exit action remains inside the list pane at %s" % resolution)
        expect(not button.disabled,"an exit-only public stair is a valid destination")
    map._entrance_travel_button.pressed.emit()
    expect(exit_travel_requests==["entry","out"],"exit-only point sends its exact official ID")
    map.set_open(false)
    map._entrance_travel_button.pressed.emit()
    expect(exit_travel_requests==["entry","out"],"a closed map cannot request a stale exit")
    map.set_open(true)
    map._map_entrance_picked(entrance_only)
    map._entrance_travel_button.pressed.emit()
    expect(map._entrance_travel_button.disabled and exit_travel_requests==["entry","out"],
        "an entrance-only point keeps its waypoint but cannot be used as an exit")
    expect(map._minimap.chart.goal.is_equal_approx(entrance_only.point),"entrance-only remains available to walk toward")
    map.set_walkable_entrance_ids(["in"])
    map._map_entrance_picked(exit_only)
    map._entrance_travel_button.pressed.emit()
    expect(map._entrance_travel_button.disabled and exit_travel_requests==["entry","out"],
        "a destination removed from the verified allowlist cannot be requested")


func click_map(surface: Control, point: Vector2) -> void:
    click_at(surface.get_global_transform() * surface.project(point))

func click_at(at: Vector2) -> void:
    var motion := InputEventMouseMotion.new()
    motion.position = at
    motion.global_position = at
    root.push_input(motion, true)
    for pressed: bool in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.position = at
        event.global_position = at
        event.pressed = pressed
        root.push_input(event, true)

func stops() -> Array:
    return [{"id":"A","name":"South Ferry","routes":["1"],"lat":HERE.x,"lon":HERE.y,"complex":"A"},
        {"id":"B","name":"Rector St","routes":["1"],"lat":40.708,"lon":-74.013,"complex":"B"}]

func add_map(map: CanvasLayer) -> void:
    root.add_child(map)
    map.setup([{"id":"1","color":"#ee352e","paths":[[[HERE.x,HERE.y],[40.708,-74.013]]]}],
        stops(),func(): return HERE)
    map.set_wayfinding_only(true)
    if map.has_signal("exit_fast_travel_requested"):
        map.connect("exit_fast_travel_requested",func(id: String): exit_travel_requests.append(id))
    map.set_entrance_travel(func(_entry): travel_calls+=1; return true)
    map.set_evidence([
        {"id":"entry","lat":40.7085,"lon":-74.013,"stop_id":"B","complex":"B","name":"Rector exit","kind":"Stair","entry_allowed":true,"exit_allowed":true},
        {"id":"unbuilt","lat":40.709,"lon":-74.013,"stop_id":"B","complex":"B","name":"Unmodeled exit","kind":"Stair"},
    ],{})
