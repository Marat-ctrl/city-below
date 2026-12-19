extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const STOCK_PATH := "res://scripts/manhattan/network_stock_profile.gd"

var failures := 0
var checks := 0
var fit_calls := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)


func make_service(route: String, request := {}, fit := Callable(), terminals := "physical", allow_unready := false) -> RefCounted:
    var service = Service.new()
    var stops := [
        {"id":"A","lat":120.0 if terminals == "crop" else 90.0,"lon":0.0,"routes":[route]},
        {"id":"B","lat":640.0,"lon":0.0,"routes":[route]},
        {"id":"C","lat":1120.0 if terminals == "crop" else 1140.0,"lon":0.0,"routes":[route]},
    ]
    var lines := [{"id":route,"paths":[[[0,0],[600,0],[1230,0]]],
        "turnback_stops":[] if terminals == "crop" else ["A","C"],"path_call_ids":{0:["A","B","C"]}}]
    var project := func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat)
    var elevation := func(_lat: float,_lon: float,_route: String) -> float: return 0.0
    var turnouts: Array[Dictionary] = []
    if terminals == "physical":
        turnouts = [
            {"station_id":"A","berth_key":"fixture:A","orient_away_from_berth":true,
                "diagonals":[PackedVector3Array([Vector3(-2,0,205),Vector3(2,0,250)]),
                    PackedVector3Array([Vector3(2,0,205),Vector3(-2,0,250)])]},
            {"station_id":"C","berth_key":"fixture:C","orient_away_from_berth":true,
                "diagonals":[PackedVector3Array([Vector3(-2,0,1025),Vector3(2,0,980)]),
                    PackedVector3Array([Vector3(2,0,1025),Vector3(-2,0,980)])]},
        ]
    service.build(lines,stops,project,elevation,Callable(),
        func(_point: Vector3,_family: String) -> float: return 2.0,
        Callable(),Callable(),Callable(),Callable(),
        func(_route: String) -> Array[Dictionary]: return turnouts,request,fit,allow_unready)
    return service


func allow_fixture(_route: String,_path: int,_station: String,_direction: int,
        _call_kind: String,poses: Array[Transform3D],_model_id: String) -> bool:
    fit_calls += 1
    return not poses.is_empty()


func inspect_call(service: RefCounted, model: String, pitch: float, count: int) -> void:
    var first: Dictionary = service.next_arrivals("B",1,[],1)[0]
    service.advance(float(first.seconds)+.01)
    var train: Dictionary = service.ride_row(first.id)
    expect(train.model_id == model and train.cars == count and train.car_samples.size() == count,model+" has correct payload length")
    expect(train.destination_id == "C" and first.destination_id == "C",model+" render and arrival agree on destination")
    var leading := Vector3(train.car_samples[0].position)
    var tail := Vector3(train.car_samples[-1].position)
    expect(absf(leading.distance_to(tail)-pitch*(count-1)) < .015,model+" pitch matches spacing on rail")
    expect(absf((leading.z+tail.z)*.5-640.0) < .02,model+" stop centre stays under the deck centre")
    expect(train.car_samples[0].car_kind == "A"
        and train.car_samples[1].car_kind == ("C" if model == "R188" else "B")
        and train.car_samples[-1].car_kind == "A" and train.car_samples[-1].cab_reversed,
        model+" has the authored lead, intermediate, and trailing roles")
    if model in ["R179","R188"]:
        var numbers: Array = train.car_samples.map(func(car: Dictionary) -> int: return int(car.serial))
        expect(numbers == load(STOCK_PATH).get_profile(model).serials,
            model+" preserves the depicted serial sequence in the scheduled row")
    var outbound: Dictionary = service.ride_state(first.id,0)
    var arrived := false
    for _step in 5:
        var back: Dictionary = service.next_arrivals("B",1,[],-1)[0]
        if back.seconds > .02:
            service.advance(float(back.seconds)+.01)
        var inbound: Dictionary = service.ride_state(first.id,0)
        if inbound.station_id == "B" and inbound.dwell and inbound.direction < 0:
            var reverse: Dictionary = service.ride_row(first.id)
            expect(reverse.car_samples[-1].car_index == 0 and reverse.car_samples[-1].model_facing == -1,
                model+" model orientation uses its stable physical index")
            expect(inbound.pose.basis.z.dot(outbound.pose.basis.z) > .9999,
                model+" passenger basis does not flip")
            expect(inbound.destination_id == "A" and reverse.destination_id == "A",
                model+" inbound sign uses current trip direction")
            arrived = true
            break
        service.advance(20.0)
    expect(arrived,model+" calls the same deck after reversal")


