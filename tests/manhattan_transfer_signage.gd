extends SceneTree

const Evidence := preload("res://scripts/manhattan/evidence.gd")
const City := preload("res://scripts/manhattan/city_scope.gd")

var checked := 0
var failed := 0

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var evidence := Evidence.new()
    evidence.load_all()
    var raw := City.read("res://data/manhattan_transfer_evidence.json")
    var profiles: Dictionary = raw["profiles"]
    var platforms: Dictionary = raw.get("platform_signage",{})
    check(profiles.size() == 54, "Manhattan transfer evidence count remains 54")
    check(platforms.size() == 53, "published names and groups cover 53 platform records")
    for pair: String in profiles:
        var ids := pair.split("|")
        var recipe := evidence.pair(ids[0],ids[1])
        var names: Dictionary = recipe.get("platform_names",{})
        var routes: Dictionary = recipe.get("platform_routes",{})
        for id: String in ids:
            check(not String(names.get(id,"")).is_empty(), pair+" missing station-side name "+id)
            check(not String(routes.get(id,"")).is_empty(), pair+" missing station-side route group "+id)
        check(recipe == evidence.pair(ids[1],ids[0]), pair+" evidence independent of direction")

    check_route(evidence.pair("630","F11"),"630","6","51 St normal daytime sign excludes exceptional express")
    check_route(evidence.pair("639","Q01"),"639","6","Canal Lexington group uses 6")
    check_route(evidence.pair("902","D16"),"902","S","Times Square shuttle badge is S")
    check_route(evidence.pair("142","R27"),"R27","R / W","Whitehall daytime sign uses R and W")
    var connector := evidence.pair("902","D16")
    check(String(connector.get("source","")).contains("163616"), "Bryant Park confirms existing connector in current MTA procurement")
    check(String(connector.get("detail","")).contains("не считаются открытыми"), "new Bryant Park lifts not presented as already open")
    check(evidence.pair("724","902").get("alignment") == "public_reference", "no separate direct Shuttle to 7 corridor")
    check(evidence.pair("629","B08").get("features",[]).has("street_walk"), "Lex/63 remains a street transfer")
    check(evidence.pair("142","S31").is_empty(), "ferry link does not become a Subway–SIR passage")
    print("Manhattan public signs: %d recipes, %d checks, %d failures." % [profiles.size(),checked,failed])
    quit(failed)

func check_route(recipe: Dictionary, id: String, expected: String, label: String) -> void:
    check(recipe.get("platform_routes",{}).get(id) == expected,label)

func check(ok: bool, label: String) -> void:
    checked += 1
    if ok: return
    failed += 1
    if failed < 10:
        printerr(label)
