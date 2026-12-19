extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const StreetBuilder := preload("res://scripts/manhattan/street_builder.gd")
# MTA Subway Entrances and Exits 2024: complexes 611 and 609.
const STREET_COUNTS := {"127":11,"R16":4,"725":0,"902":2,"A27":9,"D16":11,"724":3}
const PORT_AUTHORITY_PASSAGES := ["row-dxfb_eerp-56ky","row-quqv_4tgj_qi5a"]
const PORT_AUTHORITY_STAIR := "row-k8xr_b4ma.69y6"
const TIMES_SQUARE_STAIR := "row-2q7r_84cw.8s8x"
const TIMES_SQUARE_EXIT_ONLY := "row-nib2-3j3u.upkh"
const TIMES_SQUARE_LIFT := "row-kc9g~z2dt_4y8r"
const BRYANT_PARK_LIFT := "row-x3iq~d3qq-wk9j"
const FIFTH_AVENUE_STAIR := "row-mgz3.dqab_twyt"
const BROADWAY_STAIR := "row-xxka_ih5b-by3a"
const SHUTTLE_STAIR := "row-3h8h~js4r~gixc"
const BRYANT_PARK_STAIR := "row-7tmz-yy5n.sk54"

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",note)


func run() -> void:
    var city := Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)

    var street_owners := {}
    for cell: Array in city._street_index.values():
        for pair: Array in cell:
            street_owners[pair[1].id] = city.stops[pair[0]].id

    expect(city.evidence.entrances_by_complex["611"].size()==28,"Times Square retains all 28 source records")
    expect(city.evidence.entrances_by_complex["609"].size()==14,"Bryant Park retains its separate source records")
    for stop: String in STREET_COUNTS:
        var index: int = city.by_id[stop]
        var options := StreetBuilder.options(city,index)
        expect(options.size()==STREET_COUNTS[stop],stop+" exposes only its own street frontage")
        for entry: Dictionary in options:
            expect(entry.stop_id==stop,entry.id+" opens on its recorded constituent")
            if entry.entry_allowed:
                expect(street_owners.get(entry.id,"")==stop,entry.id+" streams only with the recorded owner")
            else:
                expect(not street_owners.has(entry.id),entry.id+" cannot stream as a street entrance")

    for passage: String in PORT_AUTHORITY_PASSAGES:
        expect(not city._street_records.has(passage),passage+" is a terminal passage, not a street opening")
    expect(city._street_records[TIMES_SQUARE_LIFT].kind=="Elevator","Times Square source lift keeps its kind")
    expect(city._street_records[BRYANT_PARK_LIFT].kind=="Elevator","Bryant Park source lift keeps its kind")
    for pair in [["902",TIMES_SQUARE_LIFT],["D16",BRYANT_PARK_LIFT]]:
        var owner: int = city.by_id[pair[0]]
        var official: String = pair[1]
        if StreetBuilder.build(city,owner,official):
            check_mouth(city,owner,official)
        else:
            city._publish_street_entrances()
            expect(not city.borough_map._walkable_entrance_ids.has(official),official+" is not playable without geometry")

    var deep: int = city.by_id["725"]
    var line_one: int = city.by_id["127"]
    city.select_station(deep)
    expect(line_one in city._walkable_transfer_targets(deep),"deep 7 reaches the 41 St/7 Av exits via the paid 1/2/3 passage")
    expect(not StreetBuilder.build(city,deep,PORT_AUTHORITY_STAIR),"deep 7 cannot build a direct Eighth Avenue staircase")

    for pair in [["127",TIMES_SQUARE_STAIR],["A27",PORT_AUTHORITY_STAIR],["R16",BROADWAY_STAIR],
            ["902",SHUTTLE_STAIR],["D16",BRYANT_PARK_STAIR],["724",FIFTH_AVENUE_STAIR]]:
        var owner: int = city.by_id[pair[0]]
        var official: String = pair[1]
        expect(StreetBuilder.build(city,owner,official),official+" builds a continuous street branch")
        check_mouth(city,owner,official)
    expect(not city._load_nearby_mouth(deep,PORT_AUTHORITY_STAIR),"an existing Port Authority mouth cannot be claimed by deep 7")

    expect(StreetBuilder.build(city,line_one,TIMES_SQUARE_EXIT_ONLY),"Times Square exit-only opening connects to its owner")
    var exit_mouth: Node3D = city._street_links.get(line_one)
    if is_instance_valid(exit_mouth):
        expect(exit_mouth.get_meta("official_id","")==TIMES_SQUARE_EXIT_ONLY,"the exit-only record has its own mouth")
        var street: Vector3 = exit_mouth.street_position()
        var outward: Vector3 = exit_mouth.street_out()
        expect(exit_mouth.exited_to_street(street-outward,street+outward),"public exit opens outward")
        expect(not exit_mouth.entered_from_street(street+outward,street-outward),"public exit cannot be entered from the sidewalk")

    print("Times Square street ownership: %d checks, %d failures." % [checks,failures])
    quit(failures)


func check_mouth(city: Node, owner: int, official: String) -> void:
    var mouth: Node3D = city._street_links.get(owner)
    if not is_instance_valid(mouth): return
    expect(mouth.get_meta("official_id","")==official,official+" keeps its official identity")
    var entry: Dictionary = city._street_records[official]
    var projected: Vector3 = city.project(entry.lat,entry.lon)
    var at: Vector3 = mouth.street_position()
    expect(Vector2(at.x,at.z).distance_to(Vector2(projected.x,projected.z))<.075,official+" stays at its official point")
    expect(mouth.walk_points().size()>1,official+" contains a continuous path")