func run() -> void:
    var baseline := make_service("2")
    expect(baseline.has_method("stock_path_reports"),"explicit path requests expose fit decisions")
    expect(ResourceLoader.exists(STOCK_PATH),"shared rolling stock profile exists")
    if failures > 0:
        quit(failures)
        return
    var stock = load(STOCK_PATH)
    var r142: Dictionary = stock.get_profile("R142")
    expect(r142.is_read_only() and r142.consist_types.is_read_only(),"profile and formation are immutable")
    expect(stock.get_profile("invented").is_empty(),"unknown model has no profile")
    expect(stock.door_slots("R142","B",false,-1) != stock.door_slots("R142","B",false,1),
        "R142 B native right and left apertures differ")
    expect(stock.door_slots("R142","A",true,-1) == [-5.37,-.42,4.55],
        "reversed R142 cab mirrors native door coordinates")
    inspect_call(baseline,"R62A",15.6464,10)
    expect(baseline.stock_path_reports().is_empty(),"normal schedule requests no substitute models")
    for fixture: Array in [["2","R142",15.6464,10],["F","R160B",18.352,10],
            ["A","R211A",18.4404,10],["B","R211A",18.4404,10],["D","R211A",18.4404,10],
            ["H","R211A",18.4404,5],["G","R211T",18.4404,5]]:
        var route := String(fixture[0])
        var key := route+":0"
        var candidate := make_service(route,{key:fixture[1]},allow_fixture)
        var report: Dictionary = candidate.stock_path_reports()[key]
        expect(report.accepted and report.checked_calls == 6 and report.active_model == fixture[1],
            key+" visits every directional stop before activation")
        inspect_call(candidate,fixture[1],fixture[2],fixture[3])
    expect(fit_calls == 42,"fixture validator covered each directional call")
    var mixed := make_service("A",{"A:0":"R211A"},allow_fixture)
    var legacy := one_car("R62A",Vector3.ZERO)
    var wide := one_car("R211A",Vector3(2.8,0,0))
    expect(mixed._consists_touch(legacy,wide) and mixed._consists_touch(wide,legacy),
        "mixed widths use both models' actual dimensions regardless of order")
    expect(not mixed._consists_touch(legacy,one_car("R211A",Vector3(2.9,0,0))),
        "two adjacent track centres outside real combined widths stay separate")
    expect(mixed._consists_touch(legacy,one_car("R211A",Vector3(0,0,16.9))),
        "mixed car ends cannot overlap where legacy pitch alone would miss them")
    expect(not mixed._consists_touch(legacy,one_car("R211A",Vector3(0,0,17.4))),
        "mixed car length does not create fictional overlap beyond both couplers")
    var wait: Dictionary = mixed.next_boardable_arrival("B",
        func(poses: Array[Transform3D],model: String) -> bool: return poses.size() == 10 and model == "R211A")
    expect(wait.get("model_id") == "R211A","boardable arrival gives caller the right passenger geometry")
    var missing_fit := make_service("G",{"G:0":"R211T","G:1":"R211T"})
    expect(missing_fit.stock_path_reports()["G:0"].reason == "missing_platform_validator"
        and missing_fit.stock_path_reports()["G:0"].active_model == "R62A"
        and missing_fit.stock_path_reports()["G:1"].reason == "path_not_found",
        "unproven or missing path keeps legacy gameplay")
    var forbidden := make_service("1",{"1:0":"R211T"},allow_fixture)
    expect(forbidden.stock_path_reports()["1:0"].reason == "unverified_assignment",
        "R211T cannot be put on the IRT by changing its body asset")
    var short := make_service("A",{"A:0":"R211A"},
        func(_route: String,_path: int,station: String,_direction: int,_kind: String,
                _poses: Array[Transform3D],_model: String) -> bool: return station != "B")
    expect(short.stock_path_reports()["A:0"].reason == "platform_fit" and
        short.stock_path_reports()["A:0"].failed_calls.size() == 2,
        "an unsafe station holds the entire candidate path and records both directions")
    var truncated := make_service("2",{"2:0":"R142"},allow_fixture,"crop")
    var rollback: Dictionary = truncated.stock_path_reports()["2:0"]
    expect(not rollback.accepted and rollback.active_model == "R62A"
        and rollback.rail_issues.any(func(issue: Dictionary) -> bool: return issue.reason == "offstage_reversal"),
        "reachable platforms do not authorize a train that reverses outside modeled rail")
    var no_switch := make_service("2",{"2:0":"R142"},allow_fixture,"logical")
    expect(no_switch.stock_path_reports()["2:0"].reason == "missing_physical_turnback",
        "logical terminal side switching does not certify a live replacement")
    var early := make_service("G",{"G:0":"R211T"},
        func(_route: String,_path: int,_station: String,_direction: int,_kind: String,
                _poses: Array[Transform3D],_model: String) -> bool: return false,
        "crop",true)
    var deployed: Dictionary = early.stock_path_reports()["G:0"]
    expect(deployed.accepted and deployed.forced and deployed.active_model == "R211T"
        and deployed.failed_calls.size() > 0 and deployed.rail_issues.size() > 0,
        "authorized early stock keeps the platform and reversal diagnostics")
    var impossible := make_service("1",{"1:0":"R211T"},allow_fixture,"physical",true)
    expect(not impossible.stock_path_reports()["1:0"].accepted
        and not impossible.stock_path_reports()["1:0"].forced,
        "an early rollout cannot select an incompatible model")
    for stock_pair: Array in [["J","R179",18.4404,8],["Z","R179",18.4404,8],
            ["7","R188",15.6464,11],["7X","R188",15.6464,11]]:
        var route := String(stock_pair[0])
        var key := route+":0"
        var next_model := make_service(route,{key:stock_pair[1]},allow_fixture)
        var report: Dictionary = next_model.stock_path_reports()[key]
        expect(report.accepted and report.checked_calls == 6,route+" supports the real-length formation")
        if report.accepted: inspect_call(next_model,stock_pair[1],stock_pair[2],stock_pair[3])
    expect(stock.car_kind("R188",1) == "C" and stock.car_kind("R188",9) == "C"
        and stock.door_slots("R188","C",false,1).size() == 3,
        "both R188 C cars are separately modeled but retain the three-door intermediate layout")
    print("Network stock adapter: %d checks, %d failures." % [checks,failures])
    quit(failures)


func one_car(model_id: String, at: Vector3) -> Dictionary:
    return {"model_id":model_id,"cars":1,"consist_center":at,
        "car_samples":[{"position":at,"basis":Basis.IDENTITY}]}
