extends Node3D
## Route reference, not a reconstruction of surveyed track switches or facilities.
signal network_ready
const Evidence := preload("res://scripts/manhattan/evidence.gd")
const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const MapSelector := preload("res://scripts/manhattan/network_selector.gd")
const TrackBuilder := preload("res://scripts/manhattan/network_tracks.gd")
const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const TrainService := preload("res://scripts/manhattan/network_service.gd")
const TrainDraw := preload("res://scripts/manhattan/network_train_visuals.gd")
const CityTerrain := preload("res://scripts/manhattan/manhattan_terrain.gd")
const StreetSurface := preload("res://scripts/manhattan/street_surface.gd")
const WALK_VIEW := 1800.0
const NETWORK := "res://data/manhattan_network.json"
const CAPE := Vector2(40.70078,-74.01419)
const PLATFORM_Y := 1.09
const EYE := 1.64
const DEMO := "res://scenes/line_1_stations.tscn"
const FAMILIES := {
    "1":0.0, "2":0.0, "3":0.0, "4":-6.0, "5":-6.0, "6":-6.0, "6X":-6.0,
    "7":-18.0, "7X":-18.0, "GS":-1.0,
    "A":-6.0,"C":-6.0,"E":-6.0, "B":-12.0,"D":-12.0,"F":-12.0,"FX":-12.0,"M":-12.0,
    "G":-12.0, "J":-2.0,"Z":-2.0,"L":-13.0,
    "N":-5.0,"Q":-5.0,"R":-5.0,"W":-5.0
}
const ELEVATED_ONE := ["116","108","107","106","104","103","101"]

var stops: Array = []
var lines: Array = []
var official_transfers: Array = []
var by_id := {}
var placements: Array[Transform3D] = []
var loaded_complex := ""
var members := Node3D.new()
var overview_art := Node3D.new()
var atlas_trains: MultiMesh
var track_mesh := TrackBuilder.new()
var traffic := TrainService.new()
var train_draw := TrainDraw.new()
var terrain := CityTerrain.new()
var street_paving := StreetSurface.new()
var street_data_ready := false
var street_active := false
var street_foot_y := 0.0
var street_jump_speed := 0.0
var map_train_timer := 0.0
var last_fleet_view := false
var selector := MapSelector.new()
var borough_map := BoroughMap.new()
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var view_camera := Camera3D.new()
var world_environment: Environment
var daylight: DirectionalLight3D
var passage_fill: OmniLight3D
var exit_outdoors := false
var current_index := -1
var network_built := false
var overview_center := Vector3.ZERO
var overview_span := 25500.0
var station_nodes := {}
var corridor_count := 0
var track_ready := false
var active_passage: Node3D
var transfer_destination := -1
var transfer_offset := Vector3.ZERO
var transfer_hud := Label.new()
var transfer_menu := PopupMenu.new()
var exit_preview: Node3D
var exit_menu := PopupMenu.new()
var exit_options: Array[Dictionary] = []
var chosen_exit: Dictionary = {}
var transfer_targets: Array[int] = []
var prior_mouse := Input.MOUSE_MODE_VISIBLE
var neighbors: Dictionary[int,Array] = {}
var evidence := Evidence.new()
var widening_cells: Dictionary[Vector2i,Array] = {}


func _ready() -> void:
    members.name = "WalkableComplex"
    add_child(members)
    overview_art.name = "ManhattanAtlas"
    add_child(overview_art)
    track_mesh.name = "ManhattanTracks"
    add_child(track_mesh)
    track_mesh.hide()
    terrain.name = "ManhattanGround"
    add_child(terrain)
    terrain.clear_surface()
    street_paving.name = "StreetCenterlines"
    terrain.add_child(street_paving)
    street_paving.hide()
    train_draw.name = "RunningTrains"
    add_child(train_draw)
    _make_world()
    _make_observer()
    _load_network.call_deferred()

func _load_network() -> void:
    if not FileAccess.file_exists(NETWORK):
        push_error("Missing Manhattan subway dataset")
        return
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(NETWORK))
    if not raw is Dictionary: return
    stops = raw.get("stations", [])
    lines = raw.get("lines", [])
    official_transfers = raw.get("transfers", [])
    # The paid South Ferry–Whitehall connection is documented but missing from GTFS timings.
    official_transfers.append({"from":"142","to":"R27","kind":"paid"})
    # The architect's public as-built project verifies the separate cross-complex
    # S-to-Bryant Park east connector; this does not add a direct S-to-7 corridor.
    official_transfers.append({"from":"902","to":"D16","kind":"paid","documented_cross_complex":true})
    if stops.is_empty() or lines.is_empty(): return
    evidence.load_all()
    _locate_stations()
    _put_widenings_in_cells()
    _index_transfers()
    traffic.build(lines,stops,project,route_level,_platform_axis,_local_spacing,_platform_lead,_allows_track_span)
    _draw_map()
    add_child(selector)
    selector.setup(stops, select_station, show_overview, return_to_line_one)
    _build_transfer_controls()
    add_child(borough_map)
    borough_map.setup(lines,stops,position_on_map)
    if borough_map.has_method("set_evidence"):
        borough_map.set_evidence(evidence.entries,evidence.profiles)
    _refresh_train_maps()
    show_overview()
    network_built = true
    network_ready.emit()

