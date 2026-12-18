extends SceneTree

const Evidence := preload("res://scripts/manhattan/evidence.gd")
const City := preload("res://scripts/manhattan/city_scope.gd")
const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")

var checked := 0
var failed := 0

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var evidence := Evidence.new()
    evidence.load_all()
    var original_manhattan := evidence.verified_profile("142").duplicate(true)
    var source_network := City.read("res://data/manhattan_network.json")
    var network := City.assemble(source_network)
    evidence.add_city_profiles(network["stations"])
    check(evidence.verified_profile("142") == original_manhattan, "Manhattan evidence remains unchanged")

    var documented := 0
    var raw_profiles: Dictionary = City.read("res://data/nyc_outer_station_evidence.json")["stations"]
    for id: String in raw_profiles:
        var raw: Dictionary = raw_profiles[id]
        var profile: Dictionary = evidence.profiles.get(id, {})
        check(not profile.is_empty(), "city station card exists: "+id)
        var references: Array = raw.get("public_layout_sources", [])
        if references.is_empty():
            check(profile.get("confidence") == "official_structure", "unknown layout stays unknown: "+id)
            continue
        documented += 1
        check(profile.get("sources") == references, "keep station-specific sources: "+id)
        if raw.has("detail_ru"):
            check(profile.get("detail") == raw["detail_ru"], "display the checked Russian note: "+id)
    check(documented >= 42, "additional official passenger descriptions are included")
    for id in ["718", "R09"]:
        var plaza: Dictionary = evidence.profiles.get(id, {})
        check(plaza.get("confidence") == "public_layout_note", "written MTA levels are not a floor plan: "+id)
        check(int(plaza.get("public_vertical", {}).get("public_platform_levels", 0)) == 2,
            "Queensboro Plaza has two published passenger levels: "+id)
    check(not evidence.profiles["S31"].get("public_vertical", {}).has("public_platform_levels"),
        "historical island count is not a present vertical level count")

    var raw_transfers: Array = City.read("res://data/nyc_public_transfers.json")["transfers"]
    var found := {"passage": 0, "shared_platform": 0, "street": 0}
    for link: Dictionary in raw_transfers:
        var start: String = link["from"]
        var end: String = link["to"]
        var note := evidence.pair(start,end)
        var label := start+" / "+end
        check(note == evidence.pair(end,start), "bidirectional evidence: "+label)
        check(note.get("layout") == link["layout"], "source layout survives: "+label)
        check(note.get("source","").begins_with("https://"), "source URL retained: "+label)
        check(not String(note.get("title","")).is_empty(), "wayfinding title: "+label)
        check(note.get("alignment") != "documented_order", "no recreated corridor geometry: "+label)
        found[link["layout"]] += 1
    check(found == {"passage": 22, "shared_platform": 1, "street": 1}, "outer transfer categories")
    check(evidence.pair("142","S31").is_empty(), "no fabricated subway-to-SIR passage")
    check(not evidence.pair("112","A09").is_empty(), "existing Manhattan transfer recipe preserved")
    verify_map_card(network,evidence.profiles)
    verify_transfer_signs(evidence)
    print("NYC passenger references: %d documented station profiles; %d checks, %d failures." % [documented,checked,failed])
    quit(failed)

func verify_map_card(network: Dictionary, profiles: Dictionary) -> void:
    var map := BoroughMap.new()
    var stops: Array = network["stations"]
    map.setup([],stops.filter(func(stop: Dictionary) -> bool: return stop["id"] in ["718","R09","A51","L22"]),Callable())
    root.add_child(map)
    map.set_evidence([],profiles)
    for i in map._surface.stations.size():
        if map._surface.stations[i].id == "718":
            map._surface.selected_index = i
            break
    map._update_evidence_card()
    check(map._evidence_status.text == "Публичные уровни сверены", "map distinguishes notes from surveyed plans")
    check(map._evidence_detail.text.begins_with("Две платформы"), "published level description displayed")
    check("Queensboro Plaza" in map._evidence_sources.text, "station-specific source displayed")
    map.free()

func verify_transfer_signs(evidence: RefCounted) -> void:
    var layout: Dictionary = evidence.pair("414","D11")
    var passage := Passage.new()
    root.add_child(passage)
    passage.build(Vector3.ZERO,Vector3(0,0,-80),"Yankee Stadium","schematic",
        Vector3.ZERO,Vector3.ZERO,layout,"414","D11")
    var toward_b_d: Array[String] = []
    var toward_4: Array[String] = []
    var titles := 0
    for child in passage.get_children():
        if not child is Label3D: continue
        var label := child as Label3D
        if label.get_meta("wayfinding",false) and "Yankee Stadium" in label.text:
            titles += 1
        var route := String(label.get_meta("route_code",""))
        if route.is_empty(): continue
        if label.position.z > -5.0 and label.basis.z.z > .8:
            toward_b_d.append(route)
        if label.position.z < -75.0 and label.basis.z.z < -.8:
            toward_4.append(route)
    check(toward_b_d == ["B","D"] and toward_4 == ["4"],
        "opposite passage portals point to the correct train groups")
    check(titles == 4, "both sides of both signs name the station")
    check(passage.get_meta("layout","") == "Schematic passage",
        "a sourced link still marks its game passage schematic")
    passage.free()

func check(ok: bool, label: String) -> void:
    checked += 1
    if ok: return
    failed += 1
    if failed < 12:
        printerr(label)
