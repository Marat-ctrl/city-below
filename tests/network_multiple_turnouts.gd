extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const SCOPE := ["First","Last"]

var count := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    count += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func receipt() -> Array[Dictionary]:
    # The tracks are four metres apart and the switch roads travel outward
    # from each end, as with the public Flatbush diamond.
    return [
        {"station_id":"First","berth_key":"fixture:First","orient_away_from_berth":true,
            "diagonals":[PackedVector3Array([Vector3(-2,0,205),Vector3(2,0,250)]),
                PackedVector3Array([Vector3(2,0,205),Vector3(-2,0,250)])]},
        {"station_id":"Last","berth_key":"fixture:Last","orient_away_from_berth":true,
            "diagonals":[PackedVector3Array([Vector3(-2,0,795),Vector3(2,0,750)]),
                PackedVector3Array([Vector3(2,0,795),Vector3(-2,0,750)])]},
    ]


func fixture(turnouts: Array[Dictionary]) -> RefCounted:
    var service := Service.new()
    var line := {"id":"2","paths":[[[0,0],[500,0],[1000,0]]],
        "turnback_stops":SCOPE,"path_call_ids":{0:SCOPE}}
    var stops := [{"id":"First","routes":["2"],"lat":90.0,"lon":0.0},
        {"id":"Last","routes":["2"],"lat":910.0,"lon":0.0}]
    service.build([line],stops,
        func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat),
        func(_lat: float,_lon: float,_route: String) -> float: return 0.0,Callable(),
        func(_point: Vector3,_family: String) -> float: return 2.0,
        Callable(),Callable(),Callable(),Callable(),
        func(_route: String) -> Array[Dictionary]: return turnouts)
    return service


func run() -> void:
    expect(Service.new().has_method("_bind_turnouts"),"one route can bind more than one physical terminal")
    if failures > 0:
        quit(failures)
        return
    var service := fixture(receipt())
    var run_item = service._runs[0]
    var corridor = run_item.corridor
    expect(corridor.turnouts_by_station.size() == 2,"both distinct terminal berths are bound")
    var first: Dictionary = corridor.turnouts_by_station.get("First",{})
    var last: Dictionary = corridor.turnouts_by_station.get("Last",{})
    if first.is_empty() or last.is_empty():
        quit(failures)
        return
    expect(first.departure == 1 and last.departure == -1,"east and west throats reverse in opposite directions")
    expect(first.berth_key != last.berth_key,"two stations do not reserve the same berth")
    for direction: int in [-1,1]:
        var turn: Dictionary = first if direction > 0 else last
        var distance := 90.0 if direction > 0 else 910.0
        var movement: float = service._physical_side(corridor,direction)
        expect(service._track_point(corridor,distance,movement).distance_to(
            service._track_point(corridor,distance,-direction)) < .001,"departure begins on the arriving track")
        expect(service._track_point(corridor,500.0,movement).distance_to(
            service._track_point(corridor,500.0,direction)) < .001,"running track stays on its normal side between throats")
        var road: Dictionary = turn.departure_road
        var old: Vector3 = service._track_point(corridor,float(road.start)-direction*.012,movement)
        var new: Vector3 = service._track_point(corridor,float(road.start)+direction*.012,movement)
        expect(old.distance_to(new) < .027,"physical switch seams stay continuous")
    expect(service.terminal_mesh_paths("First").size() == 4 and service.terminal_mesh_paths("Last").size() == 4,
        "both terminal meshes retain two diagonals and both through tracks")
    var inward_records := receipt()
    inward_records[1].erase("diagonals")
    inward_records[1]["movement_on_arrival"] = true
    inward_records[1]["movement_path"] = PackedVector3Array([Vector3(-2,0,750),Vector3(2,0,795)])
    var inward := fixture(inward_records)
    var through = inward._runs[0].corridor
    expect(through.movements_by_direction.get(1,[]).size() == 2,
        "an arrival-only branch can follow a departure-only switch in the same direction")
    var travelling: float = inward._physical_side(through,1)
    expect(inward._track_point(through,500.0,travelling).distance_to(
        inward._track_point(through,500.0,1.0)) < .001,"stock rails remain normal between both throats")
    expect(inward._track_point(through,910.0,travelling).distance_to(
        inward._track_point(through,910.0,-1.0)) < .001,"arrival-only branch reaches the outbound berth")
    expect(inward.terminal_mesh_paths("Last").size() == 3,
        "single authenticated movement renders without inventing a second diagonal")
    print("Network multiple turnouts: %d checks, %d failures." % [count,failures])
    quit(failures)