func _process(delta: float) -> void:
    if not network_built: return
    traffic.advance(delta)
    map_train_timer += delta
    if map_train_timer >= .17:
        map_train_timer = fmod(map_train_timer,.17)
        _refresh_train_maps()
    var track_view := current_index >= 0 and not is_instance_valid(active_passage) and not is_instance_valid(exit_preview) and not street_active
    if not track_view:
        if last_fleet_view:
            train_draw.clear()
        last_fleet_view = false
        return
    var visible_routes: Array = stops[current_index]["routes"]
    var candidates: Array = traffic.sample_near(body.global_position,WALK_VIEW,4.8,visible_routes)
    var visible_trains: Array[Dictionary] = []
    var deck_y := placements[current_index].origin.y
    for row: Dictionary in candidates:
        var train_at: Vector3 = row["position"]
        var delta_y := absf(train_at.y-deck_y)
        if row.get("route","") in visible_routes and delta_y < 6.0:
            visible_trains.append(row)
    train_draw.update_trains(visible_trains,camera.global_position)
    last_fleet_view = true

func _refresh_train_maps() -> void:
    var rows := traffic.map_snapshot(false)
    borough_map.set_train_positions(rows)
    if current_index >= 0 or atlas_trains == null: return
    var count := mini(rows.size(),atlas_trains.instance_count)
    var diamond := Basis(Vector3.UP,PI*.25)
    for i in count:
        var row: Dictionary = rows[i]
        var position: Vector3 = row["position"]
        position.y = 236.0
        atlas_trains.set_instance_transform(i,Transform3D(diamond,position))
        atlas_trains.set_instance_color(i,Color.from_string(String(row["color"]),Color("#f8eaca")))
    atlas_trains.visible_instance_count = count

func project(lat: float, lon: float) -> Vector3:
    return Vector3((lon-CAPE.y)*111320.0*cos(deg_to_rad(CAPE.x)),0.0,
        -(lat-CAPE.x)*111047.0)

func position_on_map() -> Vector2:
    if current_index < 0:
        var saved: Variant = get_tree().get_meta("manhattan_origin",Vector2(NAN,NAN))
        return saved if saved is Vector2 else Vector2(NAN,NAN)
    var at := body.global_position-transfer_offset
    if is_instance_valid(exit_preview):
        var marker: Vector3 = exit_preview.physical_street_position()
        at = exit_preview.source_street_position() if body.global_position.distance_to(marker) < 4.0 else placements[current_index].origin
    var position := Vector2(CAPE.x-at.z/111047.0,
        CAPE.y+at.x/(111320.0*cos(deg_to_rad(CAPE.x))))
    get_tree().set_meta("manhattan_origin",position)
    return position


func _grade_detail(lat: float, route_id: String) -> float:
    # Game approach lengths keep documented level ordering without a vertical kink.
    var rise := 0.0
    if route_id == "1":
        var distance := absf(lat-40.840556)*111047.0
        rise -= 12.0*(1.0-smoothstep(99.0,545.0,distance))
    elif track_mesh._family(route_id) == "6 Av":
        var distance := absf(lat-40.732338)*111047.0
        rise -= 1.42*(1.0-smoothstep(100.0,245.0,distance))
    return rise

func route_level(lat: float, _lon: float, route_id: String) -> float:
    if route_id == "1":
        var valley := smoothstep(40.8121,40.8145,lat)*(1.0-smoothstep(40.8162,40.8202,lat))
        return 12.0*valley + 10.0*smoothstep(40.8594,40.8635,lat) + _grade_detail(lat,route_id)
    return float(FAMILIES.get(route_id,0.0)) + _grade_detail(lat,route_id)

func _locate_stations() -> void:
    var geometry := {}
    for line: Dictionary in lines:
        var paths: Array[PackedVector3Array] = []
        for source: Array in line["paths"]:
            var path := PackedVector3Array()
            for ll: Array in source:
                path.append(project(ll[0],ll[1]))
            if path.size() > 1: paths.append(path)
        geometry[String(line["id"])] = paths
    for i in stops.size():
        var station: Dictionary = stops[i]
        by_id[String(station["id"])] = i
        var position := project(station["lat"],station["lon"])
        var nearest := position
        var forward := Vector3.FORWARD
        var best := INF
        var chosen_route := ""
        var chosen_span := 0
        var chosen_shape := PackedVector3Array()
        for route: String in station["routes"]:
            for path: PackedVector3Array in geometry.get(route, []):
                for j in range(1,path.size()):
                    var a := path[j-1]
                    var b := path[j]
                    if a.distance_squared_to(b) < .01: continue
                    var on_segment := Geometry3D.get_closest_point_to_segment(position,a,b)
                    var d := on_segment.distance_squared_to(position)
                    if d >= best: continue
                    best = d
                    nearest = on_segment
                    forward = (b-a).normalized()
                    chosen_route = route
                    chosen_span = j
                    chosen_shape = path
        if not chosen_shape.is_empty():
            forward = _station_forward(chosen_shape,chosen_span,nearest,forward)
        if best > 10000.0: nearest = position
        if chosen_route.is_empty() and not station["routes"].is_empty():
            chosen_route = String(station["routes"][0])
        var id := String(station["id"])
        var level: Dictionary = evidence.public_levels.get(id,{})
        var baseline := route_level(station["lat"],station["lon"],chosen_route)
        station["rail_baseline"] = baseline
        station["ground_navd88_m"] = evidence.ground_by_station.get(id,NAN)
        nearest.y = baseline
        station["preview_route"] = chosen_route
        station["anchor_delta_m"] = Vector2(nearest.x-position.x,nearest.z-position.z).length()
        station["environment"] = String(level.get("environment",
            "elevated" if chosen_route == "1" and id in ELEVATED_ONE else "open" if id == "109" else "tunnel"))
        placements.append(Transform3D(Basis(forward.cross(Vector3.UP),Vector3.UP,-forward),nearest))

