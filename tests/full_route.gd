extends SceneTree
## godot --headless --path . --script res://tests/full_route.gd

const SOURCE := "res://data/line1_route_full.json"
const STOP_COUNT := 38
const MAX_GRADE := 0.09
const MAX_SAMPLE_LENGTH := 40.0
var failures := 0
var checks := 0


func _initialize() -> void:
    _test.call_deferred()


func expect(condition: bool, message: String) -> bool:
    checks += 1
    if not condition:
        failures += 1
        push_error(message)
    return condition


func _test() -> void:
    var entry := String(ProjectSettings.get_setting("application/run/main_scene"))
    var scene := load(entry) as PackedScene
    if not expect(scene != null, "Full Line 1: no runnable main scene at %s" % entry):
        await _finish(null)
        return
    var world := scene.instantiate() as Node3D
    root.add_child(world)
    var route: Node3D
    var deadline := Time.get_ticks_msec() + 45000
    # A missing or failed route build should fail the test instead of hanging on its signal.
    while Time.get_ticks_msec() < deadline:
        route = world.get_node_or_null("FullLine1") as Node3D
        if route != null and bool(route.get("built")):
            break
        await process_frame
    if not expect(route != null and bool(route.get("built")), "Full Line 1 never completed its route build"):
        await _finish(world)
        return
    var stops: Array = route.get("stops")
    var points: PackedVector3Array = route.get("points")
    var sections := route.get("sections") as Node3D
    var observer := world.get_node_or_null("Observer") as CharacterBody3D
    if not expect(observer != null and sections != null, "Missing runnable Observer or generated stations"):
        await _finish(world)
        return

    var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    if not expect(source is Dictionary and source.get("stations", []).size() == STOP_COUNT,
            "The MTA reference must contain 38 stations"):
        await _finish(world)
        return
    var reference: Array = source.stations
    expect(world.get_node_or_null("SouthFerry") is Node3D and world.get_node_or_null("RectorSt") is Node3D,
        "Original South Ferry and Rector St must remain in the scene")
    if not expect(sections.get_child_count() == STOP_COUNT - 2,
            "Expected 36 additional station sections; got %d" % sections.get_child_count()):
        await _finish(world)
        return
    expect(world.find_children("NYCBuildingShells", "MeshInstance3D", true, false).is_empty(),
        "Full Line 1 must not reintroduce exterior building shells")
    if not expect(stops.size() == STOP_COUNT and points.size() > 500,
            "Expected 38 stops and a continuous sampled route, got %d stops and %d samples" % [stops.size(), points.size()]):
        await _finish(world)
        return

    var mileage := _audit_track(points)
    _audit_stations(stops, reference, points, mileage)
    for i in range(2):
        route.call("go_to", i)
        await _land()
        var original := world.get_node("SouthFerry" if i == 0 else "RectorSt") as Node3D
        expect(original.global_position.distance_to(observer.global_position) < 100.0,
            "Selection did not place Observer at the original %s" % stops[i].name)
        _check_floor(observer, original, String(stops[i].name))
    for i in range(2, stops.size()):
        if int(stops[i].sample) < 0 or int(stops[i].sample) >= points.size():
            continue
        route.call("go_to", i)
        await _land()
        var label := String(stops[i].name)
        var near_station := observer.global_position - points[int(stops[i].sample)]
        expect(Vector2(near_station.x, near_station.z).length() < 30.0,
            "%s selection placed Observer far from the route sample: %s" % [label, near_station])
        expect(not bool(observer.get("flying")), "%s starts in noclip rather than on foot" % label)
        var floor_hit := _check_floor(observer, sections, label)
        if not floor_hit.is_empty():
            var rise: float = floor_hit.position.y - float(stops[i].elevation)
            expect(rise > 0.75 and rise < 1.5, "%s platform height above rail %.3f m" % [label, rise])

    # Test both invalid ends from one stable stop; a clamp or wrap is observable.
    route.call("go_to", 17)
    await _land()
    var before := observer.global_position
    var rotation_before := observer.global_basis
    for invalid: int in [-1, STOP_COUNT]:
        route.call("go_to", invalid)
        expect(observer.global_position.is_equal_approx(before) and observer.global_basis.is_equal_approx(rotation_before),
            "Out-of-range selection %d changed Observer's pose" % invalid)
    await _finish(world)


