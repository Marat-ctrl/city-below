extends Node3D
## North of the existing Rector St model. The MTA shape is a geographic guide,
## not a survey of rail centerlines, levels or yard connections.
signal route_ready
const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const MapServiceFeed := preload("res://scripts/manhattan/map_service_feed.gd")
const RouteSelector := preload("res://scripts/line_1/full_route_selector.gd")
const Track := preload("res://scripts/line_1/full_route_track.gd")
const Underground := preload("res://scripts/line_1/full_route_underground.gd")
const Surface := preload("res://scripts/line_1/full_route_surface.gd")
const CityTerrain := preload("res://scripts/manhattan/manhattan_terrain.gd")
const StreetSurface := preload("res://scripts/manhattan/street_surface.gd")
const ROUTE := "res://data/line1_route_full.json"
const PROFILES := "res://data/line1_station_profiles.json"
const STEP := 3.0
const SPREAD := 1.905
const RECT_NORTH := 80.486
const STATION_FILL_COUNT := 10
const RECTOR_ANCHOR := Vector2(40.707513, -74.013783)
const TERRAIN_ANCHOR := Vector2(40.70078, -74.01419)
const NORTH_M := 111047.0
const LONGITUDE_M := 111320.0

var stops: Array = []
var points := PackedVector3Array()
var sections := Node3D.new()
var built := false
var station_index := 0
var selection := RouteSelector.new()
var borough_map := BoroughMap.new()
var offsets := PackedFloat32Array()
var environments := PackedByteArray()
var frames: Array[Node3D] = []
var _station_fills: Array[OmniLight3D] = []
var _station_spot := SpotLight3D.new()
var _light_station := -1
var _last_light_focus := Vector2(INF, INF)

var _flight_terrain: Node3D
var _flight_streets: Node3D
var _flight_hidden: Dictionary[Node3D, bool] = {}
var _is_city_flight := false
var _preview_map_data: Dictionary = {}
var _map_fleet: RefCounted
var _map_outer_fleet: RefCounted
var _map_refresh_left := 0.0
var _map_entrances: Dictionary[String, Dictionary] = {}

@onready var observer: CharacterBody3D = $"../Observer"
@onready var rector: Node3D = $"../RectorSt"

func _ready() -> void:
    sections.name = "StationsNorthOfRector"
    add_child(sections)
    _build.call_deferred()

func _build() -> void:
    var route: Dictionary = _json(ROUTE)
    var profiles: Dictionary = _json(PROFILES)
    stops = route.get("stations", [])
    if stops.size() != 38 or profiles.size() != 36:
        push_error("Line 1 data is incomplete")
        return
    var alignment := _curve(route["shape"], stops[1])
    var route_length := alignment.get_baked_length()
    if route_length < 20000.0:
        push_error("Line 1 shape is too short")
        return
    var count := ceili(route_length / STEP) + 1
    for i in count:
        points.append(alignment.sample_baked(minf(i*STEP, route_length)))
    var heading := -rector.transform.basis.z
    points[0] = rector.transform * Vector3(0,0,-RECT_NORTH)
    points[1] = points[0] + heading * STEP
    _mark_stations(profiles)
    _fit_stations()
    _grade_route()
    _build_stations(profiles)
    if frames.size() != stops.size():
        push_error("Could not assemble every Line 1 station")
        return
    var track := Track.new()
    track.name = "NorthboundRailway"
    add_child(track)
    track.build(points, stops.slice(2), environment_at, offset_at)
    add_child(selection)
    selection.setup(stops, go_to, 0)
    var manhattan := _json("res://data/manhattan_network.json")
    manhattan["lines"] = MapServiceFeed.geometry_lines(manhattan.get("lines",[]))
    _preview_map_data = manhattan
    add_child(borough_map)
    borough_map.setup(manhattan.get("lines",[]),manhattan.get("stations",[]),position_on_map,true)
    if borough_map.has_method("set_evidence"):
        var evidence := preload("res://scripts/manhattan/evidence.gd").new()
        evidence.load_all()
        borough_map.set_evidence(evidence.entries,evidence.profiles)
        for entry: Dictionary in evidence.entries:
            _map_entrances[String(entry["id"])] = entry
    borough_map.set_entrance_travel(_map_entrance_travel)
    borough_map.map_open_changed.connect(_close_route_picker)
    _station_lights()
    built = true
    route_ready.emit()