func _station_forward(path: PackedVector3Array, span: int, station: Vector3, fallback: Vector3) -> Vector3:
    var before := path[span-1]
    var after := path[span]
    var p := span-1
    while p > 0 and before.distance_to(station) < 20.0:
        p -= 1
        before = path[p]
    p = span
    while p+1 < path.size() and after.distance_to(station) < 20.0:
        p += 1
        after = path[p]
    var direction := after-before
    direction.y = 0.0
    return direction.normalized() if direction.length_squared() > 5.0 else fallback

func street_level(index: int, entry: Dictionary = {}) -> float:
    var station: Dictionary = stops[index]
    var level: Dictionary = evidence.public_levels.get(station["id"],{})
    var deck := placements[index].origin.y + PLATFORM_Y
    var environment := String(station["environment"])
    var reference_gap := -7.0 if environment == "elevated" else 0.0 if environment == "open" else 7.0
    reference_gap = float(level.get("model_street_from_platform_m",reference_gap))
    var ground := float(station.get("ground_navd88_m",NAN))
    var here := float(entry.get("ground_navd88_m",NAN))
    var delta := here-ground if is_finite(here) and is_finite(ground) else 0.0
    # Ground variation is measured; the missing platform datum stays a game estimate.
    var gap := reference_gap + delta
    if environment == "tunnel" and not level.get("keep_street_difference",false):
        gap = maxf(2.0,gap)
    elif environment == "elevated":
        gap = minf(-2.0,gap)
    return deck + gap

func _put_widenings_in_cells() -> void:
    widening_cells.clear()
    for i in stops.size():
        var station: Dictionary = stops[i]
        var form := evidence.used_form(String(station["id"]))
        var transform := placements[i]
        var center := transform.origin
        var cell := Vector2i(floori(center.x/230.0),floori(center.z/230.0))
        var is_island: bool = form == "island" and String(station["environment"]) == "tunnel"
        var route := String(station["preview_route"])
        var preset := _finish(station)
        var default_m := 166.0 if route.is_valid_int() else 182.0
        var half := .5 * clampf(float(preset.get("platform_m",default_m)),145.0,187.0)
        var baseline := float(station["rail_baseline"])
        var rule := [transform,track_mesh._family(route),is_island,half,baseline,String(station["id"])]
        for x in range(-1,2):
            for z in range(-1,2):
                var bin := cell+Vector2i(x,z)
                if not widening_cells.has(bin): widening_cells[bin] = []
                widening_cells[bin].append(rule)

func _nearest_rule(point: Vector3, family: String, across: float, along: float, aligned := false) -> Array:
    var cell := Vector2i(floori(point.x/230.0),floori(point.z/230.0))
    var best := INF
    var result: Array = []
    for rule: Array in widening_cells.get(cell,[]):
        if rule[1] != family: continue
        var transform: Transform3D = rule[0]
        var local := transform.affine_inverse() * point
        var baseline: float = rule[4]
        var rail_y := minf(absf(point.y-baseline),absf(local.y)) if aligned else absf(point.y-baseline)
        if absf(local.x) > across or rail_y > 2.45 or absf(local.z) > along: continue
        var distance := absf(local.x)*3.2+absf(local.z)*.18
        if distance >= best: continue
        best = distance
        result = [transform,local,rule[2],rule[3],baseline,rule[5]]
    return result

func _local_spacing(point: Vector3, family: String) -> float:
    var rule := _nearest_rule(point,family,5.2,170.0,true)
    if rule.is_empty() or not rule[2]: return 1.905
    var local: Vector3 = rule[1]
    var half: float = rule[3]
    return lerpf(1.905,3.75,1.0-smoothstep(half,half+65.0,absf(local.z)))

func _platform_axis(point: Vector3, family: String) -> Vector3:
    var rule := _nearest_rule(point,family,48.0 if family == "GS" else 37.0,174.0)
    if rule.is_empty(): return point
    var transform: Transform3D = rule[0]
    var local: Vector3 = rule[1]
    var half: float = rule[3]
    var terminal := String(rule[5]) == "902"
    var full_width := 37.0 if terminal else 26.0
    var capture_width := 48.0 if terminal else 37.0
    var amount := (1.0-smoothstep(half,half+69.0,absf(local.z))) * (1.0-smoothstep(full_width,capture_width,absf(local.x)))
    local.x *= 1.0-amount
    local.y *= 1.0-amount
    return transform*local

func _platform_lead(point: Vector3, family: String, outward: Vector3) -> Vector3:
    var rule := _nearest_rule(point,family,23.0,85.0)
    if rule.is_empty(): return point
    var transform: Transform3D = rule[0]
    var local: Vector3 = rule[1]
    var direction := outward.dot(transform.basis.z)
    if absf(direction) < .35 or absf(local.z) > float(rule[3])-3.0: return point
    var position_at_end := transform*Vector3(0,0,signf(direction)*float(rule[3]))
    position_at_end.y = point.y
    return position_at_end

func _allows_track_span(a: Vector3, b: Vector3, family: String) -> bool:
    # A source path snapping between axes must not draw a rail across a deck.
    if family == "Broadway":
        return _stays_along_platform(a,b,"R23") and _stays_along_platform(a,b,"Q01")
    if family == "Broadway–7 Av":
        return _stays_along_platform(a,b,"119")
    return true

func _stays_along_platform(a: Vector3, b: Vector3, station_id: String) -> bool:
    if not by_id.has(station_id): return true
    var frame := placements[by_id[station_id]].affine_inverse()
    var from := frame*a
    var to := frame*b
    if minf(absf(from.y),absf(to.y)) > .9: return true
    if minf(from.z,to.z) > 93.0 or maxf(from.z,to.z) < -93.0: return true
    if minf(from.x,to.x) > 9.0 or maxf(from.x,to.x) < -9.0: return true
    var delta := to-from
    return absf(delta.x) <= maxf(.35,absf(delta.z)*.44)

