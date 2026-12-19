extends SceneTree

const NYC_SCRIPT := "res://scripts/manhattan/nyc_terrain.gd"
const Archive := preload("res://scripts/manhattan/manhattan_terrain.gd")
const CAPE := Vector2(40.70078, -74.01419)
const STREET_ARCHIVE := "res://data/nyc_street_centerlines.json"
const BoroughLocations := [
    ["The Heights, Manhattan", 40.85292, -73.93828, 65.0, 87.0],
    ["Prospect Park, Brooklyn", 40.66113, -73.97268, 0.0, 55.0],
    ["Downtown Jamaica, Queens", 40.70216, -73.80111, 0.0, 60.0],
    ["Fordham, Bronx", 40.86204, -73.89661, 0.0, 70.0],
    ["St. George, Staten Island", 40.64190, -74.07639, 0.0, 56.0],
    ["Tottenville, Staten Island", 40.51245, -74.25168, -1.0, 22.0],
]
var checks := 0
var failures := 0

func _initialize() -> void:
    _test.call_deferred()

func _test() -> void:
    if not ResourceLoader.exists(NYC_SCRIPT):
        _expect(false, "There is no citywide terrain script")
        _finish()
        return
    var kit := load(NYC_SCRIPT) as Script
    var city: Node3D = kit.new()
    root.add_child(city)
    for probe: Array in BoroughLocations:
        var point := _project(probe[1], probe[2])
        var elevation: float = city.ground_at(point.x, point.z)
        _expect(is_finite(elevation) and elevation >= probe[3] and elevation <= probe[4],
            "%s has implausible or missing terrain: %.2f" % [probe[0], elevation])
    for where in [Vector2(40.6064,-74.0446), Vector2(40.734,-73.963),
            Vector2(40.61920,-73.84500), Vector2(40.86690,-73.78530), Vector2(40.78568,-73.96240)]:
        var point := _project(where.x, where.y)
        _expect(is_nan(city.ground_at(point.x, point.z)), "Water is marked as dry land at %s" % where)
    var manhattan := Archive.new()
    root.add_child(manhattan)
    var high := _project(40.85292, -73.93828)
    _expect(is_equal_approx(city.ground_at(high.x,high.z), manhattan.ground_at(high.x, high.z)),
        "The citywide ground lookup substituted coarse Manhattan elevations")
    _expect(city.show_overview() and city.visible, "The five borough terrain mesh did not render")
    var counts: Vector3i = city.geometry_counts()
    _expect(counts.x >= 90 and counts.x <= 385 and counts.z >= 230000 and counts.z <= 620000,
        "Unexpected five-borough mesh budget: %s" % counts)
    _expect(city.find_children("*", "CollisionObject3D", true, false).is_empty(),
        "Terrain adds unintended underground collision")
    var borough := _project(40.70216, -73.80111)
    var destination := Vector3(12.0, 9.0, -780.0)
    var ground: float = city.ground_at(borough.x, borough.z)
    _expect(city.show_public_exit(borough, destination, Vector3.FORWARD)
            and city.position.is_equal_approx(destination - Vector3(borough.x, ground, borough.z)),
        "Queens exit surface did not meet its modeled sill")
    _expect(city.show_station_ground(borough, destination, Transform3D(Basis.IDENTITY, destination)),
        "An above-ground station cannot cut the outskirts terrain")
    city.clear_surface()
    _expect(not city.visible, "City terrain remained visible on returning underground")
    _expect(FileAccess.file_exists(STREET_ARCHIVE), "Missing five borough at-grade street archive")
    if FileAccess.file_exists(STREET_ARCHIVE):
        var paving := load("res://scripts/manhattan/street_surface.gd").new() as Node3D
        city.add_child(paving)
        city.show_overview()
        paving.setup(_project, city.ground_at, STREET_ARCHIVE)
        for probe: Array in BoroughLocations:
            var point := _project(probe[1],probe[2])
            var before := paving.get_child_count()
            paving.build_near(point, 1)
            _expect(paving.get_child_count() > before, "%s has no visible nearby roads" % probe[0])
    city.queue_free()
    manhattan.queue_free()
    await process_frame
    print("Five boroughs: %s [chunks, vertices, triangles]" % counts)
    _finish()

func _project(lat: float, lon: float) -> Vector3:
    return Vector3((lon - CAPE.y) * 111320.0 * cos(deg_to_rad(CAPE.x)), 0.0,
        (CAPE.x - lat) * 111047.0)

func _expect(condition: bool, message: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error(message)

func _finish() -> void:
    print("NYC terrain, streets and exit alignment: %d checks, %d failures." % [checks, failures])
    quit(1 if failures else 0)
