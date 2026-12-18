extends SceneTree

const Map := preload("res://scripts/manhattan/borough_map.gd")
const Selector := preload("res://scripts/manhattan/network_selector.gd")
const HERE := Vector2(40.702, -74.0139)

var checks := 0
var failures := 0
var travel_calls := 0
var intended := -1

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
    expect(map._surface.entrances.size()==1,"source entry loaded")
    var entry: Variant = map._surface.entrances[0]
    expect(map._entry_model_label(entry).contains("без прохода"),"unbuilt source point is labeled")
    map.set_walkable_entrance_ids(["entry"])
    expect(map._entry_model_label(entry)=="Есть проход","built descent is distinguished from a source pin")
    map._map_entrance_picked(entry)
    map._use_entrance(entry)
    expect(travel_calls==0 and map.opened,"click and activation never call old world movement")
    expect(not map._entrance_travel_button.is_visible_in_tree(),"main map has no travel button")
    expect(map._minimap.chart.goal.is_equal_approx(entry.point),"selected entrance remains a waypoint")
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
    print("City wayfinding and heading: ",checks," checks, ",failures," failures.")
    map.queue_free()
    selector.queue_free()
    await process_frame
    quit(failures)

func stops() -> Array:
    return [{"id":"A","name":"South Ferry","routes":["1"],"lat":HERE.x,"lon":HERE.y,"complex":"A"},
        {"id":"B","name":"Rector St","routes":["1"],"lat":40.708,"lon":-74.013,"complex":"B"}]

func add_map(map: CanvasLayer) -> void:
    root.add_child(map)
    map.setup([{"id":"1","color":"#ee352e","paths":[[[HERE.x,HERE.y],[40.708,-74.013]]]}],
        stops(),func(): return HERE)
    map.set_wayfinding_only(true)
    map.set_entrance_travel(func(_entry): travel_calls+=1; return true)
    map.set_evidence([{"id":"entry","lat":40.708,"lon":-74.013,"stop_id":"B","complex":"B","name":"Rector exit","kind":"Stair"}],{})