func _make_world() -> void:
    world_environment = Environment.new()
    world_environment.background_mode = Environment.BG_COLOR
    world_environment.background_color = Color("#13242f")
    world_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    world_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    var world_env := WorldEnvironment.new()
    world_env.environment = world_environment
    add_child(world_env)
    daylight = DirectionalLight3D.new()
    daylight.rotation_degrees = Vector3(-48,-34,0)
    daylight.light_energy = .66
    daylight.shadow_enabled = false
    add_child(daylight)
    passage_fill = OmniLight3D.new()
    passage_fill.light_energy = .52
    passage_fill.omni_range = 10.0
    passage_fill.light_color = Color("#ffedcf")
    passage_fill.visible = false
    add_child(passage_fill)
    _scene_lighting(true)

func _scene_lighting(outside: bool, path := false) -> void:
    daylight.visible = outside
    daylight.light_energy = .66
    passage_fill.light_energy = .52
    world_environment.background_color = Color("#13242f") if outside else Color("#090b0e")
    world_environment.ambient_light_color = Color("#dce8f1") if outside else Color("#e0e0d2")
    world_environment.ambient_light_energy = .66 if outside else .32 if path else .18
    passage_fill.visible = path

func _make_observer() -> void:
    body.name = "ManhattanObserver"
    body.collision_layer = 0
    body.collision_mask = 1
    body.floor_snap_length = .21
    body.floor_max_angle = deg_to_rad(49)
    add_child(body)
    var shape := CapsuleShape3D.new()
    shape.height = 1.77
    shape.radius = .26
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position.y = .885
    body.add_child(collider)
    camera.position.y = EYE
    camera.near = .10
    camera.far = WALK_VIEW
    camera.fov = 64.0
    body.add_child(camera)
    view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    view_camera.near = 3.0
    view_camera.far = 51000.0
    add_child(view_camera)
    view_camera.make_current()

func _draw_map() -> void:
    var lo := Vector3(INF,0,INF)
    var hi := Vector3(-INF,0,-INF)
    for station in stops:
        var at := project(station["lat"],station["lon"])
        lo.x = minf(lo.x,at.x)
        lo.z = minf(lo.z,at.z)
        hi.x = maxf(hi.x,at.x)
        hi.z = maxf(hi.z,at.z)
    overview_center = (lo+hi)*.5
    overview_span = maxf(hi.z-lo.z,hi.x-lo.x)*1.12
    var marks := MultiMesh.new()
    marks.transform_format = MultiMesh.TRANSFORM_3D
    var dot := CylinderMesh.new()
    dot.top_radius = 62.0
    dot.bottom_radius = 62.0
    dot.radial_segments = 10
    dot.height = 5.0
    dot.material = _flat(Color("#f5f0d7"))
    marks.mesh = dot
    marks.instance_count = stops.size()
    for i in stops.size():
        var station: Dictionary = stops[i]
        var p := project(station["lat"],station["lon"]) + Vector3.UP*218.0
        marks.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
    var pins := MultiMeshInstance3D.new()
    pins.multimesh = marks
    pins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    overview_art.add_child(pins)
    atlas_trains = MultiMesh.new()
    atlas_trains.transform_format = MultiMesh.TRANSFORM_3D
    atlas_trains.use_colors = true
    var marker := BoxMesh.new()
    marker.size = Vector3(86,5,86)
    var marker_mat := _flat(Color.WHITE)
    marker_mat.vertex_color_use_as_albedo = true
    marker.material = marker_mat
    atlas_trains.mesh = marker
    atlas_trains.instance_count = 300
    atlas_trains.visible_instance_count = 0
    var moving := MultiMeshInstance3D.new()
    moving.name = "AtlasTrainMarkers"
    moving.multimesh = atlas_trains
    moving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    overview_art.add_child(moving)
    var order := 0
    for line: Dictionary in lines:
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        surface.set_material(_flat(Color.from_string(String(line["color"]),Color("#a8aeb0"))))
        for path: Array in line["paths"]:
            for j in range(1,path.size()):
                var a := project(path[j-1][0],path[j-1][1]) + Vector3.UP*(125.0+order*2)
                var b := project(path[j][0],path[j][1]) + Vector3.UP*(125.0+order*2)
                var d := (b-a).normalized().cross(Vector3.UP)*46.0
                for p in [a-d,a+d,b+d,a-d,b+d,b-d]: surface.add_vertex(p)
        var mesh := MeshInstance3D.new()
        mesh.mesh = surface.commit()
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        overview_art.add_child(mesh)
        order += 1

func _flat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    return material

func show_overview() -> void:
    _remove_passage()
    _leave_street()
    terrain.show_overview()
    current_index = -1
    transfer_hud.hide()
    overview_art.show()
    track_mesh.hide()
    members.hide()
    _scene_lighting(true)
    view_camera.position = overview_center + Vector3.UP*31000.0
    view_camera.rotation_degrees = Vector3(-90,0,0)
    view_camera.size = overview_span
    view_camera.make_current()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if selector.is_node_ready():
        selector.set_current_station(-1)