func _json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        push_error("Missing subway route resource %s" % path)
        return {}
    var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return decoded if decoded is Dictionary else {}

func position_on_map() -> Vector2:
    var eye := get_viewport().get_camera_3d()
    var offset := (eye.global_position if eye != null else observer.global_position)-rector.global_position
    return Vector2(RECTOR_ANCHOR.x - offset.z / NORTH_M,
        RECTOR_ANCHOR.y + offset.x / (LONGITUDE_M * cos(deg_to_rad(RECTOR_ANCHOR.x))))

func _map_entrance_travel(entry: Dictionary) -> bool:
    var id := String(entry.get("id", ""))
    if not _map_entrances.has(id):
        return false
    var canonical: Dictionary = _map_entrances[id]
    for key in ["lat","lon","complex"]:
        if entry.get(key) != canonical.get(key): return false
    get_tree().set_meta("city_below_jump",canonical.duplicate(true))
    get_tree().call_deferred("change_scene_to_file", "res://scenes/manhattan_preview.tscn")
    return true

func _close_route_picker(opened: bool) -> void:
    selection.map_open = opened
    if opened and selection.has_open_list():
        var previous: int = selection.saved_mouse_mode()
        selection.close_list()
        borough_map.remember_mouse_mode(previous)
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func begin_city_flight(at: Vector3) -> Vector3:
    if not built:
        return Vector3.INF
    if _flight_terrain == null:
        _flight_terrain = CityTerrain.new()
        _flight_terrain.name = "FlightTerrain"
        add_child(_flight_terrain)
        _flight_streets = StreetSurface.new()
        _flight_streets.name = "StreetCenterlines"
        _flight_terrain.add_child(_flight_streets)
        _flight_streets.setup(_terrain_project, _flight_terrain.ground_at)
    if not _flight_terrain.show_overview():
        return Vector3.INF
    var x_scale := cos(deg_to_rad(RECTOR_ANCHOR.x)) / cos(deg_to_rad(TERRAIN_ANCHOR.x))
    _flight_terrain.scale = Vector3(x_scale, 1, 1)
    var source_rector := _terrain_project(RECTOR_ANCHOR.x, RECTOR_ANCHOR.y)
    _flight_terrain.global_position = rector.global_position - Vector3(source_rector.x * x_scale, 0, source_rector.z)
    var anchor := _flight_land_near(_flight_terrain.to_local(at))
    if not anchor.is_finite():
        _flight_terrain.clear_surface()
        return Vector3.INF
    _flight_terrain.global_position.y = _station_surface_height(at) - anchor.y
    _flight_streets.build_near(anchor, 4)
    _flight_hidden.clear()
    _hide_flight_slab($"../Ground/Surface")
    for station in [$"../SouthFerry", rector]:
        for plaza: MeshInstance3D in station.get_node("Model").find_children("GEO-Plaza*", "MeshInstance3D", true, false):
            _hide_flight_slab(plaza)
    _is_city_flight = true
    return _flight_terrain.to_global(anchor) + Vector3.UP * 47.0

func end_city_flight() -> void:
    if not _is_city_flight:
        return
    _is_city_flight = false
    _flight_terrain.clear_surface()
    for slab: Node3D in _flight_hidden:
        if is_instance_valid(slab):
            slab.visible = _flight_hidden[slab]
    _flight_hidden.clear()

func city_flight_ground(at: Vector3) -> float:
    var local := _flight_terrain.to_local(at)
    var grade: float = _flight_terrain.ground_at(local.x, local.z)
    return _flight_terrain.global_position.y + (grade if is_finite(grade) else 0.0)

