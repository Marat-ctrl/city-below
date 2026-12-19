extends SceneTree

const Traffic := preload("res://scripts/manhattan/network_service.gd")
const ROLLING := "F:departing"
const PARKED := "G:stopped"

var checks := 0
var failures := 0


func _initialize() -> void: _run.call_deferred()


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)


func _run_on_same_road(route: String, stock: String, train_id: String) -> Traffic.Run:
    var road := Traffic.Corridor.new()
    road.route = route
    road.index = 0
    road.color = "ffffff"
    road.traffic_source = "manhattan_3d"
    road.set_stock(stock)
    road.points = PackedVector3Array([Vector3.ZERO,Vector3(0,0,1200)])
    road.metres = PackedFloat64Array([0.0,1200.0])
    road.track_rights = PackedVector3Array([Vector3.LEFT,Vector3.LEFT])
    road.track_widths = PackedFloat32Array([3.81,3.81])
    var run := Traffic.Run.new()
    run.id = train_id
    run.corridor = road
    return run


func _head(service: RefCounted, run: Traffic.Run, centre: float, dwell: bool) -> Dictionary:
    var direction := 1 if dwell else -1
    var foremost := centre+direction*run.corridor.half_body_centres
    return {"run":run,"distance":foremost,"direction":direction,"track_side":1.0,
        "station_id":"test" if dwell else "","destination_id":"test",
        "call_kind":"arrival" if dwell else "","dwell":dwell,"turnaround":false,
        "departs_in":12.0 if dwell else 0.0,"dwell_elapsed":2.0 if dwell else 0.0,
        "speed":0.0 if dwell else 3.2,"rail_visible":true,"station_priority":true,
        "pose":service._pose(run.corridor,foremost,direction,1.0)}


func _visible(service: RefCounted, previous: Array = []) -> Array:
    var rows: Array[Dictionary] = service.sample_near(Vector3(-3.0,1.1,503),420.0,4.8,["F","G"],previous)
    return rows.map(func(row: Dictionary) -> String: return row.id)


func _run() -> void:
    var service := Traffic.new()
    var departing := _run_on_same_road("F","R160B",ROLLING)
    var stopped := _run_on_same_road("G","R211T",PARKED)
    var still := _head(service,stopped,500.0,true)
    service._stale = false
    var heads: Array[Dictionary] = [_head(service,departing,675.0,false),still]
    service._head_rows = heads
    var before := _visible(service)
    _check(before.has(ROLLING) and before.has(PARKED),"both consist IDs were visible")
    service._head_rows[0] = _head(service,departing,565.0,false)
    _check(_visible(service,before)==[PARKED],
        "an already-visible dwelling R211T wins over an already-visible departing overlap")
    _check(_visible(service,[ROLLING])==[ROLLING],
        "a new overlapping train cannot displace an existing visible departure")
    _check(_visible(service)==[ROLLING],"the no-preference preview keeps its old ranking")
    service._head_rows[0] = _head(service,departing,675.0,false)
    _check(_visible(service,before).size()==2,"the fix never culls a nonoverlapping train")
    var unsupported: Array[Vector2] = [Vector2(491.0,492.0)]
    stopped.corridor.hidden_spans = unsupported
    _check(_visible(service,before)==[ROLLING],"a dwell spanning unsupported rail is not forced into view")
    _check(bool(still.dwell) and float(still.distance)==500.0+stopped.corridor.half_body_centres,
        "render filtering does not change train phase, station, or position")
    print("Station dwell residency: ",checks-failures,"/",checks)
    quit(failures)