func select_station(index: int) -> void:
    if index < 0 or index >= stops.size(): return
    _remove_passage()
    _leave_street()
    var station: Dictionary = stops[index]
    var key := _complex_key(station)
    if not track_ready:
        track_mesh.build(lines,project,route_level,_local_spacing,_platform_axis,_platform_lead,_allows_track_span)
        track_ready = true
    if loaded_complex != key:
        _make_complex(key)
    var model := station_nodes[index] as Node3D
    for other: int in station_nodes:
        var nearby: Node3D = station_nodes[other]
        nearby.visible = other == index
        nearby.set_lighting_active(other == index)
        nearby.process_mode = Node.PROCESS_MODE_INHERIT if other == index else Node.PROCESS_MODE_DISABLED
    current_index = index
    body.global_position = model.to_global(model.walk_spawn(1) + Vector3.UP*.044)
    body.global_rotation = model.global_rotation
    body.velocity = Vector3.ZERO
    camera.rotation = Vector3(deg_to_rad(-5.0),0,0)
    camera.make_current()
    members.show()
    track_mesh.show()
    overview_art.hide()
    selector.set_current_station(index)
    transfer_hud.show()
    _update_transfer_hint()
    var outside: bool = station["environment"] != "tunnel"
    _scene_lighting(outside)
    if outside:
        _show_station_ground(index)



func _show_station_ground(index: int) -> void:
    var scene_anchor := placements[index].origin
    var surface_y := street_level(index)
    var options := public_exits(index)
    if not options.is_empty():
        scene_anchor = options[0]["point"]
        surface_y = street_level(index,options[0])
    var sill := Vector3(scene_anchor.x,surface_y,scene_anchor.z)
    var frame: Transform3D = placements[index]
    var model := station_nodes[index] as Node3D
    var half := .5*float(model.get_meta("platform_length_m",166.0))+8.0
    terrain.show_station_ground(sill,sill,frame,half,6.8)
    world_environment.background_color = Color("#67828e")

func _leave_street() -> void:
    street_active = false
    street_paving.hide()
    street_jump_speed = 0.0
    body.collision_mask = 1
    terrain.clear_surface()

func _surface_landmark(at: Vector3) -> Vector3:
    var value := terrain.ground_at(at.x,at.z)
    if is_finite(value):
        return Vector3(at.x,value,at.z)
    for radius in [3.0,6.0,12.0,18.0,24.0]:
        for heading in 12:
            var turn := TAU*float(heading)/12.0
            var point := Vector2(at.x,at.z)+Vector2(cos(turn),sin(turn))*float(radius)
            value = terrain.ground_at(point.x,point.y)
            if is_finite(value): return Vector3(point.x,value,point.y)
    return Vector3.INF

func enter_street() -> bool:
    if current_index < 0 or street_active or is_instance_valid(active_passage): return false
    var landmark: Vector3
    if is_instance_valid(exit_preview):
        var marker: Vector3 = exit_preview.physical_street_position()
        if body.global_position.distance_to(marker) > 5.2: return false
        landmark = exit_preview.source_street_position()
    elif stops[current_index]["environment"] != "tunnel":
        landmark = placements[current_index].origin
        var exits := public_exits(current_index)
        if not exits.is_empty():
            landmark = exits[0]["point"]
    else:
        return false
    var at := _surface_landmark(landmark)
    if not at.is_finite(): return false
    _remove_passage()
    street_active = true
    street_foot_y = at.y
    street_jump_speed = 0.0
    track_mesh.hide()
    members.hide()
    body.collision_mask = 0
    terrain.show_overview()
    if not street_data_ready:
        street_paving.setup(project,terrain.ground_at)
        street_data_ready = true
    street_paving.show()
    street_paving.build_near(at,2)
    body.global_position = at + Vector3.UP*.026
    body.velocity = Vector3.ZERO
    camera.rotation.x = deg_to_rad(-6.0)
    _scene_lighting(true)
    world_environment.background_color = Color("#67828e")
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()
    return true

func _walk_surface(delta: float, wish: Vector2, jumping: bool) -> void:
    var movement := body.global_basis * Vector3(wish.x,0.0,wish.y).normalized()*4.1*delta
    var at := body.global_position
    var target := Vector2(at.x+movement.x,at.z+movement.z)
    var ground := terrain.ground_at(target.x,target.y)
    if is_finite(ground) and absf(ground-street_foot_y) / maxf(.03,movement.length()) < 2.4:
        at.x = target.x
        at.z = target.y
        street_foot_y = ground
    var height := maxf(at.y-street_foot_y-.026,0.0)
    if height <= .005 and jumping: street_jump_speed = 4.1
    if height > .005 or street_jump_speed > 0.0:
        street_jump_speed -= 17.0*delta
        height = maxf(0.0,height+street_jump_speed*delta)
    if height <= .005 and street_jump_speed < 0.0: street_jump_speed = 0.0
    body.global_position = Vector3(at.x,street_foot_y+.026+height,at.z)

func _complex_key(station: Dictionary) -> String:
    var key: String = str(station.get("complex",""))
    if key.is_empty() or key in ["0","null"]: return "stop:"+String(station["id"])
    return key

func _make_complex(key: String) -> void:
    for old in members.get_children():
        members.remove_child(old)
        old.queue_free()
    station_nodes.clear()
    corridor_count = 0
    loaded_complex = key
    var roster: Array[int] = []
    for i in stops.size():
        if _complex_key(stops[i]) == key: roster.append(i)
    # Any member of a multi-platform complex can be the source of the documented link.
    for i in roster.duplicate():
        for other in available_transfers(i):
            if other not in roster: roster.append(other)
    for i in roster:
        var station: Dictionary = stops[i]
        var model := StationKit.new()
        model.name = "Station_%s" % station["id"]
        members.add_child(model)
        model.transform = placements[i]
        model.set_lighting_active(false)
        model.build(station,_finish(station))
        _attach_station_evidence(model,station)
        station_nodes[i] = model
    var accounted := {}
    for i in roster:
        for j in available_transfers(i):
            var edge := Vector2i(mini(i,j),maxi(i,j))
            if j in roster and not accounted.has(edge):
                corridor_count += 1
                accounted[edge] = true
    for i in roster:
        if not available_transfers(i).is_empty():
            _close_concourse_lip(station_nodes[i])