func _terrain_project(lat: float, lon: float) -> Vector3:
    return Vector3((lon - TERRAIN_ANCHOR.y) * LONGITUDE_M * cos(deg_to_rad(TERRAIN_ANCHOR.x)),
        0.0, -(lat - TERRAIN_ANCHOR.x) * NORTH_M)

func _flight_land_near(at: Vector3) -> Vector3:
    var y: float = _flight_terrain.ground_at(at.x, at.z)
    if is_finite(y):
        return Vector3(at.x, y, at.z)
    for radius in [8.0, 20.0, 36.0]:
        for ray in range(8):
            var angle := TAU * ray / 8.0
            var point := Vector2(at.x, at.z) + Vector2(cos(angle), sin(angle)) * float(radius)
            y = _flight_terrain.ground_at(point.x, point.y)
            if is_finite(y):
                return Vector3(point.x, y, point.y)
    return Vector3.INF

func _station_surface_height(at: Vector3) -> float:
    if _light_station < 2:
        return lerpf(14.55, 8.44, smoothstep(163.0, 465.0, -at.z))
    var ground_y := frames[_light_station].global_position.y
    var setting := environment_at(stops[_light_station]["sample"])
    if setting == "elevated":
        return ground_y - 6.0
    return ground_y - 1.0 if setting == "open" else ground_y + 7.0

func _hide_flight_slab(slab: Node3D) -> void:
    _flight_hidden[slab] = slab.visible
    slab.hide()

func is_map_open() -> bool:
    return borough_map.opened

func _meters(lat: float, lon: float, anchor: Dictionary) -> Vector3:
    var x: float = (lon - float(anchor["lon"])) * 111320.0 * cos(deg_to_rad(float(anchor["lat"])))
    var north: float = (lat - float(anchor["lat"])) * 111047.0
    return rector.position + Vector3(x, 0.0, -north)

func _curve(shape: Array, anchor: Dictionary) -> Curve3D:
    var forward := -rector.transform.basis.z
    var anchor_north := rector.transform * Vector3(0,0,-RECT_NORTH)
    var vertices := PackedVector3Array([anchor_north, anchor_north + forward*16.0])
    for coordinate: Array in shape:
        var p := _meters(coordinate[0], coordinate[1], anchor)
        if (p-anchor_north).dot(forward) < 24.0 and vertices.size() < 3:
            continue
        if p.distance_to(vertices[-1]) >= 2.0:
            vertices.append(p)
    var ending := (vertices[-1] - vertices[-2]).normalized()
    vertices.append(vertices[-1] + ending*82.0)
    var curve := Curve3D.new()
    curve.bake_interval = 1.4
    for i in vertices.size():
        var previous := vertices[maxi(0, i-1)]
        var following := vertices[mini(vertices.size()-1, i+1)]
        var at := vertices[i]
        var tangent := (following - previous).normalized()
        curve.add_point(at, -tangent*at.distance_to(previous)/3.0, tangent*at.distance_to(following)/3.0)
    return curve

func _mark_stations(profiles: Dictionary) -> void:
    stops[0]["sample"] = -2
    stops[1]["sample"] = -1
    var start := 0
    for i in range(2, stops.size()):
        var station: Dictionary = stops[i]
        var point := _meters(station["lat"], station["lon"], stops[1])
        var best := start
        var distance := INF
        for j in range(start,points.size()):
            var d := point.distance_squared_to(points[j])
            if d < distance:
                distance = d
                best = j
        station["sample"] = best
        var profile: Dictionary = profiles[station["id"]]
        station["offset"] = 3.65 if profile["form"] in ["island","mixed"] else SPREAD
        start = mini(best+1, points.size()-1)

