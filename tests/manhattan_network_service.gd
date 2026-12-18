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
    var same_lane := true
    var chains_ok := true
    var maximum_speed := 0.0
    var stopped := {}
    var previous_rows := {}
    for frame in 250:
        var rows := fixture.map_snapshot()
        var near := fixture.sample_near(Vector3(0,-6,600),1000)
        for row in rows:
            var direction: int = row.direction
            coverage[direction] = true
            maximum_speed = maxf(maximum_speed,row.speed)
            if not row.get("turnaround",false):
                same_lane = same_lane and absf(row.position.x + direction*1.905) < .01
            chains_ok = chains_ok and row.car_samples.size()==10 and row.basis.z.dot(row.forward) < -.999
            if row.dwell:
                stopped[row.station_id] = true
                chains_ok = chains_ok and absf(row.speed) < .0001
            if previous_rows.has(row.id):
                var before: Vector3 = previous_rows[row.id]
                saw_motion = saw_motion or before.distance_to(row.position) > .03
            previous_rows[row.id] = row.position
        if near.size() > 0:
            chains_ok = chains_ok and near[0].position.distance_to(Vector3(0,-6,600)) <= 1000
            var cars: Array = near[0].car_samples
            for i in range(1,cars.size()):
                chains_ok = chains_ok and absf(cars[i-1].position.distance_to(cars[i].position)-15.6464)<.025
        fixture.advance(2.0)
    _assert(coverage.size()==2,"both handed directions generated")
    _assert(same_lane,"independent ±1.905m lanes keep opposing trains apart")
    _assert(chains_ok,"ten wheel-level cars with matching pitch and stop velocity zero")
    _assert(saw_motion and maximum_speed > 5.0 and maximum_speed < 24.0,"bounded running speed and forward movement")
    _assert(stopped.has("A") and stopped.has("B") and stopped.has("C"),"all fixture stations serve actual dwell")
    _turnbacks(fixture_lines,local_project,light)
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
    var turnback_coverage := {}
    var maximum_trains := 0
    var previous: Dictionary = {}
    var valid := true
    for tick in 900:
        var current: Dictionary = {}
        var rows := service.map_snapshot(false)
        maximum_trains = maxi(maximum_trains,rows.size())
        for row in rows:
            service_coverage["%s:%d" % [row.route,row.direction]] = true
            if row.dwell: station_coverage[row.station_id] = true
            if row.turnaround: turnback_coverage["%s:%s" % [row.route,row.station_id]] = true
            valid = valid and row.position.is_finite() and row.lat>40.69 and row.lat<40.91 and row.lon< -73.89 and row.lon> -74.03
            valid = valid and not current.has(row.id) and row.cars==10
            current[row.id] = true
        previous = current
        service.advance(5.0)
    _assert(service_coverage.size()==50,"all 25 service IDs run both directions")
    _assert(station_coverage.size()==153,"all Manhattan stops observe dwell across the sampled 75 minutes")
    var terminal_pairs := ["1:142","3:301","6:640","6X:640","7:726","7X:726","A:A02","C:A09",
        "E:E01","GS:901","GS:902","J:M23","Z:M23","L:L01","Q:Q05","W:R27"]
    var turns_correct := turnback_coverage.size()==terminal_pairs.size()
    for key: String in terminal_pairs:
        turns_correct = turns_correct and turnback_coverage.has(key)
    _assert(turns_correct,"all known service terminals turn back, without visible turnbacks at Manhattan clipping boundaries")
    _assert(valid and not previous.is_empty(),"finite geographic positions, stable unique IDs and render payload")
    _assert(maximum_trains<300,"bounded borough train budget")
    print("Network service: %d signed services, %d station dwells, %d terminal pairs, %d peak active; %d checks, %d failures." %
        [service_coverage.size(),station_coverage.size(),turnback_coverage.size(),maximum_trains,checked,failed])
    quit(1 if failed else 0)


func _turnbacks(lines: Array, project: Callable, elevation: Callable) -> void:
    var terminals := [
        {"id":"A","lat":78.0,"lon":0.0,"complex":"a","routes":["1"]},
        {"id":"B","lat":1122.0,"lon":0.0,"complex":"b","routes":["1"]},
    ]
    var terminal_lines: Array = lines.duplicate(true)
    terminal_lines[0]["turnback_stops"] = ["A","B"]
    var closed := SERVICE.new()
    closed.build(terminal_lines,terminals,project,elevation)
    var ids := {}
    var reversed_at := {}
    var saw_modeled_turn := false
    var smooth := true
    var hid_unsupported_crossing := true
    var previous := {}
    var stable_steps := true
    var waited: Dictionary = {}
    for tick in 2300:
        var rows := closed.map_snapshot()
        var current := {}
        for row in rows:
            var id: String = row.id
            ids[id] = true
            current[id] = true
            var center: Vector3 = row.get("consist_center",row.position)
            if row.dwell:
                waited[id] = row.station_id
            if row.get("turnaround",false):
                saw_modeled_turn = true
                hid_unsupported_crossing = hid_unsupported_crossing and row.speed==0.0
                if absf(float(row.track_side)) < .9:
                    var nearby := closed.sample_near(center,22.0)
                    for drawn in nearby:
                        if drawn.id==id: hid_unsupported_crossing = false
            if previous.has(id):
                var old: Dictionary = previous[id]
                var old_center: Vector3 = old.get("consist_center",old.position)
                smooth = smooth and center.distance_to(old_center) <= 7.0
                if old.direction != row.direction:
                    var label := "A" if center.z < 200.0 else "B" if center.z > 1000.0 else "mid"
                    if waited.get(id,"") != label: label = "mid"
                    reversed_at[label] = true
            previous[id] = row
        stable_steps = stable_steps and rows.size()==1 and current.size()==1
        closed.advance(.4)
    _assert(stable_steps and ids.size()==1,"the same single consist remains on the closed route")
    _assert(reversed_at.has("A") and reversed_at.has("B") and not reversed_at.has("mid"),
        "same identity reverses at both boundaries after a station dwell")
    _assert(smooth,"consist centre never jumps when opposite cab becomes lead")
    _assert(saw_modeled_turn and hid_unsupported_crossing,"logical lane switch is timed and not drawn across absent rails")
    var opened := SERVICE.new()
    opened.build(lines,[],project,elevation)
    var hidden := false
    var reentered := false
    var old: Dictionary = {}
    for tick in 920:
        var rows := opened.map_snapshot()
        if rows.is_empty():
            hidden = hidden or not old.is_empty()
        else:
            var row: Dictionary = rows[0]
            if hidden and not old.is_empty() and old.id == row.id and old.direction != row.direction:
                var before: Vector3 = old.get("consist_center",old.position)
                var after: Vector3 = row.get("consist_center",row.position)
                reentered = reentered or before.distance_to(after) < 8.0
            old = row
        opened.advance(.5)
    _assert(hidden and reentered,"a clipped route can lay over out of view and re-enter the same boundary")