func _finish(station: Dictionary) -> Dictionary:
    var id := String(station["id"])
    var route := String(station["preview_route"])
    var style := "irt" if route in ["1","2","3","4","5","6","6X","GS"] else "ind" if route in ["A","B","C","D","E","F","FX","M"] else "bmt"
    if id in ["Q03","Q04","Q05","Q06","Q07","R27","138"]:
        style = "modern"
    if id in ["112","111","110","A09","B06","R60"]:
        style = "vault"
    var factual := evidence.verified_profile(id)
    var candidate_style := evidence.style_name(String(factual.get("style","")))
    if not candidate_style.is_empty(): style = candidate_style
    if station["environment"] != "tunnel": style = "elevated"
    var form := evidence.used_form(id)
    var result := {"style":style,"finish":style,"form":form,"environment":station["environment"],
        "through_offset":3.75 if form == "island" and station["environment"] == "tunnel" else 1.905}
    if factual.has("color"):
        result["color"] = factual["color"]
    var detail := String(factual.get("detail","")).to_lower()
    if "column-free" in detail or "column free" in detail:
        result["column_free"] = true
    if "no continuous" in detail or "rather than a full-length" in detail or "no full-length" in detail:
        result["continuous_band"] = false
    if factual.has("tracks"):
        result["tracks"] = factual["tracks"]
    if factual.has("length_m") and float(factual["length_m"]) > 0.0:
        result["platform_m"] = factual["length_m"]
    return result

func _attach_station_evidence(model: Node3D, station: Dictionary) -> void:
    var entries: Array = evidence.entrances_by_complex.get(String(station["complex"]),[])
    var profile := evidence.verified_profile(String(station["id"]))
    model.set_meta("official_entry_count",entries.size())
    model.set_meta("architecture_evidence",profile.get("confidence","reference_only"))

func _landing(model: Node3D) -> Vector3:
    if model.has_method("transfer_landing"):
        return model.to_global(model.transfer_landing())
    return model.to_global(model.walk_spawn(1)+Vector3.FORWARD*17.0)

func _index_transfers() -> void:
    for edge: Dictionary in official_transfers:
        var a: int = by_id.get(String(edge.get("from","")), -1)
        var b: int = by_id.get(String(edge.get("to","")), -1)
        if a < 0 or b < 0 or a == b or edge.get("kind") != "paid": continue
        if _complex_key(stops[a]) != _complex_key(stops[b]) and not edge.get("documented_cross_complex",false): continue
        if not neighbors.has(a): neighbors[a] = []
        if not neighbors.has(b): neighbors[b] = []
        if b not in neighbors[a]: neighbors[a].append(b)
        if a not in neighbors[b]: neighbors[b].append(a)

func available_transfers(index: int) -> Array[int]:
    var results: Array[int] = []
    results.assign(neighbors.get(index,[]))
    results.sort()
    return results

func _close_concourse_lip(model: Node3D) -> void:
    var stop := StaticBody3D.new()
    stop.name = "TransferThreshold"
    model.add_child(stop)
    var landing: Vector3 = model.transfer_landing()
    stop.position = landing+Vector3(.34,.72,0)
    var shape_form := String(model.get_meta("station_form","side"))
    var barrier := BoxShape3D.new()
    barrier.size = Vector3(.10,1.44,2.25)
    var collision := CollisionShape3D.new()
    collision.shape = barrier
    if shape_form not in ["island","dual"]: stop.add_child(collision)
    else: collision.free()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(.08,.99,2.22)
    mesh.material = _flat(Color("#253b45"))
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    if shape_form not in ["island","dual"]: stop.add_child(visual)
    else: visual.free()
    var sign := Label3D.new()
    sign.text = "E   TRANSFER"
    sign.position = Vector3(-.052,.32,0)
    sign.rotation.y = -PI*.5
    sign.font_size = 30
    sign.pixel_size = .008
    stop.add_child(sign)

func _build_transfer_controls() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 11
    add_child(layer)
    var controls := Control.new()
    controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(controls)
    controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    transfer_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    transfer_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    transfer_hud.anchor_right = 1.0
    transfer_hud.anchor_top = 1.0
    transfer_hud.anchor_bottom = 1.0
    transfer_hud.offset_top = -52.0
    transfer_hud.offset_bottom = -18.0
    transfer_hud.add_theme_color_override("font_shadow_color",Color("#111820"))
    transfer_hud.add_theme_constant_override("shadow_offset_x",1)
    transfer_hud.add_theme_constant_override("shadow_offset_y",2)
    controls.add_child(transfer_hud)
    layer.add_child(transfer_menu)
    transfer_menu.id_pressed.connect(func(id: int):
        if id >= 0 and id < transfer_targets.size():
            start_transfer(transfer_targets[id]))
    transfer_menu.popup_hide.connect(func():
        if not is_instance_valid(active_passage): Input.mouse_mode = prior_mouse)
    layer.add_child(exit_menu)
    exit_menu.id_pressed.connect(func(id: int):
        if id >= 0 and id < exit_options.size() and start_exit(exit_options[id]):
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
    exit_menu.popup_hide.connect(func():
        if not is_instance_valid(exit_preview): Input.mouse_mode = prior_mouse)

func public_exits(index: int) -> Array[Dictionary]:
    if index < 0 or index >= stops.size(): return []
    var station: Dictionary = stops[index]
    var entries: Array = evidence.entrances_by_complex.get(String(station["complex"]),[])
    var options := PublicExit.nearest(station,entries,project,entries.size())
    options.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        var a_match: bool = a.get("stop_id","") == station["id"]
        var b_match: bool = b.get("stop_id","") == station["id"]
        if a_match != b_match: return a_match
        return float(a["distance_m"]) < float(b["distance_m"])
    )
    return options