func _fit_stations() -> void:
    offsets.resize(points.size())
    offsets.fill(SPREAD)
    for i in range(2,stops.size()):
        var sample: int = stops[i]["sample"]
        var location := points[sample]
        var forward := (points[mini(sample+18,points.size()-1)] - points[maxi(sample-18,0)]).normalized()
        for j in range(maxi(0,sample-39),mini(points.size(),sample+40)):
            var along := (j-sample)*STEP
            var influence := 1.0 - smoothstep(74.0,117.0,absf(along))
            points[j] = points[j].lerp(location+forward*along, influence)
            offsets[j] = lerpf(offsets[j],float(stops[i]["offset"]),influence)

func _grade_route() -> void:
    environments.resize(points.size())
    var valley: int = stops[24]["sample"]
    var cliff: int = stops[31]["sample"]
    for i in points.size():
        var low := (i-valley)*STEP
        var high := (i-cliff)*STEP
        var bridge := smoothstep(-590.0,-100.0,low)*(1.0-smoothstep(100.0,600.0,low))
        var ramp := smoothstep(-300.0,-78.0,high)*5.0 + smoothstep(80.0,550.0,high)*6.5
        points[i].y = bridge*13.0 + ramp
        if absf(low) < 150.0 or high >= 72.0:
            environments[i] = 2
        elif high >= -68.0:
            environments[i] = 1
    for i in range(2,stops.size()):
        stops[i]["elevation"] = points[stops[i]["sample"]].y

func environment_at(index: int) -> String:
    return ["tunnel","open","elevated"][environments[index]]

func offset_at(index: int) -> float:
    return offsets[index]

func _build_stations(profiles: Dictionary) -> void:
    frames.append($"../SouthFerry")
    frames.append(rector)
    for i in range(2, stops.size()):
        var station: Dictionary = stops[i]
        var profile: Dictionary = profiles[station["id"]]
        var sample: int = station["sample"]
        var forward := points[sample+1] - points[sample-1]
        forward.y = 0.0
        forward = forward.normalized()
        var right := forward.cross(Vector3.UP)
        var model: Node3D = Underground.new() if profile["environment"] == "tunnel" else Surface.new()
        model.name = "Stop_%s" % station["id"]
        sections.add_child(model)
        model.transform = Transform3D(Basis(right,Vector3.UP,-forward),points[sample])
        model.build(station,profile)
        frames.append(model)

func _station_lights() -> void:
    for slot in STATION_FILL_COUNT:
        var lamp := OmniLight3D.new()
        lamp.name = "StationFill%d" % (slot + 1)
        lamp.light_specular = .19
        lamp.omni_range = 7.8
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 12.0
        lamp.distance_fade_length = 5.0
        lamp.visible = false
        add_child(lamp)
        _station_fills.append(lamp)
    _station_spot.name = "StationShadow"
    _station_spot.rotation_degrees.x = -90.0
    _station_spot.spot_range = 7.3
    _station_spot.spot_angle = 57.0
    _station_spot.spot_angle_attenuation = 1.15
    _station_spot.light_energy = .66
    _station_spot.light_specular = .14
    _station_spot.shadow_enabled = true
    _station_spot.shadow_opacity = .58
    _station_spot.distance_fade_enabled = true
    _station_spot.distance_fade_begin = 9.0
    _station_spot.distance_fade_length = 4.0
    _station_spot.visible = false
    add_child(_station_spot)

func _process(delta: float) -> void:
    _update_fleet_map(delta)
    if _is_city_flight or _light_station < 2:
        return
    var camera := get_viewport().get_camera_3d()
    if camera:
        _move_station_lights(camera.global_position)

