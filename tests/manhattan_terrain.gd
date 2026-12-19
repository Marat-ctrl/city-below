extends SceneTree

const TERRAIN_PATH := "res://scripts/manhattan/manhattan_terrain.gd"
const CAPE := Vector2(40.70078, -74.01419)
var failures := 0
var checks := 0

func _initialize() -> void:
    _test.call_deferred()

func _test() -> void:
    if not ResourceLoader.exists(TERRAIN_PATH):
        _expect(false, "Manhattan terrain cannot be loaded")
        _finish()
        return
    var kit := load(TERRAIN_PATH) as Script
    var terrain: Node3D = kit.new()
    root.add_child(terrain)
    var battery := _ground(terrain, 40.70398, -74.01568)
    var bennett := _ground(terrain, 40.85292, -73.93828)
    var marble := _ground(terrain, 40.87505, -73.91073)
    var roosevelt := _ground(terrain, 40.76070, -73.95182)
    _expect(battery > -1 and battery < 9, "The Battery is not lowland: %s" % battery)
    _expect(bennett > 65 and bennett < 88, "Bennett Park terrain not in range: %s" % bennett)
    _expect(is_finite(marble), "Marble Hill terrain is missing")
    _expect(is_finite(roosevelt), "Roosevelt Island terrain is missing")
    for coord: Vector2 in [Vector2(40.75651,-74.01569), Vector2(40.75391,-73.96058), Vector2(40.78568,-73.96240)]:
        _expect(is_nan(_ground(terrain, coord.x, coord.y)), "Projected water has traversable ground: %s" % coord)
    var source := _project(40.75463, -73.98614)
    var ground: float = terrain.call("ground_at", source.x, source.z)
    _expect(is_finite(ground), "Times Square is off the terrain")
    _expect(bool(terrain.call("show_overview")), "Overview mesh could not be built")
    var chunks := terrain.find_children("*", "MeshInstance3D", true, false)
    _expect(chunks.size() >= 15 and chunks.size() <= 135, "Unexpected terrain chunk count: %d" % chunks.size())
    var max_height := -INF
    var min_height := INF
    var vertices := 0
    var triangles := 0
    for chunk: MeshInstance3D in chunks:
        var bounds := chunk.mesh.get_aabb()
        var arrays := chunk.mesh.surface_get_arrays(0)
        vertices += arrays[Mesh.ARRAY_VERTEX].size()
        triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
        min_height = minf(min_height, bounds.position.y + chunk.position.y)
        max_height = maxf(max_height, bounds.end.y + chunk.position.y)
    _expect(triangles >= 70000 and triangles <= 350000, "Terrain draw budget outside expected range: %d" % triangles)
    _expect(min_height < 5 and max_height > 65, "Terrain mesh is flat or outside the DEM elevation range")
    var physical := Vector3(314, 9.0, -922)
    _expect(bool(terrain.call("show_public_exit", source, physical, Vector3.FORWARD)), "Exit terrain not staged")
    _expect(absf(terrain.position.x + source.x - physical.x) < .02 and
        absf(terrain.position.z + source.z - physical.z) < .02,
        "Exit terrain uses a different X/Z origin")
    _expect(absf(terrain.position.y + ground - physical.y) < .02, "Exit terrain does not meet the sill height")
    _expect(terrain.find_children("*", "CollisionObject3D", true, false).is_empty(),
        "Terrain provides collision in the station world")
    if _expect(terrain.has_method("show_station_ground"), "Open stations cannot cut a visible terrain strip"):
        var rail := Transform3D(Basis(Vector3.UP, .62), physical + Vector3.UP * 1.8)
        _expect(bool(terrain.call("show_station_ground", source, physical, rail, 79.0, 5.25)),
            "Could not stage station terrain")
        var shader_mat := (chunks.front() as MeshInstance3D).material_override as ShaderMaterial
        _expect(bool(shader_mat.get_shader_parameter("station_cut"))
            and not bool(shader_mat.get_shader_parameter("staged_exit")),
            "The shader applies both the exit aperture and station cut at once")
        _expect(Vector3(shader_mat.get_shader_parameter("station_rail")).is_equal_approx(rail.origin),
            "Station cut is not centered on the current railhead")
        _expect(absf(float(terrain.call("ground_at", source.x, source.z)) - ground) < .001,
            "The visual station cut changes the world walker's DEM lookup")
        _expect(bool(terrain.call("show_overview")) and not bool(shader_mat.get_shader_parameter("station_cut")),
            "A station surface cut remains active in the overview")
    terrain.call("clear_surface")
    _expect(not terrain.visible, "Terrain remains visible after returning underground")
    print("Terrain: %d chunks; %d vertices; %d triangles; y %.2f to %.2f." %
        [chunks.size(), vertices, triangles, min_height, max_height])
    terrain.queue_free()
    await process_frame
    _finish()

func _project(lat: float, lon: float) -> Vector3:
    return Vector3((lon - CAPE.y) * 111320.0 * cos(deg_to_rad(CAPE.x)), 0,
        -(lat - CAPE.x) * 111047.0)

func _ground(terrain: Node3D, lat: float, lon: float) -> float:
    var at := _project(lat, lon)
    return terrain.call("ground_at", at.x, at.z)

func _expect(condition: bool, message: String) -> bool:
    checks += 1
    if not condition:
        failures += 1
        push_error(message)
    return condition

func _finish() -> void:
    print("Manhattan terrain: %d checks, %d failures." % [checks, failures])
    quit(1 if failures else 0)