func _exit_key() -> void:
    if street_active:
        select_station(current_index)
        return
    if is_instance_valid(exit_preview):
        var points: PackedVector3Array = exit_preview.walk_points()
        if body.global_position.distance_to(points[0]) < 3.2 or body.global_position.distance_to(points[-1]) < 3.2:
            select_station(current_index)
        return
    if is_instance_valid(active_passage): return
    exit_options = public_exits(current_index)
    if exit_options.is_empty(): return
    prior_mouse = Input.mouse_mode
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    exit_menu.clear()
    exit_menu.add_separator("Официальные точки MTA · путь под землёй схематичен")
    for i in exit_options.size():
        var option: Dictionary = exit_options[i]
        var suffix := "" if option.get("stop_id","") == stops[current_index]["id"] else " · общий комплекс"
        exit_menu.add_item(PublicExit.label_for(option)+suffix,i)
    exit_menu.popup_centered(Vector2i(444,0))

func start_exit(entry: Dictionary) -> bool:
    if current_index < 0 or not station_nodes.has(current_index): return false
    var candidates := public_exits(current_index)
    var selected: Dictionary = {}
    for allowed: Dictionary in candidates:
        if allowed["id"] == entry.get("id",""):
            selected = allowed
            break
    if selected.is_empty(): return false
    _remove_passage()
    terrain.clear_surface()
    var model := station_nodes[current_index] as Node3D
    var origin := _landing(model)
    transfer_offset = Vector3(-4500,0,-2600)-origin
    transfer_offset.y = 0.0
    exit_preview = PublicExit.new()
    exit_preview.name = "ActivePublicExit"
    add_child(exit_preview)
    if not exit_preview.build(origin,selected,street_level(current_index,selected),transfer_offset):
        _remove_passage()
        return false
    chosen_exit = selected
    var points: PackedVector3Array = exit_preview.walk_points()
    var direction := (points[1]-points[0]).normalized()
    body.global_position = points[0]+direction*1.1+Vector3.UP*.054
    body.rotation.y = atan2(-direction.x,-direction.z)
    camera.rotation = Vector3.ZERO
    body.velocity = Vector3.ZERO
    members.hide()
    track_mesh.hide()
    _scene_lighting(false,true)
    passage_fill.global_position = body.global_position+Vector3.UP*2.35
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()
    return true

func _transfer_key() -> void:
    if street_active:
        select_station(current_index)
        return
    if is_instance_valid(exit_preview):
        _exit_key()
        return
    if is_instance_valid(active_passage):
        var path: PackedVector3Array = active_passage.walk_points()
        if path.is_empty(): return
        if body.global_position.distance_to(path[-1]) < 3.2:
            _finish_transfer()
        elif body.global_position.distance_to(path[0]) < 3.2:
            select_station(current_index)
        return
    if not station_nodes.has(current_index): return
    if body.global_position.distance_to(_landing(station_nodes[current_index])) > 3.5: return
    transfer_targets = available_transfers(current_index)
    if transfer_targets.is_empty(): return
    prior_mouse = Input.mouse_mode
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    transfer_menu.clear()
    for i in transfer_targets.size():
        var stop: Dictionary = stops[transfer_targets[i]]
        transfer_menu.add_item("%s  ·  %s" % [stop["name"]," / ".join(stop["routes"])], i)
    transfer_menu.popup_centered(Vector2i(430,0))

func start_transfer(target: int) -> bool:
    if current_index < 0 or not station_nodes.has(target) or target not in available_transfers(current_index):
        return false
    _remove_passage()
    terrain.clear_surface()
    var from_model: Node3D = station_nodes[current_index]
    var to_model: Node3D = station_nodes[target]
    var a := _landing(from_model)
    var b := _landing(to_model)
    # Isolate the walkable route from competing schematic meshes at dense complexes.
    # This leaves the evidence-backed station pair intact without pretending the
    # missing underground alignment is a surveyed corridor.
    transfer_offset = Vector3(-4500,0,-2600)-a
    transfer_offset.y = 0.0
    active_passage = Passage.new()
    active_passage.name = "ActivePaidPassage"
    add_child(active_passage)
    var recipe := evidence.pair(String(stops[current_index]["id"]),String(stops[target]["id"]))
    var features: Array = recipe.get("features",[])
    var material_variant := "tile_bands" if "tiled_bands" in features else "schematic"
    var title := String(recipe.get("title","%s / %s" % [stops[current_index]["name"],stops[target]["name"]]))
    active_passage.build(a+transfer_offset,b+transfer_offset,title,material_variant,
        Vector3.ZERO,Vector3.ZERO,recipe,String(stops[current_index]["id"]),String(stops[target]["id"]))
    var points: PackedVector3Array = active_passage.walk_points()
    if points.size() < 2:
        _remove_passage()
        return false
    transfer_destination = target
    var direction := (points[1]-points[0]).normalized()
    body.global_position = points[0]+direction*1.1+Vector3.UP*.054
    body.rotation.y = atan2(-direction.x,-direction.z)
    camera.rotation = Vector3.ZERO
    body.velocity = Vector3.ZERO
    track_mesh.hide()
    members.hide()
    _scene_lighting(false,true)
    passage_fill.global_position = body.global_position + Vector3.UP*2.35
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()
    return true