func _update_fleet_map(delta: float) -> void:
    if not built: return
    if borough_map.opened and _map_fleet == null:
        _map_fleet = MapServiceFeed.make_service(_preview_map_data)
        _map_outer_fleet = MapServiceFeed.make_service(MapServiceFeed.read_city())
    if _map_fleet != null:
        _map_fleet.advance(delta)
        _map_outer_fleet.advance(delta)
    _map_refresh_left -= delta
    if _map_refresh_left > 0.0: return
    _map_refresh_left = .19
    var rows: Array = []
    if borough_map.opened and _map_fleet != null:
        for record: Dictionary in _map_fleet.map_snapshot(false):
            if record["route"] != "1":
                rows.append(record)
        if borough_map.outer_services_visible:
            rows.append_array(MapServiceFeed.outer_markers(_map_outer_fleet))
    var cars: Array = observer.ride.cars
    if not cars.is_empty():
        var lead := cars[observer.ride.lead_index()] as Node3D
        var offset := lead.global_position - rector.global_position
        var lat := RECTOR_ANCHOR.x-offset.z/NORTH_M
        var lon := RECTOR_ANCHOR.y+offset.x/(LONGITUDE_M*cos(deg_to_rad(RECTOR_ANCHOR.x)))
        rows.append({"id":"line-one-demonstration","route":"1","color":"#D82233","lat":lat,"lon":lon})
    borough_map.set_train_positions(rows)

func _move_station_lights(eye: Vector3) -> void:
    var station := frames[_light_station]
    var local := station.to_local(eye)
    var focus := Vector2(local.x, local.z)
    if _last_light_focus.distance_squared_to(focus) < .64:
        return
    _last_light_focus = focus
    var fixtures: Array[Vector3] = []
    for origin: Vector3 in station.lamp_origins():
        if absf(origin.z - local.z) <= 12.25:
            fixtures.append(origin)
    fixtures.sort_custom(func(a: Vector3, b: Vector3) -> bool:
        return a.distance_squared_to(local) < b.distance_squared_to(local))

    var indoors := station is Underground
    var construction: String = station.get_meta("construction", "")
    var tint := Color("#f9f4e9") if construction == "modern" else Color("#ffefd8")
    if construction in ["vault", "deep"]:
        tint = Color("#ffeacb")
    for slot in _station_fills.size():
        var lamp := _station_fills[slot]
        lamp.visible = slot < fixtures.size()
        if lamp.visible:
            lamp.global_position = station.to_global(fixtures[slot])
            lamp.light_color = tint
            lamp.light_energy = (1.42 + .12 * cos(fixtures[slot].z * .19)) if indoors else .39

    _station_spot.visible = indoors and not fixtures.is_empty()
    if _station_spot.visible:
        _station_spot.global_position = station.to_global(fixtures[0] + Vector3.DOWN * .035)
        _station_spot.light_color = tint

func station_daylight_at(eye: Vector3) -> float:
    if _is_city_flight:
        return 1.0
    if _light_station < 2:
        return -1.0
    var local := frames[_light_station].to_local(eye)
    var center := int(stops[_light_station]["sample"]) - roundi(local.z / STEP)
    var outdoor_samples := 0
    for step in range(-4, 5):
        if environments[clampi(center + step, 0, environments.size() - 1)] != 0:
            outdoor_samples += 1
    return outdoor_samples / 9.0

func go_to(index: int) -> void:
    if not built or index < 0 or index >= stops.size():
        return
    station_index = index
    selection.set_current_station(index)
    observer.hud.route_walk = index >= 2
    if index < 2:
        observer.jump_to(index+1)
        return
    var frame := frames[index]
    var spawn := Vector3((float(stops[index]["offset"])+2.90),1.142,0.0)
    if frame.has_method("walk_spawn"):
        spawn = frame.walk_spawn(1)
    elif frame.has_method("spawn_local"):
        spawn = frame.spawn_local() + Vector3.UP*0.05
    if observer.ride.active:
        observer.ride.leave_controls()
        observer.camera.make_current()
    observer.enter_route_station(frame,spawn,String(stops[index]["name"]))
    _light_station = index
    _last_light_focus = Vector2(INF, INF)
    _move_station_lights(observer.camera.global_position)

func clear_station() -> void:
    _light_station = -1
    for lamp in _station_fills:
        lamp.hide()
    _station_spot.hide()
