extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const STATION := "201"
const SOURCE := "res://data/mta_wakefield_inbound_crossover.json"

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func inspect_road(city, service, train, turn_leg: int) -> void:
    var corridor = train.corridor
    var junction: Node3D = city.track_mesh.get_node_or_null("RailCorridors/WakefieldApproach")
    expect(is_instance_valid(junction) and junction.get_child_count() == 2,
        "public approach path contributes near and far railheads")
    var paths: Array[PackedVector3Array] = service.terminal_mesh_paths(STATION)
    expect(paths.size() == 3,"exactly one verified movement and two stock running rails")
    if paths.size() != 3: return
    var binding: Dictionary = corridor.turnouts_by_station[STATION]
    var road: Dictionary = binding.departure_road
    var direction := int(road.direction)
    var length := 0.0
    var grade := 0.0
    var maximum_drift := 0.0
    for i in road.points.size():
        var step: Vector3 = road.points[i]
        var chain := float(road.metres[i])*direction
        var position: Vector3 = service._track_point(corridor,chain,direction*2.0)
        maximum_drift = maxf(maximum_drift,step.distance_to(position))
        if i > 0:
            var delta: Vector3 = step-road.points[i-1]
            length += delta.length()
            grade = maxf(grade,absf(delta.y)/maxf(delta.slide(Vector3.UP).length(),.001))
    var entry_gap: float = service._track_point(corridor,float(road.start)-direction*.01,direction*2.0).distance_to(road.points[0])
    var exit_gap: float = service._track_point(corridor,float(road.finish)+direction*.01,direction*2.0).distance_to(road.points[-1])
    expect(maximum_drift < .007 and entry_gap < .013 and exit_gap < .013,
        "train uses the rendered route with no rail seam jump")
    var archive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    var source_error := 0.0
    var source: Array = archive.coordinates
    for i in range(2,source.size()-2):
        var horizontal: Vector3 = city.project(float(source[i][0]),float(source[i][1]))
        var nearest := INF
        for vertex: Vector3 in road.points:
            nearest = minf(nearest,(horizontal-vertex).slide(Vector3.UP).length())
        source_error = maxf(source_error,nearest)
    expect(absf(length-float(archive.length_m)) < 1.5 and float(road.max_xy_fit_m) < 2.05
        and source_error < .015, "preserves the published middle coordinates and fits both endpoint seams")
    expect(grade < .045,"borrowed model elevations stay within the approach grade limit")
    var arrive: Dictionary = train.legs[turn_leg-1]
    var leave: Dictionary = train.legs[(turn_leg+1)%train.legs.size()]
    expect(arrive.call_kind == "terminal_arrival" and leave.call_kind == "terminal_departure",
        "the real schedule keeps its existing terminal dwell on both sides of reversal")
    var anchor := float(train.legs[turn_leg].distance)
    var rail_reserve: float = minf(anchor,float(corridor.metres[-1])-anchor)-corridor.half_consist
    expect(rail_reserve > 0.1,"ten cars stop short of the modeled bumper")
    var before: Array[Transform3D] = service._physical_car_poses(corridor,float(arrive.distance),
        int(arrive.direction),service._physical_side(corridor,int(arrive.direction)))
    var after: Array[Transform3D] = service._physical_car_poses(corridor,float(leave.distance),
        int(leave.direction),service._physical_side(corridor,int(leave.direction)))
    var car_move := 0.0
    for i in before.size(): car_move = maxf(car_move,before[i].origin.distance_to(after[i].origin))
    expect(car_move < .006,"physical car poses stay fixed while cabs change over")
    print("Wakefield path %.2fm, %.3fm endpoint fit, %.3fm public middle, %.3f%% grade, %.3fm rail reserve." %
        [length,float(road.max_xy_fit_m),source_error,grade*100.0,rail_reserve])


func run() -> void:
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id[STATION])
    var service = city.traffic
    var found := false
    for train in service._runs:
        if train.corridor.route != "2": continue
        var roads: Dictionary = train.corridor.turnouts_by_station
        expect(roads.has(STATION) and roads.has("247"),"Line 2 has two distinct true terminal roads")
        if not roads.has(STATION): break
        for i in train.legs.size():
            var leg: Dictionary = train.legs[i]
            if leg.kind != service.Leg.TURNBACK or leg.station_id != STATION: continue
            found = true
            inspect_road(city,service,train,i)
            break
        break
    expect(found,"a real Wakefield turnback is scheduled")
    print("Wakefield physical turnback: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    quit(failures)