func _remove_passage() -> void:
    if is_instance_valid(exit_preview):
        remove_child(exit_preview)
        exit_preview.queue_free()
    exit_preview = null
    exit_outdoors = false
    chosen_exit = {}
    if is_instance_valid(active_passage):
        remove_child(active_passage)
        active_passage.queue_free()
    active_passage = null
    transfer_destination = -1
    transfer_offset = Vector3.ZERO

func _finish_transfer() -> void:
    var destination := transfer_destination
    if destination < 0: return
    select_station(destination)
    var model := station_nodes[destination] as Node3D
    body.global_position = _landing(model)-model.global_basis.x*1.15+Vector3.UP*.032
    body.rotation.y = atan2(model.global_basis.x.x,model.global_basis.x.z)
    body.velocity = Vector3.ZERO
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _update_transfer_hint() -> void:
    if street_active:
        transfer_hud.text = "Улица: рельеф NYC LiDAR   ·   WASD: ходить   ·   E / X: на станцию   ·   M: карта"
    elif is_instance_valid(exit_preview):
        transfer_hud.text = "У точки MTA: T на улицу   ·   E / X обратно на станцию   ·   M: карта"
    elif is_instance_valid(active_passage):
        transfer_hud.text = "WASD: пройти переход   ·   E у выхода   ·   M: карта"
    elif current_index >= 0 and station_nodes.has(current_index) and not available_transfers(current_index).is_empty():
        transfer_hud.text = "WASD: ходить   ·   E: пересадка у таблички   ·   X: выходы MTA   ·   M: карта"
    elif current_index >= 0 and stops[current_index]["environment"] != "tunnel":
        transfer_hud.text = "WASD: ходить   ·   T: на улицу   ·   X: выходы MTA   ·   M: карта"
    else:
        transfer_hud.text = "Клик: захват мыши   ·   WASD: ходить   ·   X: выходы MTA   ·   M: карта"

func return_to_line_one() -> void:
    get_tree().change_scene_to_file(DEMO)

func _unhandled_input(event: InputEvent) -> void:
    if current_index < 0 or borough_map.opened: return
    if event is InputEventKey and event.pressed:
        if event.physical_keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif event.physical_keycode == KEY_T:
            enter_street()
            get_viewport().set_input_as_handled()
        elif event.physical_keycode == KEY_X:
            _exit_key()
            get_viewport().set_input_as_handled()
        elif event.physical_keycode == KEY_E:
            _transfer_key()
            get_viewport().set_input_as_handled()
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        body.rotate_y(-event.screen_relative.x * .002)
        camera.rotation.x = clampf(camera.rotation.x-event.screen_relative.y*.002,-1.52,1.52)

func _physics_process(delta: float) -> void:
    if current_index < 0 or borough_map.opened: return
    var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
    var x := 0.0
    var z := 0.0
    if captured:
        x = float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
        z = float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
    walk_step(delta,Vector2(x,z),captured and Input.is_physical_key_pressed(KEY_SPACE))

func walk_step(delta: float, wish: Vector2, jumping: bool) -> void:
    if street_active:
        _walk_surface(delta,wish,jumping)
        return
    var walk := body.transform.basis * Vector3(wish.x,0,wish.y).normalized()*3.05
    body.velocity.x = walk.x
    body.velocity.z = walk.z
    body.velocity.y = maxf(-29.0,body.velocity.y-delta*17.0)
    if jumping and body.is_on_floor(): body.velocity.y = 5.5
    if body.is_on_floor() and walk.length_squared() > 0.0:
        var step := Vector3.UP*.058
        if body.test_move(body.global_transform,walk*delta) and not body.test_move(body.global_transform.translated(step),walk*delta):
            body.global_position += step
    body.move_and_slide()
    if is_instance_valid(exit_preview):
        var marker: Vector3 = exit_preview.physical_street_position()
        var distance := marker.distance_to(body.global_position)
        var points: PackedVector3Array = exit_preview.walk_points()
        var approach := Vector3.ZERO
        if not points.is_empty():
            approach = points[-1]-marker
            approach.y = 0.0
            approach = approach.normalized()
        var past_sill := (body.global_position-marker).dot(approach)
        var outside_mix := 1.0-smoothstep(3.0,12.0,distance)
        var direct_daylight := smoothstep(.60,2.4,past_sill) if distance < 8.0 else 0.0
        var surface_visible := distance < 15.0
        if exit_outdoors != surface_visible:
            exit_outdoors = surface_visible
            var has_terrain := false
            if surface_visible:
                has_terrain = terrain.show_public_exit(exit_preview.source_street_position(),marker,approach)
            else:
                terrain.clear_surface()
            var apron := exit_preview.get_node_or_null("SchematicStreetLanding/LocalPavement") as Node3D
            if apron != null: apron.visible = not has_terrain
        daylight.visible = direct_daylight > .015
        daylight.light_energy = .66*direct_daylight
        world_environment.background_color = Color("#090b0e").lerp(Color("#67828e"),outside_mix)
        world_environment.ambient_light_color = Color("#e0e0d2").lerp(Color("#dce8f1"),outside_mix)
        world_environment.ambient_light_energy = lerpf(.32,.66,outside_mix)
        passage_fill.visible = outside_mix < .99
        passage_fill.light_energy = .52*(1.0-outside_mix)
    if passage_fill.visible:
        passage_fill.global_position = body.global_position + Vector3.UP*2.35
    if body.global_position.y < -75.0:
        if is_instance_valid(exit_preview):
            start_exit(chosen_exit)
        elif transfer_destination >= 0:
            start_transfer(transfer_destination)
        else:
            select_station(current_index)