func _audit_track(points: PackedVector3Array) -> PackedFloat64Array:
    var mileage := PackedFloat64Array([0.0])
    var min_step := INF
    var max_step := 0.0
    var max_grade := 0.0
    var max_grade_change := 0.0
    var max_turn := 0.0
    var previous_grade := 0.0
    var previous := Vector2.ZERO
    var finite := true
    for i in range(1, points.size()):
        var segment := points[i] - points[i - 1]
        mileage.append(mileage[-1] + segment.length())
        var flat := Vector2(segment.x, segment.z)
        var distance := flat.length()
        finite = finite and points[i].is_finite() and points[i - 1].is_finite()
        min_step = minf(min_step, distance)
        max_step = maxf(max_step, distance)
        if distance < 0.001:
            continue
        var grade := segment.y / distance
        max_grade = maxf(max_grade, absf(grade))
        if not previous.is_zero_approx():
            max_turn = maxf(max_turn, absf(previous.angle_to(flat)))
            max_grade_change = maxf(max_grade_change, absf(grade - previous_grade))
        previous = flat
        previous_grade = grade
    expect(finite, "A full-route track sample is not finite")
    expect(min_step > 0.001 and max_step <= MAX_SAMPLE_LENGTH,
        "Horizontal sample spacing %.4f–%.2f m has a duplicate or a gap" % [min_step, max_step])
    expect(max_grade <= MAX_GRADE, "Route grade exceeds playable 9%%: %.2f%%" % (100.0 * max_grade))
    expect(max_grade_change <= 0.07, "Track grade changes abruptly by %.2f percentage points" % (100.0 * max_grade_change))
    expect(max_turn < deg_to_rad(65.0), "Track jumps or folds backward by %.1f° at a sample" % rad_to_deg(max_turn))
    expect(points[-1].z < points[0].z - 18500.0 and mileage[-1] > 21000.0 and mileage[-1] < 25500.0,
        "The extended route does not cover the expected northbound distance: %.1f m" % mileage[-1])
    print("Full Line 1 sampled length %.1f m; max grade %.2f%%; max single turn %.1f°." %
        [mileage[-1], 100.0 * max_grade, rad_to_deg(max_turn)])
    return mileage


func _audit_stations(stops: Array, reference: Array, points: PackedVector3Array, mileage: PackedFloat64Array) -> void:
    var previous_sample := -1
    for i in stops.size():
        var stop: Dictionary = stops[i]
        var original: Dictionary = reference[i]
        expect(String(stop.get("id", "")) == String(original.id) and String(stop.get("name", "")) == String(original.name),
            "Station %d is not %s (%s)" % [i, original.name, original.id])
        if i < 2:
            continue
        var sample := int(stop.get("sample", -1))
        var name := String(original.name)
        if not expect(sample > previous_sample and sample < points.size(), "%s sample %d missing or out of sequence" % [name, sample]):
            continue
        var station_elevation := float(stop.get("elevation", INF))
        expect(is_finite(station_elevation) and absf(station_elevation - points[sample].y) < 0.15,
            "%s rail elevation does not match its centreline sample" % name)
        var offset := float(stop.get("offset", INF))
        expect(offset >= 1.8 and offset <= 4.5, "%s has an invalid running-track offset %.3f m" % [name, offset])
        if previous_sample >= 0:
            var spacing := mileage[sample] - mileage[previous_sample]
            var approx_mta_chord := _source_distance(reference[i - 1], original)
            expect(spacing >= 0.80 * approx_mta_chord and spacing <= 1.50 * approx_mta_chord,
                "%s is %.1f m from previous stop; MTA chord is %.1f m" % [name, spacing, approx_mta_chord])
        var ahead := mini(mileage.bsearch(mileage[sample] + 18.0), points.size() - 1)
        var behind := maxi(0, mileage.bsearch(mileage[sample] - 18.0) - 1)
        if behind < sample and sample < ahead:
            var into := points[sample] - points[behind]
            var out := points[ahead] - points[sample]
            var turn := absf(Vector2(into.x, into.z).angle_to(Vector2(out.x, out.z)))
            expect(turn < deg_to_rad(14.0), "%s platform axis kinks %.1f° across the stop" % [name, rad_to_deg(turn)])
        previous_sample = sample


func _source_distance(a: Dictionary, b: Dictionary) -> float:
    var mid_lat := deg_to_rad((float(a.lat) + float(b.lat)) * 0.5)
    return Vector2(float(b.lon) - float(a.lon), (float(b.lat) - float(a.lat)) / cos(mid_lat)).length() * 111195.0 * cos(mid_lat)


func _land() -> void:
    # On the first tick is_on_floor() can still refer to the previous platform.
    for frame in range(22):
        await physics_frame


func _check_floor(observer: CharacterBody3D, expected_parent: Node3D, label: String) -> Dictionary:
    expect(observer.is_on_floor(), "%s selection did not leave Observer standing on a floor" % label)
    var feet := observer.global_position
    var cast := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.30, feet + Vector3.DOWN * 0.45, observer.collision_mask)
    cast.exclude = [observer.get_rid()]
    var hit := observer.get_world_3d().direct_space_state.intersect_ray(cast)
    if expect(not hit.is_empty(), "%s has no solid platform under spawn" % label):
        var collider := hit.collider as Node
        expect(collider != null and expected_parent.is_ancestor_of(collider),
            "%s spawns over an unrelated collider: %s" % [label, collider])
        expect(absf(float(hit.position.y) - feet.y) < 0.08,
            "%s Observer is not seated at platform surface" % label)
    return hit


func _finish(world: Node3D) -> void:
    if world != null:
        world.queue_free()
        await process_frame
    print("Full Line 1: %d checks, %d failures." % [checks, failures])
    quit(0 if failures == 0 else 1)
