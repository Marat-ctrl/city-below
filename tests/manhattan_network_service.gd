extends SceneTree

const SERVICE := preload("res://scripts/manhattan/network_service.gd")
const CAPE := Vector2(40.70078,-74.01419)
var checked := 0
var failed := 0


func _initialize() -> void:
    _run.call_deferred()


func _assert(ok: bool, description: String) -> void:
    checked += 1
    if not ok:
        failed += 1
        print("FAIL ", description)


func _run() -> void:
    var light := func (_lat: float, _lon: float, _route: String) -> float: return -6.0
    var local_project := func (lat: float, lon: float) -> Vector3: return Vector3(lon,0,lat)
    var fixture_lines := [{"id":"1","color":"ee352e","paths":[[[0,0],[600,0],[1200,0]]]}]
    var fixture_stops := [
        {"id":"A","lat":150.0,"lon":0.0,"complex":"a","routes":["1"]},
        {"id":"B","lat":600.0,"lon":0.0,"complex":"b","routes":["1"]},
        {"id":"C","lat":1050.0,"lon":0.0,"complex":"c","routes":["1"]},
    ]
    var fixture := SERVICE.new()
    fixture.build(fixture_lines,fixture_stops,local_project,light)
    var coverage := {}
    var saw_motion := false
    var saw_hidden := false
    var same_lane := true
    var chains_ok := true
    var phases_differ := false
    var maximum_speed := 0.0
    var stopped := {}
    var previous_rows := {}
    for frame in 250:
        var rows := fixture.map_snapshot()
        var near := fixture.sample_near(Vector3(0,-6,600),1000)
        var by_direction := {}
        for row in rows:
            var direction: int = row.direction
            coverage[direction] = true
            maximum_speed = maxf(maximum_speed,row.speed)
            by_direction[direction] = row.position
            same_lane = same_lane and absf(row.position.x + direction*1.905) < .01
            chains_ok = chains_ok and row.car_samples.size()==4 and row.basis.z.dot(row.forward) < -.999
            if row.dwell:
                stopped[row.station_id] = true
                chains_ok = chains_ok and absf(row.speed) < .0001
            if previous_rows.has(row.id):
                var before: Vector3 = previous_rows[row.id]
                saw_motion = saw_motion or before.distance_to(row.position) > .03
            previous_rows[row.id] = row.position
        if by_direction.size() == 2:
            phases_differ = phases_differ or absf(by_direction[1].z+by_direction[-1].z-1200) > 4
        if rows.size()<2: saw_hidden = true
        if near.size() > 0:
            chains_ok = chains_ok and near[0].position.distance_to(Vector3(0,-6,600)) <= 1000
            var cars: Array = near[0].car_samples
            for i in range(1,cars.size()):
                chains_ok = chains_ok and absf(cars[i-1].position.distance_to(cars[i].position)-15.6464)<.025
        fixture.advance(2.0)
    _assert(coverage.size()==2,"both handed directions generated")
    _assert(same_lane,"independent ±1.905m lanes keep opposing trains apart")
    _assert(chains_ok,"four wheel-level cars with matching pitch and stop velocity zero")
    _assert(saw_motion and maximum_speed > 5.0 and maximum_speed < 24.0,"bounded running speed and forward movement")
    _assert(stopped.has("A") and stopped.has("B") and stopped.has("C"),"all fixture stations serve actual dwell")
    _assert(phases_differ and saw_hidden,"staggered directions and offstage cycling")
    _assert(fixture.sample_near(Vector3(5000,-6,600),100).is_empty(),"far trains stay out of 3D sample")
    var with_guard := SERVICE.new()
    with_guard.build(fixture_lines,fixture_stops,local_project,light,Callable(),Callable(),Callable(),
        func (_a: Vector3, _b: Vector3, _family: String) -> bool: return false)
    var represented := false
    var leaked := false
    for i in 80:
        represented = represented or not with_guard.map_snapshot().is_empty()
        leaked = leaked or not with_guard.sample_near(Vector3(0,-6,600),1000).is_empty()
        with_guard.advance(3.0)
    _assert(represented and not leaked,"a rejected rail span cannot render 3D rolling stock")
    var network: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_network.json"))
    var project := func (lat: float, lon: float) -> Vector3:
        return Vector3((lon-CAPE.y)*111320.0*cos(deg_to_rad(CAPE.x)),0,-(lat-CAPE.x)*111047.0)
    var service := SERVICE.new()
    service.build(network.lines,network.stations,project,light)
    var service_coverage := {}
    var station_coverage := {}
    var maximum_trains := 0
    var previous: Dictionary = {}
    var valid := true
    for minute in 75:
        var current: Dictionary = {}
        var rows := service.map_snapshot()
        maximum_trains = maxi(maximum_trains,rows.size())
        for row in rows:
            service_coverage["%s:%d" % [row.route,row.direction]] = true
            if row.dwell: station_coverage[row.station_id] = true
            valid = valid and row.position.is_finite() and row.lat>40.69 and row.lat<40.91 and row.lon< -73.89 and row.lon> -74.03
            valid = valid and not current.has(row.id) and row.car_samples.size()==4
            current[row.id] = true
        previous = current
        service.advance(60.0)
    _assert(service_coverage.size()==50,"all 25 service IDs run both directions")
    _assert(station_coverage.size()>=145,"most Manhattan stops observed dwelling across sampled hour")
    _assert(valid and not previous.is_empty(),"finite geographic positions, stable unique IDs and render payload")
    _assert(maximum_trains<300,"bounded borough train budget")
    print("Network service: %d signed services, %d station dwells observed, %d peak active; %d checks, %d failures." %
        [service_coverage.size(),station_coverage.size(),maximum_trains,checked,failed])
    quit(1 if failed else 0)
