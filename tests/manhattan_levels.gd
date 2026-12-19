extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1

func run() -> void:
    var scene = (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    for i in 45:
        if scene.network_built: break
        await process_frame
    expect(scene.network_built, "network ready")
    if not scene.network_built or not scene.has_method("street_level"):
        expect(false, "terrain-linked station exit levels")
        quit(1)
        return
    var below: Array[Vector2i] = []
    for pair: Array in [["112","A09"],["D20","A32"],["D13","A12"]]:
        below.append(Vector2i(scene.by_id[pair[0]], scene.by_id[pair[1]]))
    for pair in below:
        expect(scene.placements[pair.x].origin.y + 4.0 < scene.placements[pair.y].origin.y,
            "%s below %s" % [scene.stops[pair.x]["id"],scene.stops[pair.y]["id"]])
    for stop: Dictionary in scene.stops:
        var index: int = scene.by_id[stop["id"]]
        var ground: float = stop.get("ground_navd88_m", NAN)
        var deck: float = scene.placements[index].origin.y + 1.09
        var street: float = scene.street_level(index)
        expect(is_finite(ground), "public bare-earth elevation for " + stop["id"])
        var environment: String = stop["environment"]
        var correctly_placed := street > deck if environment == "tunnel" else street < deck if environment == "elevated" else absf(street-deck) < 3.0
        expect(correctly_placed, "street on correct side of deck for " + stop["id"])
    var at_191: int = scene.by_id["110"]
    expect(scene.street_level(at_191) - scene.placements[at_191].origin.y > 50.0, "191 St deep relative to St Nicholas")
    var covered := 0
    for entry: Dictionary in scene.evidence.entries:
        if is_finite(float(entry.get("ground_navd88_m", NAN))): covered += 1
    expect(covered == 868, "all public entrance terrain samples")
    print("Station levels: %d checks, %d failures." % [checks,failures])
    quit(failures)
