extends Node3D
## Route reference, not a reconstruction of surveyed track switches or facilities.
signal network_ready
const Evidence := preload("res://scripts/manhattan/evidence.gd")
const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const ControlsReference := preload("res://scripts/controls_reference.gd")
const Glass := preload("res://scripts/ui/city_glass_theme.gd")
const EntranceJump := preload("res://scripts/manhattan/entrance_jump.gd")
const PENDING_ENTRY := "city_below_jump"
const MapSelector := preload("res://scripts/manhattan/network_selector.gd")
const TrackBuilder := preload("res://scripts/manhattan/network_tracks.gd")
const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const AuthoredLink := preload("res://scripts/manhattan/authored_line_one_link.gd")
const AuthoredLineOne := preload("res://scripts/manhattan/authored_line_one.gd")
const AuthoredStreetLink := preload("res://scripts/manhattan/authored_street_link.gd")
const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const ContinuousEntrance := preload("res://scripts/manhattan/continuous_entrance.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const TransferPortal := preload("res://scripts/manhattan/transfer_portal.gd")
const TrainService := preload("res://scripts/manhattan/network_service.gd")
const StockDisplays := preload("res://scripts/manhattan/network_stock_displays.gd")
const MapServiceFeed := preload("res://scripts/manhattan/map_service_feed.gd")
const CityScope := preload("res://scripts/manhattan/city_scope.gd")
const Arrivals := preload("res://scripts/manhattan/train_eta_widget.gd")
const CitySound := preload("res://scripts/manhattan/city_sound.gd")
const CITY := "res://scenes/city_preview.tscn"
const TrainDraw := preload("res://scripts/manhattan/network_train_visuals.gd")
const PassengerRide := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const CityTerrain := preload("res://scripts/manhattan/manhattan_terrain.gd")
const NYCTerrain := preload("res://scripts/manhattan/nyc_terrain.gd")
const StreetSurface := preload("res://scripts/manhattan/street_surface.gd")
const LandmarkFootprints := preload("res://scripts/manhattan/landmark_footprints.gd")
const TimesSquareLandmarkCentral := preload("res://scripts/manhattan/times_square_landmark_central.gd")
const TimesSquareLandmarkEast := preload("res://scripts/manhattan/times_square_landmark_east.gd")
const TimesSquareLandmarkWest := preload("res://scripts/manhattan/times_square_landmark_west.gd")
const TIMES_SQUARE_SURFACE_RANGE := 560.0
const WALK_VIEW := 1800.0
const NETWORK := "res://data/manhattan_network.json"
const RailCrossings := preload("res://scripts/manhattan/rail_crossings.gd")
const Culver := preload("res://scripts/manhattan/culver_tracks.gd")
const CulverLocal := preload("res://scripts/manhattan/culver_local_platforms.gd")
const ChurchAv := preload("res://scripts/manhattan/church_av_public.gd")
const CourtSquareG := preload("res://scripts/manhattan/court_square_g.gd")
const CourtSquareGApproach := preload("res://scripts/manhattan/court_square_g_approach.gd")
const TwentyFirstG := preload("res://scripts/manhattan/twenty_first_g.gd")
const Fourth := preload("res://scripts/manhattan/fourth_avenue_tracks.gd")
const Pelham := preload("res://scripts/manhattan/pelham_tracks.gd")
const Flushing := preload("res://scripts/manhattan/flushing_tracks.gd")
const QueensBoulevard := preload("res://scripts/manhattan/queens_boulevard_tracks.gd")
const Flatbush := preload("res://scripts/manhattan/flatbush_tracks.gd")
const Brighton := preload("res://scripts/manhattan/brighton_tracks.gd")
const RailCorridors := preload("res://scripts/manhattan/rail_corridors.gd")
const HoytCore := preload("res://scripts/manhattan/hoyt_public_core.gd")
const CrosstownNorth := preload("res://scripts/manhattan/crosstown_north.gd")
const SharedRail := preload("res://scripts/manhattan/shared_platform_rails.gd")
# Representative service on the station fits. Bryant Park keeps its existing shell.
const TIMES_FLUSHING_OFFSET := 5.99
const TIMES_FOUR_TRACKS := {
    "D15":{"routes":["B","D","F","FX","M"],"express":["B","D"],"inner":2.21,"outer":11.57,"stagger":0.0},
    "127":{"routes":["1","2","3"],"express":["2","3"],"inner":2.08,"outer":11.69,"stagger":0.0},
    "R16":{"routes":["N","Q","R","W"],"express":["Q"],"inner":2.05,"outer":11.38,"stagger":0.0},
    "A27":{"routes":["A","C","E"],"express":["A"],"inner":2.16,"outer":12.55,"stagger":76.0},
    "D16":{"routes":["B","D","F","FX","M"],"express":["B","D"],"inner":StationKit.TRACK_X,
        "outer":StationKit.OUTER_TRACK_X,"stagger":0.0},
}
const TIMES_PLATFORM_M := 182.0
const TIMES_PORTAL_HOLD_M := 24.0
const TIMES_TRACK_BLEND_M := 124.0
const TIMES_SHUTTLE := "902"
const SHUTTLE_DOCK_HALF := TIMES_PLATFORM_M*.5
const SHUTTLE_THROAT_END := SHUTTLE_DOCK_HALF+21.0
const SHUTTLE_REJOIN := 245.0
const CAPE := Vector2(40.70078,-74.01419)
const PLATFORM_Y := 1.09
const EYE := 1.64
const FLIGHT_COLLISION := 2
const FLIGHT_STATION_CAP := 3
const FLIGHT_STATION_RANGE := 230.0
const DEMO := "res://scenes/line_1_stations.tscn"
const FAMILIES := {
    "1":0.0, "2":0.0, "3":0.0, "4":-6.0, "5":-6.0, "6":-6.0, "6X":-6.0,
    "7":-18.0, "7X":-18.0, "GS":-1.0,
    "A":-6.0,"C":-6.0,"E":-6.0, "B":-12.0,"D":-12.0,"F":-12.0,"FX":-12.0,"M":-12.0,
    "G":-12.0, "J":-2.0,"Z":-2.0,"L":-13.0,
    "N":-5.0,"Q":-5.0,"R":-5.0,"W":-5.0
}
const ELEVATED_ONE := ["116","108","107","106","104","103","101"]

const TRANSFER_KEEPOUT_TOP := 6.7
# GTFS describes fare-paid reachability, not an independent hallway per pair.
const TIMES_SQUARE_STOPS := ["127","725","902","A27","R16"]
const TIMES_SQUARE_CONCOURSE_BRANCHES := ["127|725","127|902","127|A27","127|R16","725|R16","725|A27","902|R16"]

const ATLANTIC_UNDERPASS := "https://esd.ny.gov/sites/default/files/media/document/2014-AY-4D-Operational-Transportation.pdf#page=82"

@export var citywide_mode := false
var stops: Array = []
var lines: Array = []
var official_transfers: Array = []
var by_id := {}
var placements: Array[Transform3D] = []
var loaded_complex := ""
var members := Node3D.new()
var track_mesh := TrackBuilder.new()
var traffic := TrainService.new()
var outer_traffic: RefCounted
var train_draw := TrainDraw.new()
var passenger := PassengerRide.new()
var passenger_state: Dictionary = {}
var _held_train_row: Dictionary = {}
var passenger_notice_until := 0
var _last_platform_floor := Vector3.INF
var terrain: Node3D
var street_paving := StreetSurface.new()
var _times_square_landmarks: Node3D
var _landmark_footprints := LandmarkFootprints.new()
var street_data_ready := false
var street_active := false
var street_foot_y := 0.0
var street_jump_speed := 0.0
var arrival_marker: Node3D
var arrival_deck := false
var last_map_entry: Dictionary = {}
var map_train_timer := 0.0
var last_fleet_view := false
var selector := MapSelector.new()
var borough_map := BoroughMap.new()
var _map_travel_pending := false
var controls_reference := ControlsReference.new()
var arrivals := Arrivals.new()
var _wait_message := ""
var _wait_message_until := 0
var _wait_shown := ""
var _wait_available := false
var city_heights: Dictionary = {}
var culver := Culver.new()
var culver_local := CulverLocal.new()
var church_av := ChurchAv.new()
var fourth := Fourth.new()
var brighton := Brighton.new()
var flatbush := Flatbush.new()
var pelham := Pelham.new()
var flushing := Flushing.new()
var queens_boulevard := QueensBoulevard.new()
var _brighton_north := Vector3.INF
var rail_corridors := RailCorridors.new()
var crosstown_north := CrosstownNorth.new()
var court_square_g_approach := CourtSquareGApproach.new()
var twenty_first_g := TwentyFirstG.new()
var hoyt_core := HoytCore.new()
var transfer_layouts: Dictionary = {}
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var fly_camera := Camera3D.new()
var _fly_stations := Node3D.new()
var _fly_fill := OmniLight3D.new()
var _fly_models: Dictionary[int,Node3D] = {}
var _visual_platform_previews: Dictionary = {}
var _fly_refresh := 0.0
var _fly_land_requested := false
var _fly_notice_until := 0
var _walker_shape: CapsuleShape3D
var _city_sound: Node
var world_environment: Environment
var daylight: DirectionalLight3D
var passage_fill: OmniLight3D
var exit_outdoors := false
var current_index := -1
@export var live_stock_by_path: Dictionary = {}
@export var allow_unready_live_stock := false
var stock_displays := StockDisplays.new()
var network_built := false
var station_nodes := {}
var transfer_portals: Dictionary[int,Node3D] = {}
var _times_upper_portal: Node3D
var _bryant_gallery_portals: Dictionary[int,Node3D] = {}
var _bryant_gallery_layout: Dictionary = {}
var _separate_exit_portals: Dictionary[int,Node3D] = {}
var _east_53_side_exit: Node3D
var _world_transfer_paths: Dictionary[Vector2i,PackedVector3Array] = {}
var _world_passage: Node3D
var _world_passage_from := -1
var _world_passage_to := -1
var _world_passage_reversed := false
var _portal_choice_station := -1
var corridor_count := 0
var track_ready := false
var active_passage: Node3D
var transfer_destination := -1
var transfer_offset := Vector3.ZERO
var transfer_hud := Label.new()
var transfer_menu := PopupMenu.new()
var exit_preview: Node3D
var street_entrance: Node3D
var street_entrance_index := -1
var _street_links: Dictionary[int,Node3D] = {}
var _authored_entries: Dictionary[String,Dictionary] = {}
var _authored_link: AuthoredLink
var _inside_street_entrance := false
var exit_menu := PopupMenu.new()
var exit_options: Array[Dictionary] = []
var chosen_exit: Dictionary = {}
var transfer_targets: Array[int] = []
var prior_mouse := Input.MOUSE_MODE_VISIBLE
var neighbors: Dictionary[int,Array] = {}
var evidence := Evidence.new()
var shared_rail := SharedRail.new()
var widening_cells: Dictionary[Vector2i,Array] = {}


func _ready() -> void:
    var transit_root := get_node_or_null("Transit")
    var surface_root := get_node_or_null("Surface")
    var fleet_root := get_node_or_null("Fleet")
    members.name = "WalkableComplex"
    (transit_root if transit_root != null else self).add_child(members)
    _fly_stations.name = "FlightStations"
    (transit_root if transit_root != null else self).add_child(_fly_stations)
    track_mesh.name = "RailStreaming" if citywide_mode else "ManhattanTracks"
    (transit_root if transit_root != null else self).add_child(track_mesh)
    track_mesh.hide()
    terrain = NYCTerrain.new() if citywide_mode else CityTerrain.new()
    terrain.name = "NYCGround" if citywide_mode else "ManhattanGround"
    (surface_root if surface_root != null else self).add_child(terrain)
    terrain.clear_surface()
    street_paving.name = "StreetCenterlines"
    terrain.add_child(street_paving)
    street_paving.hide()
    train_draw.name = "RunningTrains"
    train_draw.set_bogie_sampler(traffic.bogie_pose_at)
    (fleet_root if fleet_root != null else self).add_child(train_draw)
    _make_world()
    _make_observer()
    controls_reference.name = "ControlsReference"
    add_child(controls_reference)
    controls_reference.setup(controls_context,controls_blocked)
    arrivals.name = "NextTrainBoard"
    add_child(arrivals)
    arrivals.setup(_arrival_rows,_arrival_title,_arrival_hidden)
    arrivals.wait_requested.connect(wait_for_train)
    _load_network.call_deferred()

func _arrival_rows() -> Array:
    if current_index < 0 or current_index >= stops.size() or not traffic.has_method("next_arrivals"):
        return []
    var stop := String(stops[current_index]["id"])
    var routes := []
    if citywide_mode and stop == "D43":
        var local := placements[current_index].affine_inverse()*body.global_position
        if local.y > 0:
            for route: String in StationKit.Stillwell.AXIS:
                var span := StationKit.Stillwell.platform_span(route)
                if local.x >= span.x and local.x <= span.y: routes.append(route)
    return traffic.next_arrivals(stop,4,routes,1) + traffic.next_arrivals(stop,4,routes,-1)

func _arrival_title() -> String:
    return String(stops[current_index]["name"]) if current_index >= 0 and current_index < stops.size() else ""

func _arrival_hidden() -> bool:
    return controls_blocked() or controls_reference.opened or fly_camera.current or street_active or fullscreen_passage() or passenger.is_aboard()


func _can_wait_for_train() -> bool:
    return network_built and current_index >= 0 and not _arrival_hidden() \
        and PassengerRide.is_on_platform(body.global_position,_boarding_platform())


func _update_train_wait_button() -> void:
    var can_wait := _can_wait_for_train()
    var message := _wait_message if Time.get_ticks_msec() < _wait_message_until else ""
    if _wait_available == can_wait and _wait_shown == message: return
    _wait_available = can_wait
    _wait_shown = message
    arrivals.set_wait_state(can_wait,message)


func wait_for_train() -> Dictionary:
    if not _can_wait_for_train(): return {}
    var platform := _boarding_platform()
    var feet := body.global_position
    var has_door := func(poses: Array[Transform3D], model_id := Stock.LEGACY) -> bool:
        return _same_deck_door(poses,platform,feet,model_id)
    var stop := String(stops[current_index].id)
    var arrival := traffic.skip_to_boardable_arrival(stop,has_door)
    if arrival.is_empty():
        _wait_message = "На этой платформе нет посадки"
    elif bool(arrival.get("at_station",false)):
        _wait_message = "Поезд %s уже у платформы" % arrival.route
    else:
        _wait_message = "Поезд %s через %d с" % [arrival.route,ceili(float(arrival.seconds)-.0001)]
    _wait_message_until = Time.get_ticks_msec()+3800
    var advanced := float(arrival.get("advanced_seconds",0.0))
    if advanced > 0.0:
        if outer_traffic != null: outer_traffic.advance(advanced)
        map_train_timer = 0.0
        _refresh_train_maps()
        train_draw.reset_after_time_warp()
        _render_station_trains(0.0)
        _update_transfer_hint()
    _update_train_wait_button()
    arrivals.refresh()
    return arrival

func _same_deck_door(poses: Array[Transform3D], platform: Dictionary, feet: Vector3,
        model_id := Stock.LEGACY) -> bool:
    var foot_x := PassengerRide.platform_coordinates(feet,platform).x
    var deck := signf(foot_x)
    var island: bool = platform.form == "island"
    for index in poses.size():
        var pose := poses[index]
        var kind := Stock.car_kind(model_id,index)
        var reversed := Stock.cab_reversed(model_id,index)
        var side := PassengerRide.platform_side(pose,platform,model_id,kind,reversed)
        if side == 0: continue
        if island: return true
        for z in PassengerRide.platform_door_slots(pose,side,platform,model_id,kind,reversed):
            var landing := PassengerRide.doorway_landing(pose,side,z,platform,model_id)
            var at := PassengerRide.platform_coordinates(landing,platform).x
            if platform.has("platform_spans"):
                for span: Vector2 in platform.platform_spans:
                    if minf(foot_x,at)>=span.x and maxf(foot_x,at)<=span.y: return true
            elif signf(at) == deck: return true
    return false


func fullscreen_passage() -> bool:
    return is_instance_valid(active_passage) or is_instance_valid(exit_preview) or _inside_street_entrance


func controls_context() -> String:
    if current_index < 0: return ""
    if fly_camera.current: return "city_fly"
    if passenger.is_aboard(): return "city_passenger"
    if citywide_mode and not street_active and not fullscreen_passage(): return "city_walk"
    if street_active: return "city_street" if citywide_mode else "manhattan_street"
    if citywide_mode and _inside_street_entrance: return "city_exit"
    if citywide_mode and is_instance_valid(active_passage): return "city_transfer"
    if is_instance_valid(exit_preview): return "manhattan_exit"
    if is_instance_valid(active_passage): return "manhattan_transfer"
    return "manhattan_walk"

func controls_blocked() -> bool:
    return borough_map.opened or selector.has_open_panel() or transfer_menu.visible or exit_menu.visible

func _load_network() -> void:
    if not FileAccess.file_exists(NETWORK):
        push_error("Missing Manhattan subway dataset")
        return
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(NETWORK))
    if not raw is Dictionary: return
    if citywide_mode:
        raw = CityScope.assemble(raw)
    stops = raw.get("stations", [])
    lines = raw.get("lines", []) if citywide_mode else MapServiceFeed.geometry_lines(raw.get("lines", []))
    official_transfers = raw.get("transfers", [])
    # The paid South Ferry–Whitehall connection is documented but missing from GTFS timings.
    official_transfers.append({"from":"142","to":"R27","kind":"paid"})
    # The architect's public as-built project verifies the separate cross-complex
    # S-to-Bryant Park east connector; this does not add a direct S-to-7 corridor.
    official_transfers.append({"from":"902","to":"D16","kind":"paid","documented_cross_complex":true})
    if stops.is_empty() or lines.is_empty(): return
    evidence.load_all()
    if citywide_mode:
        evidence.add_city_entrances(CityScope.entrances())
        evidence.add_city_profiles(stops)
        rail_corridors.configure(lines,stops,project,evidence.ground_by_station,StationKit.PLATFORM_Y)
        fourth.configure(stops,project)
        culver.configure(stops,project)
        _prepare_city_heights()
        flatbush.configure(lines,stops,project,_base_city_route_level)
        pelham.configure(lines,stops,project,_base_city_route_level)
        flushing.configure(lines,stops,project,_base_city_route_level)
        queens_boulevard.configure(lines,stops,project,_base_city_route_level)
    if citywide_mode:
        for entry: Dictionary in evidence.entries:
            for id in AuthoredLineOne.STAIR_PINS:
                if entry.id == AuthoredLineOne.STAIR_PINS[id] and PublicExit.can_model_street_walk(entry):
                    _authored_entries[id] = entry
    _locate_stations()
    if citywide_mode and _authored_entries.has("142") and _authored_entries.has("139"):
        _authored_link = AuthoredLink.new()
        _authored_link.name = "AuthoredLineOneLink"
        add_child(_authored_link)
        _authored_link.configure(placements[by_id["142"]],placements[by_id["139"]])
    if citywide_mode:
        for i in placements.size():
            stops[i]["service_platform_center"] = placements[i].origin
            var id := String(stops[i].id)
            if id==ChurchAv.STATION and church_av.deck!=null:
                stops[i]["service_platform_center"] = church_av.platform_center()
            if id=="A27":
                stops[i]["service_platform_frame"] = placements[i]
                stops[i]["service_stagger_m"] = TIMES_FOUR_TRACKS[id].stagger
        shared_rail.configure(stops,placements,project,route_level,track_mesh._family)
        brighton.configure(placements,by_id)
        culver.configure_platforms(by_id,placements)
        flatbush.attach_stations(placements,by_id)
        pelham.attach_stations(placements,by_id)
    _put_widenings_in_cells()
    _index_transfers()
    var decks: Dictionary = {}
    var verify_stock := func(_route: String, _path: int, station_id: String, _direction: int,
            _role: String, car_poses: Array[Transform3D], stock_id: String) -> bool:
        if not decks.has(station_id): decks[station_id] = _preview_stock_deck(station_id)
        var issues := PassengerRide.platform_service_issues(car_poses,decks[station_id],stock_id)
        return PassengerRide.platform_service_allowed(issues)
    var requests := live_stock_by_path if citywide_mode else {}
    traffic.build(lines if citywide_mode else MapServiceFeed.game_lines(lines),stops,project,
        _rail_level,_platform_axis,_local_spacing,_platform_lead,_allows_track_span,_line_one_path,_line_one_right,_terminal_crossover,
        requests,verify_stock,allow_unready_live_stock and "--verified-fleet-only" not in OS.get_cmdline_user_args())
    train_draw.set_authored_display(stock_displays.for_service)
    var assignments := {}
    var reports := traffic.stock_path_reports()
    for key: String in reports:
        var report: Dictionary = reports[key]
        if not report.accepted: continue
        var route := key.get_slice(":",0)
        if not assignments.has(report.active_model): assignments[report.active_model] = PackedStringArray()
        if route not in assignments[report.active_model]: assignments[report.active_model].append(route)
    borough_map.set_fleet_assignments(assignments)
    if citywide_mode:
        traffic.enable_spacing()
        borough_map.set_outer_services([],[])
        borough_map.set_street_archive(NYCTerrain.STREET_ARCHIVE)
    else:
        outer_traffic = MapServiceFeed.make_service(MapServiceFeed.read_city())
    add_child(selector)
    selector.setup(stops, _focus_city_station if citywide_mode else select_station, show_overview, return_to_line_one, citywide_mode)
    _build_transfer_controls()
    add_child(borough_map)
    if citywide_mode: borough_map.set_wayfinding_only(true)
    borough_map.setup(lines,CityScope.public_stops(stops) if citywide_mode else stops,position_on_map)
    borough_map.set_player_heading(func() -> float:
        return fly_camera.global_rotation.y if fly_camera.current else body.global_rotation.y)
    borough_map.set_evidence(_map_entries() if citywide_mode else evidence.entries,evidence.profiles)
    if not citywide_mode: borough_map.set_entrance_travel(teleport_to_entrance)
    borough_map.map_open_changed.connect(_map_open_changed)
    if citywide_mode: borough_map.exit_fast_travel_requested.connect(_request_exit_fast_travel)
    _city_sound = CitySound.new()
    _city_sound.name = "CitySound"
    add_child(_city_sound)
    _city_sound.setup(self,borough_map)
    _refresh_train_maps()
    var queued: Variant = get_tree().get_meta(PENDING_ENTRY,{})
    if not (queued is Dictionary and queued.is_empty()):
        get_tree().remove_meta(PENDING_ENTRY)
    if citywide_mode:
        _index_street_pins()
        select_station(int(by_id.get("D43",_first_station())))
        if stops[current_index].id == "D43":
            body.rotate_y(deg_to_rad(18.0))
            camera.rotation.x = deg_to_rad(3.0)
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif not queued is Dictionary or queued.is_empty() or not teleport_to_entrance(queued):
        select_station(_first_station())
        show_overview()
    network_built = true
    _update_train_wait_button()
    network_ready.emit()

func _process(delta: float) -> void:
    if not network_built: return
    if citywide_mode and not _map_jump_pending and (street_active or fly_camera.current):
        _street_timer -= delta
        if _street_timer <= 0:
            _street_timer = .2
            _stream_sidewalk(fly_camera.global_position if fly_camera.current else body.global_position)
    traffic.advance(delta)
    if passenger.is_aboard() and not fly_camera.current: _follow_passenger()
    if outer_traffic != null: outer_traffic.advance(delta)
    _update_train_wait_button()
    map_train_timer += delta
    if map_train_timer >= .17:
        map_train_timer = fmod(map_train_timer,.17)
        _refresh_train_maps()
    if fly_camera.current:
        _update_flight_view(delta)
        return
    var track_view := current_index >= 0 and not borough_map.opened and not fullscreen_passage() and not street_active
    if not track_view:
        if street_active and _brighton_street_view():
            track_mesh.stream_view(camera.global_position,2)
        if last_fleet_view: train_draw.clear()
        last_fleet_view = false
        return
    _render_station_trains(delta)
    _update_transfer_hint()
    last_fleet_view = true


func _render_station_trains(delta: float) -> void:
    var stop: Dictionary = stops[current_index]
    var routes: Array = stop.routes.duplicate()
    if citywide_mode and stop.id in Brighton.LOCAL_STOPS: routes.append("B")
    if citywide_mode and stop.id in Fourth.LOCAL_STOPS and "D" not in routes: routes.append("D")
    if citywide_mode and stop.id in Culver.LOCAL_STOPS: routes.append("FX")
    if citywide_mode and stop.id in Pelham.STOPS and "6X" not in routes: routes.append("6X")
    if citywide_mode and stop.id in Flushing.STOPS and "7X" not in routes: routes.append("7X")
    if citywide_mode and stop.id in QueensBoulevard.STOPS:
        for route: String in ["E","F","FX","M","R"]:
            if route not in routes: routes.append(route)
    var radius := 2600.0 if citywide_mode else WALK_VIEW
    var view := fly_camera if fly_camera.current else camera
    if citywide_mode: track_mesh.stream_view(view.global_position,3)
    if is_instance_valid(_authored_link): _authored_link.update_observer(view.global_position)
    var upper_track := citywide_mode and String(stop.id)=="705"
    var visit_height := Flushing.FLYOVER+.42 if upper_track else 4.8
    var candidates: Array = traffic.sample_near(body.global_position,radius,visit_height,routes,train_draw.visible_consist_ids())
    var visible_trains: Array[Dictionary] = []
    var deck_y := placements[current_index].origin.y
    for row: Dictionary in candidates:
        if row.route not in routes or row.id == passenger.train_id: continue
        var on_level := false
        var visibility_height := visit_height if upper_track and row.route=="7X" else 6.0
        for car: Dictionary in row.car_samples:
            var at: Vector3 = car.position
            if absf(at.y-deck_y) < visibility_height:
                on_level = true
                break
        if on_level: visible_trains.append(row)
    if passenger.is_aboard():
        var own_row := traffic.ride_row(passenger.train_id) if _held_train_row.is_empty() else _held_train_row
        if not own_row.is_empty(): traffic.include_passenger_train(visible_trains,own_row)
    var platform := _boarding_platform()
    var side := func(row: Dictionary, pose: Transform3D, index := 0) -> int:
        var model_id := String(row.get("model_id",Stock.LEGACY))
        return PassengerRide.platform_side(pose,platform,model_id,Stock.car_kind(model_id,index),
            Stock.cab_reversed(model_id,index))
    var slots := func(row: Dictionary, pose: Transform3D, open_side: int, index := 0) -> Array[float]:
        var model_id := String(row.get("model_id",Stock.LEGACY))
        return PassengerRide.platform_door_slots(pose,open_side,platform,model_id,Stock.car_kind(model_id,index),
            Stock.cab_reversed(model_id,index))
    train_draw.update_trains(visible_trains,view.global_position,traffic.pose_at,Vector3.INF,
        String(stop.id),side,minf(.075,delta),slots,_visual_station_door_side)


func _visual_station_door_side(row: Dictionary, pose: Transform3D) -> int:
    var station := String(row.get("station_id",""))
    var index := int(by_id.get(station,-1))
    if index < 0: return 0
    var model: Node3D = station_nodes.get(index,_fly_models.get(index))
    var deck: Dictionary = {}
    if is_instance_valid(model) and model.has_method("boarding_geometry"):
        deck = model.boarding_geometry()
    if deck.is_empty():
        if not _visual_platform_previews.has(station):
            if _visual_platform_previews.size() >= 96: _visual_platform_previews.clear()
            _visual_platform_previews[station] = _preview_stock_deck(station)
        deck = _visual_platform_previews[station]
    return PassengerRide.platform_visual_side(pose,deck,String(row.get("model_id",Stock.LEGACY)))


func _boarding_platform() -> Dictionary:
    if current_index < 0 or not station_nodes.has(current_index): return {}
    var model := station_nodes[current_index] as Node3D
    return model.boarding_geometry()


func _follow_passenger() -> void:
    if not _held_train_row.is_empty(): return
    var state := traffic.ride_state(passenger.train_id,passenger.car_index)
    if citywide_mode:
        if not state.get("has_pose",false): return
        if (state.get("physical",false) and state.get("dwell",false)
                and String(state.next_station_id).is_empty() and not state.get("physical_turnback",false)):
            _held_train_row = traffic.held_ride_row(passenger.train_id)
            _held_train_row["boards"] = false
            _held_train_row["departs_in"] = INF
            state["departs_in"] = INF
            state["exit_only"] = true
            state["boards"] = false
    passenger_state = state
    if not passenger_state.get("has_pose",false):
        var last := String(passenger_state.get("last_station_id",passenger.last_station_id))
        var fallback := int(by_id.get(last,current_index))
        select_station(fallback)
        passenger_notice_until = Time.get_ticks_msec()+5200
        return
    var pose: Transform3D = passenger_state.pose
    var yaw := PassengerRide.heading_yaw(-pose.basis.z)
    body.rotate_y(angle_difference(passenger.car_heading,yaw))
    passenger.car_heading = yaw
    if not passenger.transitioning(): body.global_position = passenger.world_floor(pose)
    var here := String(passenger_state.station_id) if passenger_state.dwell else ""
    if not here.is_empty(): passenger.last_station_id = here
    var upcoming := here if not here.is_empty() else String(passenger_state.next_station_id)
    var target := int(by_id.get(upcoming,-1))
    if target >= 0 and target != current_index and body.global_position.distance_to(placements[target].origin) < 420.0:
        _show_station(target,false)


func _end_passenger_ride() -> void:
    passenger.clear()
    train_draw.clear_passenger()
    passenger_state.clear()
    _held_train_row.clear()
    body.collision_mask = 1
    body.velocity = Vector3.ZERO


func _passenger_key() -> bool:
    if citywide_mode or controls_blocked() or street_active or fullscreen_passage(): return false
    var platform := _boarding_platform()
    if passenger.is_aboard():
        _alight_passenger(passenger.alighting_point(train_draw.door_cars(),platform),false)
        return true
    return _board_passenger(passenger.boarding_point(train_draw.boardable_cars(),platform,body.global_position),false)


func _board_passenger(entry: Dictionary, keep_view: bool) -> bool:
    if entry.is_empty(): return false
    var state := traffic.ride_state(entry.id,entry.car_index)
    if not state.get("boards",false) or String(state.station_id) != stops[current_index].id or float(state.departs_in) <= .95:
        return false
    if String(state.get("model_id",Stock.LEGACY)) != String(entry.get("model_id",Stock.LEGACY)):
        return false
    passenger_notice_until = 0
    if citywide_mode: passenger.begin_boarding(entry)
    else: passenger.board(entry)
    passenger.last_station_id = state.station_id
    train_draw.pin_passenger(passenger.train_id,passenger.car_index)
    passenger_state = state
    var pose: Transform3D = state.pose
    body.collision_mask = 0
    body.velocity = Vector3.ZERO
    if not citywide_mode: body.global_position = passenger.world_floor(pose)
    if not keep_view:
        body.rotation.y = PassengerRide.heading_yaw(-pose.basis.x*entry.side)
        camera.rotation.x = 0.0
    body.reset_physics_interpolation()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()
    return true


func _alight_passenger(door: Dictionary, keep_view: bool) -> bool:
    if door.is_empty(): return false
    var state := traffic.ride_state(passenger.train_id,passenger.car_index) if _held_train_row.is_empty() else passenger_state
    if not state.get("dwell",false) or String(state.station_id) != stops[current_index].id or float(state.departs_in) <= .95:
        return false
    if citywide_mode:
        passenger.begin_alighting(door.landing)
        return true
    body.global_position = door.landing
    _last_platform_floor = door.landing
    if not keep_view:
        body.rotation.y = PassengerRide.heading_yaw(door.pose.basis.x*door.side)
    _end_passenger_ride()
    body.reset_physics_interpolation()
    return true


func _walk_passenger(delta: float, wish: Vector2, sprinting := false) -> void:
    if not passenger_state.get("has_pose",false): return
    var pose: Transform3D = passenger_state.pose
    var along := body.global_basis*Vector3(wish.x,0,wish.y).limit_length()
    var motion := pose.basis.inverse()*along*minf(delta,.1)*walk_speed(2.1,sprinting)
    if passenger_state.get("dwell",false) and _alight_passenger(
            passenger.walking_exit(train_draw.door_cars(),_boarding_platform(),motion),true):
        return
    passenger.walk(motion)
    body.global_position = passenger.world_floor(pose)


func _walk_door_step(delta: float) -> void:
    var kind := passenger.threshold
    var pose: Transform3D = passenger_state.get("pose",Transform3D.IDENTITY)
    body.global_position = passenger.advance_threshold(body.global_position,pose,delta)
    if passenger.transitioning(): return
    if kind == PassengerRide.Threshold.ALIGHT:
        _last_platform_floor = body.global_position
        _end_passenger_ride()
    elif kind == PassengerRide.Threshold.CLIMB_OVER:
        _last_platform_floor = body.global_position
        body.collision_mask = 1
        body.velocity = Vector3.ZERO


func _climb_from_track() -> bool:
    if current_index < 0 or passenger.is_aboard() or passenger.transitioning() or controls_blocked() \
            or street_active or fullscreen_passage() or not body.is_on_floor():
        return false
    var target := PassengerRide.track_return_point(body.global_position,_boarding_platform())
    if not target.is_finite() or train_draw.blocks_walking_step(body.global_position,target):
        return false
    if body.test_move(Transform3D(body.global_basis,target),Vector3.ZERO,null,.006,true):
        return false
    if citywide_mode:
        passenger.begin_climbing(target)
        body.collision_mask = 0
        body.velocity = Vector3.ZERO
        return true
    body.global_position = target
    _last_platform_floor = target
    body.velocity = Vector3.ZERO
    body.reset_physics_interpolation()
    return true


func _remember_platform_floor() -> void:
    var feet := body.global_position
    if body.is_on_floor() and PassengerRide.is_on_platform(feet,_boarding_platform(),.32):
        _last_platform_floor = feet
    elif not citywide_mode and (not feet.is_finite() or feet.y < placements[current_index].origin.y-3.75) and _last_platform_floor.is_finite():
        body.global_position = _last_platform_floor+Vector3.UP*.05
        body.velocity = Vector3.ZERO
        body.reset_physics_interpolation()


func _refresh_train_maps() -> void:
    var rows: Array = traffic.map_snapshot(false)
    if outer_traffic != null and borough_map.opened and borough_map.outer_services_visible:
        rows.append_array(MapServiceFeed.outer_markers(outer_traffic))
    borough_map.set_train_positions(rows)

func _first_station() -> int:
    var origin: Variant = get_tree().get_meta("manhattan_origin",Vector2.INF)
    var index := int(by_id.get("142",0))
    if not origin is Vector2 or not origin.is_finite(): return index
    var best := 950.0
    var at := project(origin.x,origin.y)
    for i in stops.size():
        var point: Vector3 = placements[i].origin
        point.y = 0.0
        var distance := at.distance_to(point)
        if distance < best:
            best = distance
            index = i
    return index

func project(lat: float, lon: float) -> Vector3:
    return Vector3((lon-CAPE.y)*111320.0*cos(deg_to_rad(CAPE.x)),0.0,
        -(lat-CAPE.x)*111047.0)

func position_on_map() -> Vector2:
    if current_index < 0:
        var saved: Variant = get_tree().get_meta("manhattan_origin",Vector2(NAN,NAN))
        return saved if saved is Vector2 else Vector2(NAN,NAN)
    var at := body.global_position if citywide_mode else body.global_position-transfer_offset
    if fly_camera.current: at = fly_camera.global_position
    if not citywide_mode and is_instance_valid(exit_preview):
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

func _public_environment(station: Dictionary) -> String:
    var fact: Dictionary = station.get("city_evidence",{})
    var kind := str(fact.get("environment",fact.get("structure",""))).to_lower().replace("_"," ")
    if "elevat" in kind or kind == "viaduct": return "elevated"
    if kind in ["open","surface","at grade","open cut","embankment","ground"]: return "open"
    return "tunnel"

# Published platform depths (feet below local grade). See the dated handoff
# for sources. Railhead is one platform height below the walking surface.
const DEPTH_FT := {"110":180.0,"Q03":99.0,"Q04":93.0}
var _depth_anchors := {}

func _prepare_city_heights() -> void:
    city_heights.clear()
    _brighton_north = Vector3.INF
    for station: Dictionary in stops:
        var position := project(station["lat"],station["lon"])
        var id := String(station.id)
        if id=="D26": _brighton_north = position
        if DEPTH_FT.has(id) and evidence.ground_by_station.has(id):
            var deck := float(evidence.ground_by_station[id])-float(DEPTH_FT[id])*.3048
            station["depth_ft"] = DEPTH_FT[id]
            for route: String in station.routes:
                if not _depth_anchors.has(route): _depth_anchors[route] = []
                _depth_anchors[route].append(Vector3(position.x,deck-StationKit.PLATFORM_Y,position.z))
        if station.get("borough","M") == "M": continue
        var ground: float = terrain.ground_at(position.x,position.z)
        if not is_finite(ground): continue
        var environment := _public_environment(station)
        var level := ground + (6.0 if environment == "elevated" else -.3 if environment == "open" else -9.0)
        level += float(station.get("rail_level_offset",0.0))
        if station.get("city_evidence",{}).get("environment","") == "open_cut":
            var grades: Array[float] = []
            for entry: Dictionary in evidence.entrances_by_complex.get(String(station.complex),[]):
                var p := project(entry.lat,entry.lon)
                var grade: float = terrain.ground_at(p.x,p.z)
                if is_finite(grade): grades.append(grade)
            grades.sort()
            if not grades.is_empty(): level = minf(level,grades[grades.size() >> 1]-8.5)
        var cell := Vector2i(floori(position.x/800.0),floori(position.z/800.0))
        var anchor := Vector3(position.x,level,position.z)
        for route: String in station["routes"]:
            if not city_heights.has(route): city_heights[route] = {}
            var bins: Dictionary = city_heights[route]
            for x in range(-2,3):
                for z in range(-2,3):
                    var key := cell + Vector2i(x,z)
                    if not bins.has(key): bins[key] = []
                    bins[key].append(anchor)
    shared_rail.configure_149_clearance(stops,project,_base_city_route_level)

func route_level(lat: float, lon: float, route_id: String) -> float:
    var level := _base_city_route_level(lat,lon,route_id)
    if not citywide_mode: return level
    var point := project(lat,lon)
    # Fit the IND approach to the local terrain datum at Rockefeller Center.
    if route_id in ["B","D","F","FX","M"]:
        var distance := Vector2(point.x-2773.345,point.z+6427.849).length()
        if distance<360.: level=lerpf(7.6,level,smoothstep(110.,360.,distance))
    if route_id=="B" and _brighton_north.is_finite():
        var shared_level := Brighton.matched_height(point,_brighton_north)
        if shared_level>0.0: level = lerpf(level,_base_city_route_level(lat,lon,"Q"),shared_level)
    if route_id in ["D","N"]:
        var shared_level := fourth.corridor_weight(point)
        if shared_level>0.0: level = lerpf(level,_base_city_route_level(lat,lon,"R"),shared_level)
    if route_id in ["G","FX"]:
        var at := culver.offset_at(point)
        var shared_level := culver.height_blend(at)
        if shared_level>0.0:
            var local_level := _base_city_route_level(lat,lon,"F")
            if route_id=="FX": local_level -= culver.below_local(at)
            level = lerpf(level,local_level,shared_level)
    return shared_rail.crossing_149_height(point,route_id,level) + RailCrossings.offset(point,route_id)


func _base_city_route_level(lat: float, lon: float, route_id: String) -> float:
    if citywide_mode:
        route_id = {"7X":"7","6X":"6","Z":"J"}.get(route_id,route_id)
    var baseline := float(FAMILIES.get(route_id,0.0)) + _grade_detail(lat,route_id)
    if route_id == "1":
        var valley := smoothstep(40.8121,40.8145,lat)*(1.0-smoothstep(40.8162,40.8202,lat))
        baseline += 12.0*valley + 10.0*smoothstep(40.8594,40.8635,lat)
    if citywide_mode and _depth_anchors.has(route_id):
        var p := project(lat,lon)
        for anchor: Vector3 in _depth_anchors[route_id]:
            var d := Vector2(p.x-anchor.x,p.z-anchor.z).length()
            baseline = lerpf(baseline,anchor.y,1.0-smoothstep(115,580,d))
    if not citywide_mode: return baseline
    baseline = rail_corridors.level(lat,lon,route_id,baseline)
    if not city_heights.has(route_id): return baseline
    var point := project(lat,lon)
    var key := Vector2i(floori(point.x/800.0),floori(point.z/800.0))
    var bins: Dictionary = city_heights[route_id]
    var best := INF
    var total := 0.0
    var weights := 0.0
    for anchor: Vector3 in bins.get(key,[]):
        var distance := Vector2(point.x-anchor.x,point.z-anchor.z).length()
        if distance > 930: continue
        best = minf(distance,best)
        var weight := pow(1.0-smoothstep(0.0,930.0,distance),4)/maxf(10.0,distance)
        total += weight*anchor.y
        weights += weight
    if weights <= 0.0: return baseline
    return lerpf(baseline,total/weights,1.0-smoothstep(430.0,900.0,best))

func _rail_level(lat: float, lon: float, route_id: String, variant := "") -> float:
    var base := route_level(lat,lon,route_id)
    if not citywide_mode: return base
    if route_id in ["E","FX"]:
        var queens_grade := queens_boulevard.express_grade_weight(project(lat,lon))
        if queens_grade>0.0: base = lerpf(base,_base_city_route_level(lat,lon,"F"),queens_grade)
    base = flatbush.level(project(lat,lon),route_id,variant,base)
    if route_id in ["6","6X"]: base = pelham.level(project(lat,lon),route_id,base)
    if RailCorridors.is_canal_bridge(route_id,variant):
        base += RailCrossings.canal_bridge_offset(project(lat,lon))
    if route_id in Culver.ROUTES:
        var at := culver.offset_at(project(lat,lon))
        var fitted := culver.grade_profile(at)
        if fitted.y>0.0:
            if route_id=="FX": fitted.x -= culver.below_local(at)
            base = lerpf(base,fitted.x,fitted.y)
    if shared_rail.corrections.has(route_id):
        base = shared_rail.level(project(lat,lon),route_id,base)
    if route_id in ["E","J","Z"] and variant!="jamaica_179_peak" and by_id.has(CityScope.JAMAICA_LOWER):
        base = _archer_elevation(project(lat,lon),route_id,base)
    var deck := ""
    if CityScope.uses_lexington_express(route_id,variant):
        deck = CityScope.LEXINGTON_EXPRESS
    elif route_id in ["N","R","W"]:
        deck = CityScope.LEXINGTON_BROADWAY
    if not deck.is_empty() and by_id.has(CityScope.LEXINGTON_EXPRESS):
        var anchor: Vector3 = placements[by_id[deck]].origin
        var position := project(lat,lon)
        var distance := Vector2(position.x-anchor.x,position.z-anchor.z).length()
        return lerpf(base,anchor.y,1.0-smoothstep(108.0,490.0,distance))
    return base


func _archer_elevation(point: Vector3, route: String, base: float) -> float:
    var west := placements[by_id[CityScope.SUTPHIN_UPPER]].origin
    var east := placements[by_id[CityScope.JAMAICA_UPPER]].origin
    var axis := Vector2(east.x-west.x,east.z-west.z)
    var run := axis.length()
    if run<320.0: return base
    var direction := axis/run
    var offset := Vector2(point.x-west.x,point.z-west.z)
    var along := offset.dot(direction)
    var lateral := absf(offset.cross(direction))
    var amount := smoothstep(-286.0,-102.0,along)*(1.0-smoothstep(run+102.0,run+286.0,along))
    amount *= 1.0-smoothstep(29.0,62.0,lateral)
    if amount<=.0: return base
    var blend := smoothstep(108.0,run-108.0,along)
    var top := lerpf(west.y,east.y,blend)
    var rise := lerpf(CityScope.SUTPHIN_RISE,CityScope.JAMAICA_RISE,blend)
    return lerpf(base,top if route=="E" else top-rise,amount)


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
        if citywide_mode and id in Flatbush.IRT_STOPS+Flatbush.BRIGHTON_STOPS:
            var public_route := "2" if id in Flatbush.IRT_STOPS else "Q"
            baseline = flatbush.level(position,public_route,"",route_level(station.lat,station.lon,public_route))
        if citywide_mode and pelham.has_station(id): baseline = pelham.level(position,"6",baseline)
        if citywide_mode and id == "Q01":
            baseline += RailCrossings.canal_bridge_offset(position)
        if citywide_mode and CityScope.is_archer_deck(id):
            var grade: float = terrain.ground_at(position.x,position.z)
            if is_finite(grade):
                baseline = grade-9.0+float(station.get("rail_level_offset",0.0))
        if citywide_mode and id in [CityScope.LEXINGTON_BROADWAY,CityScope.LEXINGTON_EXPRESS]:
            var local: Dictionary = stops[by_id[CityScope.LEXINGTON_LOCAL]] if by_id.has(CityScope.LEXINGTON_LOCAL) else station
            var top := route_level(local.lat,local.lon,"6")
            baseline = top-(CityScope.LEXINGTON_LOCAL_TO_EXPRESS if id==CityScope.LEXINGTON_EXPRESS else CityScope.LEXINGTON_LOCAL_TO_BROADWAY)
        if citywide_mode and AuthoredLineOne.supports(id) and forward.z>0.0:
            forward = -forward
        station["rail_baseline"] = baseline
        station["ground_navd88_m"] = evidence.ground_by_station.get(id,NAN)
        nearest.y = baseline
        station["preview_route"] = chosen_route
        station["anchor_delta_m"] = Vector2(nearest.x-position.x,nearest.z-position.z).length()
        station["environment"] = _public_environment(station) if citywide_mode and station.get("borough","M") != "M" else String(level.get("environment",
            "elevated" if chosen_route == "1" and id in ELEVATED_ONE else "open" if id == "109" else "tunnel"))
        if citywide_mode and not AuthoredLineOne.supports(id) and not Brighton.four_tracks(id) and id not in Flatbush.IRT_STOPS+Flatbush.BRIGHTON_STOPS \
                and not pelham.has_station(id):
            nearest.x = position.x
            nearest.z = position.z
        if citywide_mode and id=="D43": forward = Vector3(-.14,0,-1).normalized()
        var frame := Transform3D(Basis(forward.cross(Vector3.UP),Vector3.UP,-forward),nearest)
        if citywide_mode and id in [CityScope.SUTPHIN_LOWER,CityScope.JAMAICA_LOWER]:
            frame.basis = placements[by_id[String(station.public_stop_id)]].basis
        if citywide_mode and id == CityScope.LEXINGTON_EXPRESS:
            frame.basis = placements[by_id[CityScope.LEXINGTON_LOCAL]].basis
        if _authored_entries.has(id):
            var entry := _authored_entries[id]
            var pin := project(float(entry.lat),float(entry.lon))
            pin.y = terrain.ground_at(pin.x,pin.z)
            if pin.is_finite(): frame = AuthoredLineOne.anchored_frame(id,frame,pin)
        if citywide_mode and flushing.has_station(id): frame = flushing.station_frame(id)
        if citywide_mode and queens_boulevard.has_station(id): frame = queens_boulevard.station_frame(id)
        if citywide_mode and id==CourtSquareG.STATION: frame = CourtSquareG.station_frame(frame,project)
        if citywide_mode and id==TwentyFirstG.STATION: twenty_first_g.configure(frame,project)
        if citywide_mode and id==ChurchAv.STATION: church_av.configure(frame,project)
        if citywide_mode and id in CulverLocal.STATIONS: frame = culver_local.fit_frame(id,frame,project)
        if citywide_mode and id==HoytCore.STATION: frame = hoyt_core.fit_frame(frame,project)
        placements.append(frame)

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
        var form := String(station.get("city_evidence",{}).get("form",evidence.used_form(String(station["id"]))))
        var transform := placements[i]
        var center := transform.origin
        var cell := Vector2i(floori(center.x/230.0),floori(center.z/230.0))
        var route := String(station["preview_route"])
        var preset := _finish(station)
        var is_island: bool = String(preset.get("form",form)) == "island" and String(station["environment"]) == "tunnel"
        var default_m := 166.0 if route.is_valid_int() else 182.0
        var half := .5 * clampf(float(preset.get("platform_m",default_m)),145.0,187.0)
        var baseline := float(station["rail_baseline"])
        var families := shared_rail.ownership(station,track_mesh._family) \
            if citywide_mode else [track_mesh._family(route)]
        var id := String(station.id)
        if citywide_mode and id==HoytCore.STATION and "G" not in families: families.append("G")
        # The six-car boarding edge ends before the straight tunnel throat.
        if citywide_mode and id==TIMES_SHUTTLE: half = SHUTTLE_DOCK_HALF
        if citywide_mode and TIMES_FOUR_TRACKS.has(id): half += float(TIMES_FOUR_TRACKS[id].stagger)
        if citywide_mode and (Brighton.four_tracks(id) or id=="D26"): families.append("Brighton")
        if citywide_mode and Fourth.has_station(id): families.append("Fourth Avenue")
        if citywide_mode and Culver.has_station(id): families.append("Culver")
        var rule := [transform,families,is_island,half,baseline,id]
        for x in range(-1,2):
            for z in range(-1,2):
                var bin := cell+Vector2i(x,z)
                if not widening_cells.has(bin): widening_cells[bin] = []
                widening_cells[bin].append(rule)

func _allow_tunnel_enclosure(point: Vector3) -> bool:
    var cell := Vector2i(floori(point.x/230.0),floori(point.z/230.0))
    for rule: Array in widening_cells.get(cell,[]):
        var frame: Transform3D = rule[0]
        var local := frame.affine_inverse()*point
        if absf(local.x) < 13.0 and absf(local.y) < 6.0 and absf(local.z) < float(rule[3])+20.8:
            return false
    return true


func _nearest_rule(point: Vector3, family: String, across: float, along: float, aligned := false,
        exclude_stop := "", heading := Vector3.ZERO) -> Array:
    var cell := Vector2i(floori(point.x/230.0),floori(point.z/230.0))
    var best := INF
    var result: Array = []
    for rule: Array in widening_cells.get(cell,[]):
        if family not in rule[1] or (not exclude_stop.is_empty() and rule[5] == exclude_stop): continue
        var transform: Transform3D = rule[0]
        var local := transform.affine_inverse() * point
        var baseline: float = rule[4]
        var rail_y := minf(absf(point.y-baseline),absf(local.y)) if aligned else absf(point.y-baseline)
        if absf(local.x) > across or rail_y > 2.45 or absf(local.z) > along: continue
        var distance := absf(local.x)*3.2+absf(local.z)*.18
        distance += 28.0*(1.0-_station_axis_influence(transform,local,heading))
        if distance >= best: continue
        best = distance
        result = [transform,local,rule[2],rule[3],baseline,rule[5]]
    return result

func _terminal_crossover(route: String) -> Array[Dictionary]:
    if not citywide_mode: return []
    if route=="1" and is_instance_valid(_authored_link):
        return [_authored_link.terminal_crossover(route)]
    if route in ["2","5"]:
        var flatbush := preload("res://scripts/manhattan/flatbush_terminal_rail.gd").crossovers(project)
        if route == "5": return [flatbush]
        var wakefield := preload("res://scripts/manhattan/wakefield_terminal_rail.gd").movement(project)
        return [flatbush,wakefield]
    return [rail_corridors.passenger_crossover(route)]


func _line_one_path(route: String, points: PackedVector3Array) -> PackedVector3Array:
    if route == "1" and is_instance_valid(_authored_link):
        return _authored_link.splice(route,points)
    var fitted := shared_rail.smooth_approach(route,points) if citywide_mode else points
    if citywide_mode and route in CulverLocal.ROUTES:
        fitted = culver_local.fit_bergen(fitted)
    if citywide_mode and route in ChurchAv.ROUTES:
        fitted = church_av.fit(fitted,route)
    if citywide_mode and route=="G" and by_id.has("G24") and by_id.has("G26"):
        fitted = crosstown_north.fit(fitted,project,placements[by_id["G24"]],placements[by_id["G26"]])
        var frames := {}
        for stop in ["G26","G28","G29","G30","G31","G32","G33"]:
            if by_id.has(stop): frames[stop] = placements[by_id[stop]]
        fitted = crosstown_north.fit_middle(fitted,project,frames)
        if twenty_first_g.deck!=null:
            fitted = twenty_first_g.ensure_dock(fitted)
        if by_id.has(CourtSquareG.STATION):
            fitted = court_square_g_approach.fit(fitted,project,
                placements[by_id[CourtSquareG.STATION]],placements[by_id["G24"]],twenty_first_g.spacing)
        return fitted
    return fitted


func _line_one_right(route: String, point: Vector3, fallback: Vector3) -> Vector3:
    if route!="1" or not is_instance_valid(_authored_link): return fallback
    return _authored_link.right_at(point,fallback)


func _local_spacing(point: Vector3, family: String, route := "", variant := "") -> float:
    if citywide_mode:
        var church_spacing := church_av.spacing(point,route)
        if is_finite(church_spacing): return church_spacing
        var hoyt_spacing := hoyt_core.spacing(point,route)
        if is_finite(hoyt_spacing): return hoyt_spacing
        if route in CulverLocal.ROUTES:
            var local_width := culver_local.spacing(point)
            if is_finite(local_width): return local_width
        if route=="G":
            var court_approach := court_square_g_approach.spacing(point)
            if is_finite(court_approach): return court_approach
            var twenty_first := twenty_first_g.spacing(point)
            if is_finite(twenty_first): return twenty_first
            var crosstown := crosstown_north.spacing(point)
            if is_finite(crosstown): return crosstown
        if route=="G" and by_id.has(CourtSquareG.STATION):
            var court_spacing := CourtSquareG.spacing(placements[by_id[CourtSquareG.STATION]],point)
            if is_finite(court_spacing): return court_spacing
        if route=="GS" and by_id.has(TIMES_SHUTTLE):
            var local := placements[by_id[TIMES_SHUTTLE]].affine_inverse()*point
            if local.z>=SHUTTLE_DOCK_HALF and local.z<SHUTTLE_DOCK_HALF+65.0:
                return lerpf(StationKit.TIMES_SQUARE_SHUTTLE_TRACK_OFFSET,StationKit.TRACK_X,
                    smoothstep(SHUTTLE_DOCK_HALF,SHUTTLE_DOCK_HALF+65.0,local.z))
        if route in StationKit.Stillwell.AXIS and by_id.has("D43"):
            var d := point.distance_to(placements[by_id["D43"]].origin)
            if d<188: return lerpf(StationKit.Stillwell.rail_half_pair(route),1.905,smoothstep(98,188,d))
        var times := _times_rail(point,route)
        if not times.is_empty():
            var width := float(times.inner) if route in times.express else float(times.outer)
            return lerpf(StationKit.TRACK_X,width,times.weight)
        var flushing_width := flushing.spacing(point,route)
        if is_finite(flushing_width): return flushing_width
        var queens_width := queens_boulevard.spacing(point,route,variant)
        if is_finite(queens_width): return queens_width
        var width := flatbush.width(point,route,variant)
        if is_finite(width): return width
        width = pelham.spacing(point,route)
        if is_finite(width): return width
    if citywide_mode and route in Fourth.ROUTES:
        var fourth_rule := _nearest_rule(point,"Fourth Avenue",7.0,183.0,true)
        var stop := String(fourth_rule[5]) if not fourth_rule.is_empty() else ""
        var local: Vector3 = fourth_rule[1] if not fourth_rule.is_empty() else Vector3.INF
        var half := float(fourth_rule[3]) if not fourth_rule.is_empty() else 0.0
        var width := fourth.width(point,route,variant,stop,absf(local.z),half)
        if is_finite(width): return width
    if citywide_mode and route in ["F","G"]:
        var culver_rule := _nearest_rule(point,"Culver",7.0,183.0,true)
        var stop := String(culver_rule[5]) if not culver_rule.is_empty() else ""
        var local: Vector3 = culver_rule[1] if not culver_rule.is_empty() else Vector3.INF
        var half := float(culver_rule[3]) if not culver_rule.is_empty() else 0.0
        var width := culver.width(point,route,stop,absf(local.z),half)
        if is_finite(width): return width
    if citywide_mode and route=="Q":
        var brighton_rule := _nearest_rule(point,"Brighton",7.0,183.0,true)
        var stop := String(brighton_rule[5]) if not brighton_rule.is_empty() else ""
        var local: Vector3 = brighton_rule[1] if not brighton_rule.is_empty() else Vector3.INF
        var half := float(brighton_rule[3]) if not brighton_rule.is_empty() else 0.0
        var width := brighton.local_width(point,stop,absf(local.z),half)
        if width>Brighton.THROUGH_OFFSET: return width
    if is_instance_valid(_authored_link):
        var old_spacing: float = _authored_link.spacing(point,family)
        if is_finite(old_spacing): return old_spacing
    var rule := _nearest_rule(point,family,5.2,170.0,true)
    if rule.is_empty() or not rule[2]: return 1.905
    var local: Vector3 = rule[1]
    var half: float = rule[3]
    var stop := String(rule[5])
    var authored := citywide_mode and AuthoredLineOne.supports(stop)
    var scale := AuthoredLineOne.track_offset(stop) if authored else 3.75
    if citywide_mode and stop == "725": scale = TIMES_FLUSHING_OFFSET
    if citywide_mode and stop == "902": scale = StationKit.TIMES_SQUARE_SHUTTLE_TRACK_OFFSET
    if authored: half = float(AuthoredLineOne.HALF_RAIL_RENDER[stop])
    return lerpf(1.905,scale,1.0-smoothstep(half,half+65.0,absf(local.z)))

func _times_rail(point: Vector3, route: String) -> Dictionary:
    for id: String in TIMES_FOUR_TRACKS:
        var deck: Dictionary = TIMES_FOUR_TRACKS[id]
        if route not in deck.routes or not by_id.has(id): continue
        var frame := placements[by_id[id]]
        var at := frame.affine_inverse()*point
        var hold := TIMES_PLATFORM_M*.5+float(deck.stagger)+TIMES_PORTAL_HOLD_M
        if absf(at.x)>24.0 or (id!="D15" and absf(at.y)>3.0) or absf(at.z)>=hold+TIMES_TRACK_BLEND_M: continue
        var weight := (1.0-smoothstep(hold,hold+TIMES_TRACK_BLEND_M,absf(at.z))) \
            *(1.0-smoothstep(14.0,24.0,absf(at.x)))
        if id=="D15":
            # The downtown express is outside. Each service pair therefore
            # has its own centreline, with the same half-spacing.
            var shift := 4.68 if route in deck.express else -4.68
            return {"center":frame*Vector3(shift,at.y,at.z),"weight":weight,"inner":6.89,"outer":6.89,"express":deck.express}
        return {"center":frame*Vector3(0,0,at.z),"weight":weight,"inner":deck.inner,"outer":deck.outer,"express":deck.express}
    return {}


static func _station_axis_influence(frame: Transform3D, local: Vector3, heading: Vector3) -> float:
    if heading==Vector3.ZERO: return 1.0
    var angled := smoothstep(.54,.78,absf(frame.basis.z.dot(heading)))
    # Keep the dock face where a turn enters it, but do not pull a crossing into the deck.
    return lerpf(1.0,angled,smoothstep(5.0,15.0,absf(local.x)))


func _platform_axis(point: Vector3, family: String, route := "", heading := Vector3.ZERO, variant := "") -> Vector3:
    var fitted := _station_axis(point,family,route,heading)
    if not citywide_mode: return fitted
    fitted = hoyt_core.align(point,fitted,route)
    if route in CulverLocal.ROUTES: fitted = culver_local.align(point,fitted)
    if route=="G":
        if by_id.has(CourtSquareG.STATION):
            fitted = CourtSquareG.align(placements[by_id[CourtSquareG.STATION]],point,fitted)
        fitted = twenty_first_g.align(point,fitted)
    if route=="GS" and by_id.has(TIMES_SHUTTLE):
        var shuttle := placements[by_id[TIMES_SHUTTLE]]
        var local := shuttle.affine_inverse()*point
        if local.z>=SHUTTLE_DOCK_HALF and local.z<SHUTTLE_REJOIN:
            # Keep the dock and throat straight, then meet the existing route without a hard side cutoff.
            local.x *= smoothstep(SHUTTLE_THROAT_END,SHUTTLE_REJOIN,local.z)
            return shuttle*local
    if route in StationKit.Stillwell.AXIS and by_id.has("D43"):
        var frame := placements[by_id["D43"]]
        var local := frame.affine_inverse()*point
        if local.length_squared()<220*220:
            var target := frame*Vector3(StationKit.Stillwell.rail_axis(route),0,local.z)
            return target.lerp(fitted,smoothstep(95,220,local.length()))
    var times := _times_rail(point,route)
    if not times.is_empty(): return fitted.lerp(times.center,times.weight)
    fitted = flatbush.align(point,fitted,route,variant)
    fitted = flushing.align(point,pelham.align(point,fitted,route),route)
    return queens_boulevard.align(point,fitted,route,variant)

func _station_axis(point: Vector3, family: String, route: String, heading: Vector3) -> Vector3:
    # The 5 serves the 2/5 platform at 149 St, not the nearby crossing 4 platform.
    var other_level := "415" if citywide_mode and route == "5" else ""
    if not citywide_mode: heading = Vector3.ZERO
    var rule := _nearest_rule(point,"Brighton",37.0,174.0,false,"",heading) if citywide_mode and route in ["B","Q"] else []
    if rule.is_empty() and citywide_mode and route in Fourth.ROUTES:
        rule = _nearest_rule(point,"Fourth Avenue",37.0,174.0,false,"",heading)
    if rule.is_empty() and citywide_mode and route in Culver.ROUTES:
        rule = _nearest_rule(point,"Culver",37.0,174.0,false,"",heading)
    if rule.is_empty(): rule = _nearest_rule(point,family,48.0 if family == "GS" else 37.0,174.0,false,other_level,heading)
    if rule.is_empty(): return point
    var transform: Transform3D = rule[0]
    var local: Vector3 = rule[1]
    var half: float = rule[3]
    var terminal := String(rule[5]) == "902"
    var full_width := 37.0 if terminal else 26.0
    var capture_width := 48.0 if terminal else 37.0
    var amount := (1.0-smoothstep(half,half+69.0,absf(local.z))) * (1.0-smoothstep(full_width,capture_width,absf(local.x)))
    amount *= _station_axis_influence(transform,local,heading)
    var stop := String(rule[5])
    var target := AuthoredLineOne.axis_x(stop,local.z) if citywide_mode else 0.0
    local.x = lerpf(local.x,target,amount)
    if not (citywide_mode and route=="FX" and stop=="F21"):
        local.y *= 1.0-amount
    return transform*local

func _platform_lead(point: Vector3, family: String, outward: Vector3) -> Vector3:
    if citywide_mode and by_id.has("D43"):
        var terminal := placements[by_id["D43"]]
        if point.distance_to(terminal.origin)<12:
            return terminal*Vector3(0,0,92*signf(outward.dot(terminal.basis.z)))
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


func _replaced_rail_visual(a: Vector3,b: Vector3,family: String) -> bool:
    if not citywide_mode or family != "Broadway–7 Av": return false
    if is_instance_valid(_authored_link) and _authored_link.replaces(a,b,family): return true
    var midpoint := a.lerp(b,.5)
    for id in ["139","142"]:
        if not by_id.has(id): continue
        var frame := placements[by_id[id]]
        var at := frame.affine_inverse()*midpoint
        if absf(at.y) < .35 and absf(at.z) < float(AuthoredLineOne.HALF_RAIL_RENDER[id])-.42 \
                and absf(at.x-AuthoredLineOne.axis_x(id,at.z)) < 1.07:
            return true
    return false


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
    _walker_shape = shape
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position.y = .885
    body.add_child(collider)
    camera.position.y = EYE
    camera.near = .10
    camera.far = 3000.0 if citywide_mode else WALK_VIEW
    camera.fov = 64.0
    body.add_child(camera)
    camera.make_current()
    fly_camera.name = "FreeCamera"
    fly_camera.near = camera.near
    fly_camera.far = camera.far
    fly_camera.fov = camera.fov
    add_child(fly_camera)
    _fly_fill.light_color = Color("#e2ebf2")
    _fly_fill.light_energy = 0.0
    _fly_fill.omni_range = 33.0
    _fly_fill.shadow_enabled = false
    _fly_fill.hide()
    fly_camera.add_child(_fly_fill)

func toggle_free_camera() -> void:
    if not citywide_mode or not network_built or controls_blocked() or passenger.transitioning():
        return
    if fly_camera.current:
        _fly_land_requested = true
        return
    fly_camera.global_transform = camera.global_transform
    fly_camera.make_current()
    _sync_street_links()
    _fly_notice_until = 0
    _fly_refresh = 0.0
    members.show()
    track_mesh.show()
    _prepare_street_paving()
    if not terrain.show_walkable(body.global_position):
        terrain.show_overview()
    _publish_street_entrances()
    street_paving.show()
    _update_times_square_landmarks(fly_camera.global_position)
    track_mesh.stream_view(fly_camera.global_position,3)
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()


func _update_flight_view(delta: float) -> void:
    var eye := fly_camera.global_position
    _fly_refresh -= delta
    if _fly_refresh <= 0.0:
        _stream_flight_stations(eye,1)
        _fly_refresh = .18
    track_mesh.stream_view(eye,3)
    if is_instance_valid(_authored_link): _authored_link.update_observer(eye)
    var grade: float = terrain.ground_at(eye.x,eye.z)
    if is_finite(grade) and not terrain.get("_walking"):
        terrain.show_walkable(eye)
        _publish_street_entrances()
    var above := smoothstep(-1.8,1.8,eye.y-grade) if is_finite(grade) else 1.0
    daylight.visible = above > .01
    daylight.light_energy = .66*above
    world_environment.background_color = Color("#141c22").lerp(Color("#67828e"),above)
    world_environment.ambient_light_energy = lerpf(.31,.66,above)
    world_environment.ambient_light_color = Color("#e0e0d2").lerp(Color("#dce8f1"),above)
    passage_fill.hide()
    _fly_fill.visible = above < .99
    _fly_fill.light_energy = .72*(1.0-above)
    if not borough_map.opened:
        var trains := traffic.sample_near(eye,920.0,95.0,[],train_draw.visible_consist_ids())
        train_draw.update_trains(trains,eye,traffic.pose_at,Vector3.INF,"",Callable(),
            minf(.075,delta),Callable(),_visual_station_door_side)
        last_fleet_view = true
    _update_transfer_hint()


func _stream_flight_stations(at: Vector3, budget: int) -> void:
    var nearest: Array[Vector2] = []
    for i in placements.size():
        if i == current_index and station_nodes.has(i): continue
        var frame: Transform3D = placements[i]
        var offset := frame.affine_inverse()*at
        var half := .5*float(stops[i].get("platform_m",170.0))
        var distance := Vector2(offset.x,maxf(0.0,absf(offset.z)-half)).length()
        if distance < FLIGHT_STATION_RANGE:
            nearest.append(Vector2(i,distance+.18*absf(offset.y)))
    nearest.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.y < b.y)
    nearest.resize(mini(nearest.size(),FLIGHT_STATION_CAP))
    var wanted := {}
    for entry in nearest: wanted[int(entry.x)] = true
    for i: int in _fly_models.keys():
        if i not in wanted:
            var model: Node3D = _fly_models[i]
            _fly_stations.remove_child(model)
            model.queue_free()
            _fly_models.erase(i)
    for entry in nearest:
        var i := int(entry.x)
        if _fly_models.has(i): continue
        if budget <= 0: break
        var model := _build_station_model(i,_fly_stations)
        for collider: CollisionObject3D in model.find_children("*","CollisionObject3D",true,false):
            collider.collision_layer = FLIGHT_COLLISION
            collider.collision_mask = 0
        _fly_models[i] = model
        budget -= 1


func _flight_floor_owner(collider: Node) -> Dictionary:
    if is_instance_valid(_authored_link) and _authored_link.is_ancestor_of(collider):
        var south: int = by_id["142"]
        var north: int = by_id["139"]
        var at := fly_camera.global_position
        var i := south if at.distance_squared_to(placements[south].origin) \
            < at.distance_squared_to(placements[north].origin) else north
        return {"index":i,"corridor":true}
    for i: int in _street_links:
        var entry: Node3D = _street_links[i]
        if entry.is_ancestor_of(collider): return {"index":_street_owner(i),"mouth":i,"entrance":true}
    if is_instance_valid(active_passage) and active_passage.is_ancestor_of(collider):
        return {"index":current_index,"passage":true}
    var node := collider
    while node != null and node != self:
        if node.has_meta("flight_floor_station"):
            return {"index":int(node.get_meta("flight_floor_station"))}
        node = node.get_parent()
    return {}


func _flight_has_room(feet: Vector3) -> bool:
    var probe := PhysicsShapeQueryParameters3D.new()
    probe.shape = _walker_shape
    probe.transform.origin = feet+Vector3.UP*.90
    probe.collision_mask = 1 | FLIGHT_COLLISION
    probe.exclude = [body.get_rid()]
    return get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()


func _flight_landing(eye: Vector3) -> Dictionary:
    var grade: float = terrain.ground_at(eye.x,eye.z)
    var ray := PhysicsRayQueryParameters3D.create(eye+Vector3.UP*.05,eye-Vector3.UP*5.0,
        1 | FLIGHT_COLLISION,[body.get_rid()])
    var hit := get_world_3d().direct_space_state.intersect_ray(ray)
    if not hit.is_empty() and (hit.normal as Vector3).y > .66:
        var floor_at: Vector3 = hit.position
        var owner := _flight_floor_owner(hit.collider)
        if not owner.is_empty() and (not is_finite(grade) or eye.y < grade+.05 \
                or floor_at.y >= grade-.055 or owner.get("entrance",false)):
            var i: int = owner.index
            var allow_floor := owner.has("entrance") or owner.has("passage") or owner.has("corridor")
            if not allow_floor:
                var local := placements[i].affine_inverse()*floor_at
                allow_floor = local.y < 3.78
                if AuthoredLineOne.supports(String(stops[i].id)):
                    allow_floor = local.y < 3.78 or eye.y < grade
            var feet := floor_at+Vector3.UP*.034
            if allow_floor and _flight_has_room(feet):
                owner["feet"] = feet
                return owner
    if not is_finite(grade) or eye.y < grade-.08: return {}
    var feet := Vector3(eye.x,grade+.026,eye.z)
    if citywide_mode:
        _update_times_square_landmarks(feet)
        if _landmark_footprints.contains(Vector2(feet.x,feet.z)): return {}
    if terrain.street_open_at(feet) or not _flight_has_room(feet): return {}
    return {"feet":feet,"street":true}


func _land_free_camera() -> void:
    _fly_land_requested = false
    var landing := _flight_landing(fly_camera.global_position)
    if landing.is_empty():
        _fly_notice_until = Time.get_ticks_msec()+3600
        _update_transfer_hint()
        return
    var yaw := fly_camera.global_rotation.y
    var pitch := fly_camera.global_rotation.x
    var feet: Vector3 = landing.feet
    if passenger.is_aboard(): _end_passenger_ride()
    train_draw.clear()
    _close_flight_view()
    camera.make_current()
    if not landing.get("passage",false): _remove_passage()
    if landing.get("street",false):
        body.global_position = feet
        _enable_city_street()
    elif not landing.get("passage",false):
        _leave_street()
        if landing.has("mouth"): _activate_mouth(landing.mouth)
        _show_station(int(landing.index),false)
        body.global_position = feet
        if landing.get("entrance",false): _enter_city_entrance(int(landing.index))
    else:
        body.global_position = feet
        _scene_lighting(false,true)
        passage_fill.global_position = feet+Vector3.UP*2.35
    body.rotation.y = yaw
    camera.rotation.x = pitch
    body.velocity = Vector3.ZERO
    body.reset_physics_interpolation()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()


func _close_flight_view() -> void:
    _fly_land_requested = false
    for model: Node3D in _fly_models.values():
        _fly_stations.remove_child(model)
        model.queue_free()
    _fly_models.clear()
    _fly_fill.hide()


func fly_step(delta: float, wish: Vector3, fast: bool) -> void:
    var direction := fly_camera.global_basis * Vector3(wish.x,0.0,wish.z) + Vector3.UP*wish.y
    fly_camera.global_position += direction.limit_length()*(25.0 if fast else 8.0)*delta

func walk_speed(normal: float, sprinting: bool) -> float:
    return normal * (1.65 if sprinting else 1.0)

func _flat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    return material

func _request_exit_fast_travel(id: String) -> void:
    if _map_travel_pending or not citywide_mode or not borough_map.opened: return
    var entry: Dictionary = _street_records.get(id,{})
    if entry.is_empty():
        borough_map.set_fast_travel_status("У этого выхода пока нет проверенной точки на улице.")
        return
    if not entry.get("exit_allowed",false):
        borough_map.set_fast_travel_status("Этот вход не обозначен как выход на улицу.")
        return
    _map_travel_pending = true
    borough_map.set_fast_travel_status("Проверяю площадку у выхода…")
    var result: Dictionary = await travel_to_public_entrance(entry)
    _map_travel_pending = false
    if not result.get("ok",false):
        borough_map.set_fast_travel_status(String(result.get("reason","К этому выходу пока нельзя переместиться.")))
        return
    selector.set_current_station(street_entrance_index)
    borough_map.set_fast_travel_status("")
    borough_map.set_open(false)
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _map_open_changed(opened: bool) -> void:
    if opened: controls_reference.set_open(false)
    if opened and selector.has_open_panel():
        var previous: int = selector.saved_mouse_mode()
        selector.close_station_panel()
        borough_map.remember_mouse_mode(previous)
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    selector.map_open = opened
    selector.visible = not opened
    transfer_hud.visible = not opened
    _update_train_wait_button()

func show_overview() -> void:
    selector.close_station_panel()
    if current_index < 0:
        select_station(_first_station())
    var station := street_entrance_index if street_active and not last_map_entry.is_empty() else current_index
    selector.set_current_station(station)
    borough_map.open_overview()

func _focus_city_station(index: int) -> void:
    if index >= 0 and index < stops.size(): borough_map.focus_station(String(stops[index].get("public_stop_id",stops[index].id)))


func select_station(index: int) -> void:
    if index < 0 or index >= stops.size(): return
    if fly_camera.current: _close_flight_view()
    if passenger.is_aboard(): _end_passenger_ride()
    passenger_notice_until = 0
    _wait_message_until = 0
    _show_station(index,true)


func _show_station(index: int, place_observer: bool) -> void:
    if place_observer:
        borough_map.set_open(false)
        _remove_passage()
        _leave_street()
    else:
        terrain.clear_surface()
    var station: Dictionary = stops[index]
    var key := _complex_key(station)
    if not track_ready:
        track_mesh.configure_enclosures(terrain.navd88_at,_allow_tunnel_enclosure)
        track_mesh.replace_station_visuals(_replaced_rail_visual)
        track_mesh.build(lines,project,_rail_level,_local_spacing,_platform_axis,_platform_lead,_allows_track_span,citywide_mode,_line_one_path)
        if is_instance_valid(_authored_link): _authored_link.build_art()
        track_mesh.add_terminal_crossing("HudsonYardsApproach",traffic.terminal_mesh_paths("726"))
        track_mesh.add_terminal_crossing("FlatbushAvApproach",traffic.terminal_mesh_paths("247"))
        track_mesh.add_terminal_crossing("WakefieldApproach",traffic.terminal_mesh_paths("201"))
        track_ready = true
    # The paid connector already loads both complexes. Keep the platforms and
    # their signed approaches alive while the player switches between them.
    var same_times_square_scene := citywide_mode and [loaded_complex,key].all(
        func(complex: String) -> bool: return complex in ["609","611"]) and station_nodes.has(index)
    if loaded_complex != key and not same_times_square_scene:
        _make_complex(key)
    var model := station_nodes[index] as Node3D
    for other: int in station_nodes:
        var nearby: Node3D = station_nodes[other]
        nearby.visible = other == index
        nearby.set_lighting_active(other == index)
        nearby.process_mode = Node.PROCESS_MODE_INHERIT if other == index else Node.PROCESS_MODE_DISABLED
    current_index = index
    if citywide_mode:
        if not passenger.is_aboard() and _walkable_transfer_targets(index).is_empty():
            _build_street_entrance(index)
        _use_street_link(index)
    if place_observer:
        body.global_position = model.to_global(model.walk_spawn(1) + Vector3.UP*.044)
        _last_platform_floor = body.global_position
        body.global_rotation = model.global_rotation
        body.velocity = Vector3.ZERO
        camera.rotation = Vector3(deg_to_rad(-5.0),0,0)
        camera.make_current()
    members.show()
    track_mesh.show()
    if citywide_mode: track_mesh.stream_view(body.global_position,12)
    selector.set_current_station(index)
    transfer_hud.visible = not borough_map.opened
    _update_transfer_hint()
    _update_train_wait_button()
    arrivals.refresh()
    var outside: bool = station["environment"] != "tunnel"
    _scene_lighting(outside)
    if outside: _show_station_ground(index)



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
    var cut := 6.8
    if citywide_mode and (Brighton.four_tracks(String(stops[index].id)) or Culver.has_station(String(stops[index].id)) \
            or pelham.has_station(String(stops[index].id))):
        var deck: Dictionary = model.boarding_geometry()
        cut = float(deck.outer)+(3.05 if deck.form=="dual" else .18)
    terrain.show_station_ground(sill,sill,frame,half,cut)
    world_environment.background_color = Color("#67828e")

func _leave_street() -> void:
    street_active = false
    _inside_street_entrance = false
    arrival_deck = false
    last_map_entry.clear()
    if is_instance_valid(arrival_marker):
        remove_child(arrival_marker)
        arrival_marker.queue_free()
    arrival_marker = null
    street_paving.hide()
    street_jump_speed = 0.0
    body.collision_mask = 1
    terrain.clear_surface()

func _surface_landmark(at: Vector3) -> Vector3:
    var value: float = terrain.ground_at(at.x,at.z)
    if is_finite(value):
        return Vector3(at.x,value,at.z)
    for radius in [3.0,6.0,12.0,18.0,24.0]:
        for heading in 12:
            var turn := TAU*float(heading)/12.0
            var point := Vector2(at.x,at.z)+Vector2(cos(turn),sin(turn))*float(radius)
            value = terrain.ground_at(point.x,point.y)
            if is_finite(value): return Vector3(point.x,value,point.y)
    return Vector3.INF

func _spawn_on_city_street() -> bool:
    var index := int(by_id.get("R26",-1))
    if index < 0: return false
    select_station(index)
    _prepare_street_paving()
    if not _build_street_entrance(index): return false
    street_entrance = _street_links[index]
    street_entrance_index = index
    for id in ["139","142"]:
        var other := int(by_id.get(id,-1))
        if other >= 0 and other != index: _build_street_entrance(other)
    _publish_street_entrances()
    var street: Vector3 = street_entrance.street_position()
    var outward: Vector3 = street_entrance.street_out()
    body.global_position = street+outward*2.45+Vector3.UP*.026
    body.rotation.y = PassengerRide.heading_yaw(-outward)
    camera.rotation.x = deg_to_rad(-6.0)
    _enable_city_street()
    return true


func _prepare_street_paving() -> void:
    if street_data_ready: return
    street_paving.setup(project,terrain.ground_at,NYCTerrain.STREET_ARCHIVE if citywide_mode else "res://data/manhattan_street_centerlines.json")
    street_data_ready = true


const BrightonLocal := preload("res://scripts/manhattan/brighton_local_headhouse.gd")
const Lenox145 := preload("res://scripts/manhattan/lenox_145_public_access.gd")
const Newkirk := preload("res://scripts/manhattan/newkirk_headhouse.gd")
const StreetBuilder := preload("res://scripts/manhattan/street_builder.gd")
var _last_street_scan := Vector3.INF
var _street_choices: Array[Dictionary] = []
var _street_failed := {}
var _street_index := {}
var _street_aliases: Dictionary[String,String] = {}
var _street_records: Dictionary[String,Dictionary] = {}
var _street_timer := 0.0
var _map_jump_pending := false

func _build_street_entrance(index: int, official_id := "", held_mouth: Node3D = null) -> bool:
    _prepare_street_paving()
    return StreetBuilder.build(self,index,official_id,held_mouth)


func _sync_street_links() -> void:
    for index: int in _street_links:
        var link: Node3D = _street_links[index]
        var at_chambers: bool = current_index>=0 and String(stops[current_index].id)=="137" \
            and link.get_meta("official_id","") in StationKit.ChambersMezzanine.WEST_STAIRS
        var at_newkirk: bool = current_index>=0 and String(stops[current_index].id)==Newkirk.STOP \
            and link is Newkirk.Door
        var at_lenox: bool = current_index>=0 and String(stops[current_index].id)==Lenox145.STOP \
            and link is Lenox145.Door
        var enabled: bool = street_active or fly_camera.current \
            or ((index == current_index or (link.has_meta("rockefeller") and _street_owner(index)==current_index) or at_chambers or at_newkirk or at_lenox) and not is_instance_valid(active_passage))
        link.visible = enabled
        link.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
        if link is BrightonLocal.Door:
            var local_house := link.get_parent() as BrightonLocal
            local_house.visible = enabled
            local_house.process_mode = link.process_mode
        if link is ContinuousEntrance:
            link.set_interior_visible(enabled and not street_active and not fly_camera.current)
    for group_name: String in ["NewkirkPlazaHeadhouse","Lenox145PublicAccess"]:
        var house := get_node_or_null(group_name) as Node3D
        if house != null:
            house.visible = _street_links.values().any(func(link: Node3D) -> bool:
                return link.get_parent()==house and not link.is_queued_for_deletion() and link.visible)
            house.process_mode = Node.PROCESS_MODE_INHERIT if house.visible else Node.PROCESS_MODE_DISABLED
    if street_active and not fly_camera.current: track_mesh.visible = _brighton_street_view()
    for index: int in transfer_portals:
        var portal: Node3D = transfer_portals[index]
        var shared := not _has_separate_transfer(index) and _street_links.has(index) and not _street_links[index] is AuthoredStreetLink
        var opened := index in [_world_passage_from,_world_passage_to] or (index == current_index and shared)
        if is_instance_valid(_times_upper_portal) and stops[index].id=="127":
            var other := _world_passage_to if index==_world_passage_from else _world_passage_from
            var above := opened and _transfer_portal_for(index,other)==_times_upper_portal
            _times_upper_portal.visible = not above
            _times_upper_portal.process_mode = Node.PROCESS_MODE_DISABLED if above else Node.PROCESS_MODE_INHERIT
            opened = opened and not above
        portal.visible = not opened
        portal.process_mode = Node.PROCESS_MODE_DISABLED if opened else Node.PROCESS_MODE_INHERIT
    for index: int in _separate_exit_portals:
        var exit_portal := _separate_exit_portals[index]
        var hide_exit := index in [_world_passage_from,_world_passage_to] or \
            (current_index==index and _street_links.has(index) and not _uses_east_53_side_stair(index))
        exit_portal.visible = not hide_exit
        exit_portal.process_mode = Node.PROCESS_MODE_DISABLED if hide_exit else Node.PROCESS_MODE_INHERIT

    if is_instance_valid(_east_53_side_exit):
        var index: int = _east_53_side_exit.get_parent().get_meta("flight_floor_station",-1)
        var hide_side := index in [_world_passage_from,_world_passage_to] or _uses_east_53_side_stair(index)
        _east_53_side_exit.visible = not hide_side
        _east_53_side_exit.process_mode = Node.PROCESS_MODE_DISABLED if hide_side else Node.PROCESS_MODE_INHERIT


func _uses_east_53_side_stair(index: int) -> bool:
    return _street_links.has(index) and _street_links[index].get_meta("official_id","")==StationKit.East53.SIDE_STAIR


func _use_street_link(index: int) -> void:
    var paired: Array = []
    if index>=0:
        match String(stops[index].id):
            "D15":
                for entry in StreetBuilder.options(self,index): paired.append(entry.id)
            "137": paired = StationKit.ChambersMezzanine.WEST_STAIRS
            Newkirk.STOP: paired = Newkirk.STREET_DOORS
            Lenox145.STOP: paired = Lenox145.STAIRS.keys()
    for official: String in paired:
        if not _street_links.values().any(func(link: Node3D) -> bool:
                return link.get_meta("official_id","")==official):
            if not _load_nearby_mouth(index,official):
                _street_failed[official] = true
    street_entrance_index = index
    street_entrance = _street_links.get(index)
    _sync_street_links()
    _publish_street_entrances()


func _index_street_pins() -> void:
    _street_aliases.clear()
    _street_records.clear()
    _street_index.clear()
    var owner := {}
    for i in stops.size():
        for entry in StreetBuilder.options(self,i):
            if not owner.has(entry.id) or str(stops[i].id)==str(entry.stop_id):
                owner[entry.id] = [i,entry]
    var ordered := owner.values()
    ordered.sort_custom(func(a: Array,b: Array) -> bool:
        return _street_priority(a[1],b[1]))
    var same_door := {}
    for pair: Array in ordered:
        var entry: Dictionary = pair[1]
        var official := String(entry.id)
        # One published doorway can be listed under two station complexes.
        # Retaining one mouth does not create a connection between their platforms.
        var key := "%.7f/%.7f/%s/%s/%s" % [entry.lat,entry.lon,entry.kind,
            entry.entry_allowed,entry.exit_allowed]
        if same_door.has(key):
            _street_aliases[official] = same_door[key]
            continue
        same_door[key] = official
        _street_records[official] = entry
        if not entry.entry_allowed and not Lenox145.STAIRS.has(official): continue
        var point: Vector3 = entry.point
        var cell := Vector2i(floori(point.x/96),floori(point.z/96))
        if not _street_index.has(cell): _street_index[cell] = []
        _street_index[cell].append(pair)


func _street_priority(a: Dictionary,b: Dictionary) -> bool:
    var a_source := _street_pin_rank(a)
    var b_source := _street_pin_rank(b)
    return a_source > b_source if a_source != b_source else String(a.id)<String(b.id)


func _street_pin_rank(entry: Dictionary) -> int:
    var id := String(entry.id)
    var stop := String(entry.stop_id)
    if stop in ["139","142"]: return 4
    if not preload("res://scripts/manhattan/street_entrance_art.gd").style(entry).is_empty(): return 3
    if not StreetBuilder.saved_position(id).is_empty(): return 2
    return 1


# A station has one active underground branch. Other nearby mouths have
# their own complete walks, with collisions enabled only on entry.
var _spare_key := -1

func _street_owner(key: int) -> int:
    return int(_street_links[key].get_meta("station_owner",key))


func _activate_mouth(key: int) -> int:
    var owner := _street_owner(key)
    if owner == key: return owner
    var chosen := _street_links[key]
    _street_links.erase(key)
    if _street_links.has(owner):
        _street_links[key] = _street_links[owner]
        _street_links[key].set_meta("station_owner",owner)
    _street_links[owner] = chosen
    return owner


func _load_nearby_mouth(index: int, id: String) -> bool:
    if _street_aliases.has(id) or not StreetBuilder.matches_street_owner(stops[index],_street_records.get(id,{})):
        return false
    for link: Node3D in _street_links.values():
        if link.get_meta("official_id","")==id: return true
    var active := _street_links.get(index) as Node3D
    _street_links.erase(index)
    var ok := _build_street_entrance(index,id,active)
    if active != null:
        if ok:
            _street_links[_spare_key] = _street_links[index]
            _street_links[_spare_key].set_meta("station_owner",index)
            _spare_key -= 1
        _street_links[index] = active
    elif ok and index == current_index:
        street_entrance = _street_links[index]
    return ok


func _update_times_square_landmarks(at: Vector3) -> void:
    if not citywide_mode: return
    var center := project(40.755983,-73.986229)
    var near := Vector2(at.x-center.x,at.z-center.z).length_squared() <= pow(TIMES_SQUARE_SURFACE_RANGE,2)
    var rock := project(40.75875,-73.97874)
    near = near or Vector2(at.x-rock.x,at.z-rock.z).length_squared() <= 850.0*850.0
    if is_instance_valid(_times_square_landmarks):
        _times_square_landmarks.visible = near
        return
    if not near: return
    _times_square_landmarks = Node3D.new()
    _times_square_landmarks.name = "TimesSquareLandmarks"
    street_paving.add_child(_times_square_landmarks)
    for name: String in ["West","Central","East","RockefellerCenter"]:
        var group := Node3D.new()
        group.name = name
        _times_square_landmarks.add_child(group)
    TimesSquareLandmarkWest.build(_times_square_landmarks.get_node("West"),project,terrain.ground_at)
    TimesSquareLandmarkCentral.build(_times_square_landmarks.get_node("Central"),project,terrain.ground_at)
    TimesSquareLandmarkEast.build(_times_square_landmarks.get_node("East"),project,terrain.ground_at)
    preload("res://scripts/manhattan/rockefeller.gd").build(_times_square_landmarks.get_node("RockefellerCenter"),project,terrain.ground_at)
    for group: Node3D in _times_square_landmarks.get_children():
        for building: Node3D in group.get_children():
            var outline: PackedVector2Array = building.get_meta("footprint_xz",PackedVector2Array())
            _landmark_footprints.add_outline(outline)
    for mesh: GeometryInstance3D in _times_square_landmarks.find_children("*","GeometryInstance3D",true,false):
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _stream_sidewalk(at: Vector3) -> void:
    _update_times_square_landmarks(at)
    if at.distance_squared_to(_last_street_scan) < 2.25: return
    _last_street_scan = at
    var cell := Vector2i(floori(at.x/96),floori(at.z/96))
    var best := INF
    var selected := -1
    var pin := ""
    var seen := {}
    var changed := false
    for index: int in _street_links.keys():
        var link := _street_links[index]
        var point: Vector3 = link.street_position()
        var distance := Vector2(at.x-point.x,at.z-point.z).length()
        if distance > 95 and (not link is AuthoredStreetLink or link is Newkirk.Door or link is BrightonLocal.Door or link is Lenox145.Door) \
                and index != current_index:
            _street_links.erase(index)
            var removed := link.get_parent() if link is BrightonLocal.Door else link
            removed.get_parent().remove_child(removed)
            removed.queue_free()
            changed = true
        else:
            seen[link.get_meta("official_id")] = true
    var nearby: Array[Array] = []
    var nearest := Vector3.INF
    for x in range(-1,2):
        for z in range(-1,2):
            for pair: Array in _street_index.get(cell+Vector2i(x,z),[]):
                var entry: Dictionary = pair[1]
                if seen.has(entry.id) or _street_failed.has(entry.id): continue
                var point: Vector3 = entry.point
                var distance := Vector2(point.x-at.x,point.z-at.z).length()
                if distance>55.0: continue
                nearby.append(pair)
                if distance<best:
                    nearest = point
                    best = distance
    # Nearby openings are tried in the same order from either approach.
    var cluster := nearby.filter(func(pair: Array) -> bool:
        return (pair[1].point as Vector3).distance_squared_to(nearest)<169.0)
    if not cluster.is_empty():
        cluster.sort_custom(func(a: Array,b: Array) -> bool: return _street_priority(a[1],b[1]))
        selected = cluster[0][0]
        pin = cluster[0][1].id
    if selected >= 0:
        if _load_nearby_mouth(selected,pin):
            changed = true
        else:
            _street_failed[pin] = true
        _last_street_scan = Vector3.INF
    if changed:
        for group_name: String in ["NewkirkPlazaHeadhouse","Lenox145PublicAccess"]:
            var house := get_node_or_null(group_name) as Node3D
            if house != null and not _street_links.values().any(func(link: Node3D) -> bool: return link.get_parent()==house):
                remove_child(house)
                house.queue_free()
        _sync_street_links()
        _publish_street_entrances()


func _map_entries() -> Array:
    return evidence.entries.duplicate()


func _choose_street_path(entry: Dictionary) -> void:
    for key: int in _street_links:
        if _street_owner(key) == current_index and _street_links[key].get_meta("official_id") == entry.id:
            _activate_mouth(key)
            break
    if not _build_street_entrance(current_index,entry.id):
        _street_failed[entry.id] = true
        transfer_hud.text = "Проход перекрыт. Выбери другой выход."
        return
    _discard_world_passage()
    terrain.show_walkable(body.global_position)
    _use_street_link(current_index)
    _inside_street_entrance = (body.global_position-street_entrance.station_position()).dot(street_entrance.station_out()) > .12
    _scene_lighting(false,true)
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _street_entrance_keepouts(platform: Vector3, pin: Vector3) -> Array[Dictionary]:
    var bounds: Array[Dictionary] = []
    var center := (platform+pin)*.5
    var radius := platform.distance_to(pin)*.5+112.0
    for index in placements.size():
        var frame := placements[index]
        var p := frame.origin-center
        p.y = 0.0
        if p.length_squared() > radius*radius: continue
        var preset := _finish(stops[index])
        var nominal := 166.0 if String(stops[index].preview_route).is_valid_int() else 182.0
        var half := .5*clampf(float(preset.get("platform_m",nominal)),145.0,187.0)
        bounds.append({"frame":frame,"half_length":half+22.0,"half_width":7.5,"bottom":-1.3,"top":6.7})
    return bounds


func _street_entrance_headings(pin: Vector3, mouth: Vector3) -> Array[Vector3]:
    var preference := pin-mouth
    preference.y = 0.0
    preference = preference.normalized()
    if preference.is_zero_approx(): preference = Vector3.FORWARD
    var ranked: Array[Dictionary] = []
    for step in [0,1,-1,2,-2,3,-3,4]:
        var out := preference.rotated(Vector3.UP,float(step)*PI*.25)
        var sample := pin+out*2.6
        var height: float = terrain.ground_at(sample.x,sample.z)
        if not is_finite(height) or absf(height-pin.y) > .72: continue
        var clearance: float = street_paving.road_clearance(sample)
        var rating := clampf(clearance,-5.0,5.0)+out.dot(preference)*.80
        ranked.append({"out":out,"score":rating})
    ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.score)>float(b.score))
    var headings: Array[Vector3] = []
    for choice in ranked: headings.append(choice.out)
    return headings


func _publish_street_entrances() -> void:
    var holes: Array = []
    var ids: Array[String] = []
    for entry: Node3D in _street_links.values():
        var hole: Array = entry.street_hole()
        if entry.visible and not hole.is_empty(): holes.append(hole)
        if entry.visible and entry is BrightonLocal.Door:
            holes.append_array(entry.get_parent().terrain_cuts())
        ids.append(String(entry.get_meta("official_id","")))
    var house := get_node_or_null("NewkirkPlazaHeadhouse") as Newkirk
    if house != null and house.visible: holes.append_array(house.terrain_cuts())
    var eye := fly_camera.global_position if fly_camera.current else body.global_position
    holes.sort_custom(func(a: Array,b: Array) -> bool: return eye.distance_squared_to(a[0]) < eye.distance_squared_to(b[0]))
    terrain.set_street_holes(holes)
    for pin: String in _street_records:
        if not _street_failed.has(pin) and pin not in ids and not StreetBuilder.saved_position(pin).is_empty():
            ids.append(pin)
    borough_map.set_walkable_entrance_ids(ids)


func _brighton_street_view() -> bool:
    var house := get_node_or_null("NewkirkPlazaHeadhouse") as Newkirk
    if house != null and house.visible and house.global_position.distance_squared_to(body.global_position)<4225.0:
        return true
    for entry: Node3D in _street_links.values():
        if entry is BrightonLocal.Door and entry.visible \
                and body.global_position.distance_squared_to(entry.street_position())<4225.0: return true
    return false


func _enable_city_street() -> void:
    _inside_street_entrance = false
    street_active = true
    _sync_street_links()
    street_foot_y = body.global_position.y-.026
    street_jump_speed = 0.0
    track_mesh.visible = _brighton_street_view()
    if track_mesh.visible: track_mesh.stream_view(body.global_position,3)
    members.visible = current_index>=0 and (AuthoredLineOne.supports(String(stops[current_index].id))
        or ((String(stops[current_index].id)==Newkirk.STOP or BrightonLocal.supports(String(stops[current_index].id)))
            and track_mesh.visible))
    body.collision_mask = 0
    body.velocity = Vector3.ZERO
    terrain.show_walkable(body.global_position)
    _prepare_street_paving()
    _publish_street_entrances()
    street_paving.show()
    street_paving.build_near(body.global_position,2)
    _update_times_square_landmarks(body.global_position)
    _scene_lighting(true)
    world_environment.background_color = Color("#67828e")
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()


func _enter_city_entrance(index: int) -> void:
    if index != current_index:
        _show_station(index,false)
        terrain.show_walkable(body.global_position)
        _publish_street_entrances()
    elif String(stops[index].id)=="D15":
        _use_street_link(index)
    street_entrance_index = index
    street_entrance = _street_links[index]
    street_active = false
    _sync_street_links()
    _publish_street_entrances()
    _inside_street_entrance = not street_entrance is AuthoredStreetLink
    members.show()
    track_mesh.show()
    body.collision_mask = 1
    body.velocity = Vector3.ZERO
    street_jump_speed = 0.0
    var outdoors: bool = street_entrance is Newkirk.Door or street_entrance is BrightonLocal.Door
    _scene_lighting(outdoors,not outdoors)
    if outdoors: world_environment.background_color = Color("#67828e")
    passage_fill.global_position = body.global_position+Vector3.UP*2.35


func _walk_city_entrance(a: Vector3, b: Vector3) -> bool:
    if is_instance_valid(active_passage): return false
    if not _inside_street_entrance and current_index>=0 and String(stops[current_index].id) in ["137","D15"]:
        for key: int in _street_links:
            var branch: Node3D = _street_links[key]
            if branch==street_entrance or _street_owner(key)!=current_index: continue
            if not branch.has_meta("rockefeller") and branch.get_meta("official_id","") not in StationKit.ChambersMezzanine.WEST_STAIRS:
                continue
            var direction: Vector3 = branch.station_out()
            if _crossed_portal(a,b,branch.station_position()+direction*.16,direction,Passage.HALF_WIDTH-.31):
                _activate_mouth(key)
                street_entrance = branch
                street_entrance_index = current_index
                _sync_street_links()
                break
    if not is_instance_valid(street_entrance) or current_index != street_entrance_index: return false
    if street_entrance is Newkirk.Door or street_entrance is Lenox145.Door:
        var cluster: Node = street_entrance.get_parent()
        for key: int in _street_links:
            var door: Node3D = _street_links[key]
            if door.get_parent()==cluster and door.visible and door.exited_to_street(a,b):
                _activate_mouth(key)
                street_entrance = door
                _enable_city_street()
                return true
        return false
    if (_inside_street_entrance or street_entrance is AuthoredStreetLink) and street_entrance.exited_to_street(a,b):
        _enable_city_street()
        return true
    if street_entrance is AuthoredStreetLink: return false
    var gate: Vector3 = street_entrance.station_position()
    var toward: Vector3 = street_entrance.station_out()
    if not _inside_street_entrance and _crossed_portal(a,b,gate+toward*.16,toward,Passage.HALF_WIDTH-.31):
        _inside_street_entrance = true
        terrain.show_walkable(body.global_position)
        _publish_street_entrances()
        _scene_lighting(false,true)
        return true
    if _inside_street_entrance and _crossed_portal(a,b,gate-toward*.16,-toward,Passage.HALF_WIDTH-.31):
        _inside_street_entrance = false
        if street_entrance.get_meta("entry_only",false):
            _street_links.erase(current_index)
            street_entrance.queue_free()
            _use_street_link(current_index)
        _scene_lighting(false)
        return true
    return false


func enter_street() -> bool:
    if citywide_mode: return false
    if current_index < 0 or street_active or is_instance_valid(active_passage) or passenger.is_aboard(): return false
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
    _start_street(at)
    return true

func travel_to_public_entrance(clicked: Dictionary) -> Dictionary:
    if not citywide_mode or not network_built or _map_jump_pending:
        return {"ok":false,"reason":"Перемещение сейчас недоступно."}
    var target := EntranceJump.resolve(clicked,evidence.entries,stops,by_id,project)
    if target.is_empty():
        return {"ok":false,"reason":"Не удалось найти исходную точку входа MTA."}
    var official: Dictionary = target.entry
    var id := String(official.id)
    var canonical: String = _street_aliases.get(id,id)
    if not _street_records.has(canonical):
        return {"ok":false,"reason":"У этой точки нет смоделированного выхода на улицу."}
    var record: Dictionary = _street_records[canonical]
    var owner := int(by_id.get(String(record.get("stop_id","")),target.index))
    if owner < 0 or owner >= stops.size() or str(stops[owner].complex)!=str(record.complex):
        return {"ok":false,"reason":"Этот вход не относится к доступной части карты."}
    _map_jump_pending = true
    var from_view := fly_camera.global_position if fly_camera.current else body.global_position
    var previous_entrance := street_entrance
    var previous_links := _street_links.duplicate()
    var previous_spare := _spare_key
    if not _load_nearby_mouth(owner,canonical):
        _map_jump_pending = false
        return {"ok":false,"reason":"Для этого входа не удалось загрузить уличный проход."}
    var destination: Node3D
    var key := owner
    for candidate: int in _street_links:
        var link: Node3D = _street_links[candidate]
        if link.get_meta("official_id","")==canonical:
            destination = link
            key = candidate
            break
    if destination == null:
        _map_jump_pending = false
        return {"ok":false,"reason":"Не удалось загрузить уличный вход."}

    var shell := destination
    if destination is Newkirk.Door or destination is BrightonLocal.Door or destination is Lenox145.Door:
        shell = destination.get_parent() as Node3D
    var original_mode := shell.process_mode
    shell.process_mode = Node.PROCESS_MODE_INHERIT
    await get_tree().physics_frame
    await get_tree().physics_frame
    var point: Vector3 = destination.street_position()
    _update_times_square_landmarks(point)
    var candidate := EntranceJump.public_approach(self,destination,target.position)
    shell.process_mode = original_mode
    _map_jump_pending = false
    if not candidate.is_finite():
        if destination not in previous_links.values():
            var discard := destination
            if shell!=destination and not previous_links.values().any(
                    func(link: Node3D) -> bool: return link.get_parent()==shell):
                discard = shell
            discard.get_parent().remove_child(discard)
            discard.queue_free()
            _street_links = previous_links
            _spare_key = previous_spare
        street_entrance = previous_entrance
        _sync_street_links()
        _update_times_square_landmarks(from_view)
        return {"ok":false,"reason":"У этого выхода не нашлось безопасной площадки на улице."}

    if passenger.is_aboard() or passenger.transitioning(): _end_passenger_ride()
    train_draw.clear()
    _close_flight_view()
    camera.make_current()
    _remove_passage()
    _leave_street()
    street_entrance_index = _activate_mouth(key)
    street_entrance = destination
    last_map_entry = official
    body.global_position = candidate
    body.rotation.y = PassengerRide.heading_yaw(-destination.street_out())
    camera.rotation.x = deg_to_rad(-6.0)
    body.reset_physics_interpolation()
    _last_street_scan = Vector3.INF
    _street_timer = 0.0
    _enable_city_street()
    return {"ok":true,"position":body.global_position}


func teleport_to_entrance(clicked: Dictionary) -> bool:
    if citywide_mode: return false
    var target := EntranceJump.resolve(clicked,evidence.entries,stops,by_id,project)
    if target.is_empty(): return false
    var index: int = target["index"]
    var entry: Dictionary = target["entry"]
    var at: Vector3 = target["position"]
    var sampled: float = terrain.ground_at(at.x,at.z)
    var passage := String(entry.get("kind","")) == "Easement - Passage"
    select_station(index)
    last_map_entry = entry
    arrival_deck = passage or not is_finite(sampled)
    if arrival_deck:
        at.y = (sampled+.14) if is_finite(sampled) else float(entry.get("ground_navd88_m",street_level(index,entry)))
    else:
        at.y = sampled
    _start_street(at)
    _mark_arrival(at,entry)
    position_on_map()
    return true

func _start_street(at: Vector3) -> void:
    _remove_passage()
    street_active = true
    street_foot_y = at.y
    street_jump_speed = 0.0
    track_mesh.hide()
    members.hide()
    body.collision_mask = 0
    terrain.show_overview()
    _prepare_street_paving()
    street_paving.show()
    street_paving.build_near(at,2)
    _update_times_square_landmarks(at)
    body.global_position = at + Vector3.UP*.026
    body.velocity = Vector3.ZERO
    camera.make_current()
    camera.rotation.x = deg_to_rad(-6.0)
    _scene_lighting(true)
    world_environment.background_color = Color("#67828e")
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()

func _mark_arrival(at: Vector3, entry: Dictionary) -> void:
    arrival_marker = Node3D.new()
    arrival_marker.name = "MTAEntranceMarker"
    add_child(arrival_marker)
    arrival_marker.global_position = at
    arrival_marker.set_meta("official_id",entry["id"])
    if arrival_deck:
        var pad := MeshInstance3D.new()
        var slab := BoxMesh.new()
        slab.size = Vector3(12.0,.38,12.0)
        var pavement := StandardMaterial3D.new()
        pavement.albedo_color = Color("#6a7272")
        pavement.roughness = .92
        slab.material = pavement
        pad.mesh = slab
        pad.position.y = -.19
        arrival_marker.add_child(pad)
    var pin := MeshInstance3D.new()
    var ring := TorusMesh.new()
    ring.inner_radius = .38
    ring.outer_radius = .55
    ring.rings = 12
    ring.ring_segments = 8
    ring.material = _flat(Color("#60ddda"))
    pin.mesh = ring
    pin.position.y = .085
    pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arrival_marker.add_child(pin)
    var plaque := Label3D.new()
    var name := str(entry.get("name",stops[current_index]["name"]))
    var direction := -body.global_basis.z
    plaque.position = direction*3.1 + Vector3.UP*1.78
    plaque.text = name + ("\nУсловная точка входа MTA" if arrival_deck else "\nТочка входа MTA")
    plaque.font_size = 34
    plaque.outline_size = 8
    plaque.pixel_size = .006
    plaque.modulate = Color("#dffbf9")
    plaque.outline_modulate = Color("#172728")
    plaque.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    arrival_marker.add_child(plaque)

func _walk_surface(delta: float, wish: Vector2, jumping: bool, sprinting := false) -> void:
    var movement := body.global_basis * Vector3(wish.x,0.0,wish.y).normalized()*walk_speed(4.1,sprinting)*delta
    var at := body.global_position
    var target := Vector2(at.x+movement.x,at.z+movement.z)
    if citywide_mode and is_instance_valid(_times_square_landmarks) and _times_square_landmarks.is_visible_in_tree():
        target = _landmark_footprints.constrain(Vector2(at.x,at.z),target)
        movement.x = target.x-at.x
        movement.z = target.y-at.z
    if citywide_mode and not jumping:
        for index in _street_links:
            var entry: Node3D = _street_links[index]
            if entry.visible and entry.entered_from_street(at,at+movement):
                _enter_city_entrance(_activate_mouth(index))
                return
    var house := get_node_or_null("NewkirkPlazaHeadhouse") as Newkirk
    if citywide_mode:
        var step := Vector3(target.x,at.y,target.y)
        if house != null and house.visible and house.blocks_street(step): return
        for entry: Node3D in _street_links.values():
            if entry is BrightonLocal.Door and entry.visible and entry.get_parent().blocks_street(step): return
    var ground: float = _city_street_height(at,target) if citywide_mode else terrain.ground_at(target.x,target.y)
    if arrival_deck and is_instance_valid(arrival_marker):
        var marker := arrival_marker.global_position
        var local := target-Vector2(marker.x,marker.z)
        ground = marker.y if absf(local.x)<5.60 and absf(local.y)<5.60 else NAN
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

func _city_street_height(feet: Vector3, at: Vector2) -> float:
    for entry: Node3D in _street_links.values():
        if not entry.visible: continue
        var pin: Vector3 = entry.street_position()
        var outward: Vector3 = entry.street_out()
        var axis := Vector3.UP.cross(outward)
        var along := Vector3(at.x-pin.x,0,at.y-pin.z)
        var depth := along.dot(outward)
        var width := absf(along.dot(axis))
        if depth >= -.001 and depth < 3.29 and width < Passage.HALF_WIDTH-.035:
            return pin.y
        var hole: Array = entry.street_hole()
        if not hole.is_empty() and depth < 0.0 and depth > -float(hole[3]) and width < float(hole[2])+.22:
            return NAN
    return terrain.walk_height(Vector3(feet.x,street_foot_y,feet.z),at)


func _complex_key(station: Dictionary) -> String:
    var key: String = str(station.get("complex",""))
    if key.is_empty() or key in ["0","null"]: return "stop:"+String(station["id"])
    return key

func _make_complex(key: String) -> void:
    if citywide_mode: _discard_world_passage()
    for old in members.get_children():
        members.remove_child(old)
        old.queue_free()
    station_nodes.clear()
    transfer_portals.clear()
    _times_upper_portal = null
    _bryant_gallery_portals.clear()
    _bryant_gallery_layout.clear()
    _separate_exit_portals.clear()
    _east_53_side_exit = null
    _world_transfer_paths.clear()
    corridor_count = 0
    loaded_complex = key
    var roster: Array[int] = []
    for i in stops.size():
        if _complex_key(stops[i]) == key: roster.append(i)
    # Any member of a multi-platform complex can be the source of the documented link.
    var cursor := 0
    while cursor < roster.size():
        var link_source := roster[cursor]
        cursor += 1
        for other in available_transfers(link_source):
            if other not in roster: roster.append(other)
    for i in roster:
        var model := _build_station_model(i,members)
        _attach_station_evidence(model,stops[i])
        station_nodes[i] = model
    var accounted := {}
    for i in roster:
        for j in available_transfers(i):
            var edge := Vector2i(mini(i,j),maxi(i,j))
            if j in roster and not accounted.has(edge):
                corridor_count += 1
                accounted[edge] = true
    if citywide_mode: _plan_world_transfers(roster)
    for i in roster:
        if not _walkable_transfer_targets(i).is_empty() or (citywide_mode and not AuthoredLineOne.supports(stops[i].id) and station_nodes[i].transfer_landing().is_finite()):
            _make_transfer_portal(i)
    if citywide_mode: _sync_street_links()

func _build_station_model(index: int, parent: Node3D, bryant_galleries: Dictionary = {}) -> Node3D:
    var station: Dictionary = stops[index]
    var id := String(station.id)
    var authored := citywide_mode and AuthoredLineOne.supports(id)
    var model: Node3D = AuthoredLineOne.new() if authored else StationKit.new()
    model.name = "Station_"+id
    parent.add_child(model)
    model.transform = placements[index]
    model.set_lighting_active(false)
    var finish := _station_model_finish(index,model.global_transform,bryant_galleries)
    model.build(station,finish)
    model.set_meta("flight_floor_station",index)
    return model


func _station_model_finish(index: int, frame: Transform3D, bryant_galleries: Dictionary = {}) -> Dictionary:
    var station: Dictionary = stops[index]
    var id := String(station.id)
    var finish := _finish(station)
    if not bryant_galleries.is_empty(): finish["bryant_galleries"] = bryant_galleries
    if citywide_mode:
        finish["city_walk"] = true
        finish["connector_open"] = neighbors.has(index) or not StreetBuilder.options(self,index).is_empty()
        if id=="D15":
            var doors := []
            for entry in StreetBuilder.options(self,index): doors.append(StationKit.Rock.door(frame,entry))
            finish["rock_doors"]=doors
            finish["connector_open"]=false
        if id==Newkirk.STOP:
            finish["connector_open"] = false
            finish["newkirk_headhouse"] = true
        if BrightonLocal.supports(id):
            var entries := StreetBuilder.options(self,index)
            for entry: Dictionary in entries:
                if entry.id!=BrightonLocal.PINS[id]: continue
                var local: Vector3 = placements[index].affine_inverse()*entry.point
                finish["brighton_local_street"] = local.z
                finish["connector_open"] = false
                break
        if id==Lenox145.STOP:
            var sills := {}
            for entry: Dictionary in StreetBuilder.options(self,index):
                if not Lenox145.STAIRS.has(entry.id): continue
                var local: Vector3 = placements[index].affine_inverse()*entry.point
                sills[String(entry.id)] = local.z
            finish["lenox_145_sills"] = sills
            finish["connector_open"] = false
        if StationKit.WestFourth.supports(id):
            finish["west_fourth_mezzanine"] = true
        if StationKit.East53.supports(id):
            finish["east_53_mezzanine"] = true
        if id==StationKit.East53.IND:
            finish["east_53_side_exit"] = StreetBuilder.east_53_side_exit(frame)
        if CityScope.is_archer_deck(id):
            finish["archer_deck"] = -1 if station.has("public_stop_id") else 1
            finish["jamaica_mezzanine"] = id in [CityScope.JAMAICA_UPPER,CityScope.JAMAICA_LOWER]
            finish["city_walk"] = false
    if citywide_mode and AuthoredLineOne.supports(id): finish["linked_street_art"] = _authored_entries.has(id)
    return finish


func _preview_stock_deck(station_id: String) -> Dictionary:
    var index := int(by_id.get(station_id,-1))
    if index < 0 or AuthoredLineOne.supports(station_id):
        return {}
    var reference := StationKit.new()
    var frame: Transform3D = placements[index]
    var geometry := reference.preview_boarding_geometry(stops[index],_station_model_finish(index,frame),frame)
    reference.free()
    return geometry


func _walkable_transfer_targets(index: int) -> Array[int]:
    if not citywide_mode: return available_transfers(index)
    var targets: Array[int] = []
    for other in available_transfers(index):
        if _world_transfer_paths.has(Vector2i(index,other)): targets.append(other)
    return targets


static func _transfer_key_pair(a: String, b: String) -> String:
    return a+"|"+b if a < b else b+"|"+a


static func _world_transfer_recipe(a: String, b: String, recipe: Dictionary) -> Dictionary:
    var profile := recipe.duplicate()
    if _transfer_key_pair(a,b) == Passage.MYRTLE_PAIR:
        profile["source"] = Passage.MYRTLE_SOURCE
        profile["title"] = "Myrtle–Wyckoff Avs · L / M"
        profile["myrtle_wyckoff_mezzanine"] = true
    if _transfer_key_pair(a,b) == "630|F11":
        profile["source"] = StationKit.East53.SOURCE
        profile["title"] = "51 St / Lexington Av–53 St"
        profile["east_53_mezzanine"] = true
    if _transfer_key_pair(a,b) == "A32|D20":
        profile["source"] = StationKit.WestFourth.LEVEL_SOURCE
        profile["title"] = "West 4 St · Transfer mezzanine"
        profile["west_fourth_mezzanine"] = true
    if _transfer_key_pair(a,b) == "G05|G05-JZ":
        profile["source"] = CityScope.JAMAICA_TRANSFER_SOURCE
        profile["title"] = "Jamaica Center · 153 St mezzanine"
        profile["jamaica_mezzanine"] = true
    if _transfer_key_pair(a,b) == "G06|G06-JZ":
        profile["alignment"] = "documented_order"
        profile["source"] = CityScope.SUTPHIN_TRANSFER_SOURCE
        profile["title"] = "Sutphin Blvd–Archer Av · E ↔ J/Z"
    if _transfer_key_pair(a,b) == "629|629-45":
        profile["alignment"] = "documented_order"
        profile["source"] = CityScope.LEXINGTON_SOURCE
        profile["title"] = "59 St · 6 ↔ 4/5"
    match _transfer_key_pair(a,b):
        "725|A27":
            profile["title"] = "W 41 St passage · 7 / Port Authority"
            profile["times_square_passage"] = "flushing_west"
        "127|A27":
            profile["title"] = "W 41 St passage · Times Sq / Port Authority"
            profile["times_square_passage"] = "west_mezzanine"
        "725|R16","902|R16","127|R16":
            profile["times_square_passage"] = "broadway_"+("shuttle" if "902" in [a,b] else "flushing" if "725" in [a,b] else "seventh")
            profile["title"] = "Times Sq · Broadway"
        "127|902":
            profile["title"] = "Times Sq concourse · 1/2/3 / Shuttle"
            profile["times_square_passage"] = "shuttle_concourse"
        "902|D16":
            profile["title"] = "42 St Connector · Shuttle / Bryant Park"
            profile["bryant_passage"] = "north_connector"
        "724|D16":
            profile["title"] = "Bryant Park south mezzanine · 5 Av"
            profile["bryant_passage"] = "south_mezzanine"
    if _transfer_key_pair(a,b) == "235|R31":
        profile["source"] = ATLANTIC_UNDERPASS
        profile["underpass_depth"] = 7.0
        profile["underpass_flight_end"] = .29
    return profile


func _try_bryant_galleries(planner: Node3D, keepouts: Array[Dictionary], rail_blocked: Callable) -> void:
    var bryant := int(by_id.get(StationKit.BryantGalleries.STATION,-1))
    if not station_nodes.has(bryant): return
    var kit: Node3D = station_nodes[bryant]
    var north_pin: Dictionary = _street_records.get(StationKit.BryantGalleries.NORTH_STREET_PIN,{})
    var south_pin: Dictionary = _street_records.get(StationKit.BryantGalleries.SOUTH_STREET_PIN,{})
    if north_pin.is_empty() or south_pin.is_empty(): return
    var design := StationKit.BryantGalleries.layout(kit.global_transform,project(north_pin.lat,north_pin.lon),
        project(south_pin.lat,south_pin.lon),kit.boarding_geometry(),StationKit.LANDING_X,StationKit.PLATFORM_Y,
        TRANSFER_KEEPOUT_TOP+.36)
    if design.is_empty(): return
    var paths: Dictionary[Vector2i,PackedVector3Array] = {}
    for id: String in StationKit.BryantGalleries.TARGETS:
        var target := int(by_id.get(id,-1))
        if not station_nodes.has(target) or target not in available_transfers(bryant): return
        var model: Node3D = station_nodes[target]
        var gallery: Dictionary = design[id]
        var path: PackedVector3Array = planner.plan_bryant_gallery(_landing(model),kit.to_global(gallery.mouth),
            model.global_basis.x,kit.global_basis*Vector3(gallery.out),keepouts,rail_blocked)
        if path.size()<4: return
        paths[Vector2i(target,bryant)] = path
        var reverse := path.duplicate()
        reverse.reverse()
        paths[Vector2i(bryant,target)] = reverse
    _bryant_gallery_layout = design
    _world_transfer_paths.merge(paths)
    members.remove_child(kit)
    kit.queue_free()
    var replacement := _build_station_model(bryant,members,design)
    _attach_station_evidence(replacement,stops[bryant])
    station_nodes[bryant] = replacement


func _plan_world_transfers(roster: Array[int]) -> void:
    var keepouts: Array[Dictionary] = []
    for index in roster:
        var station: Node3D = station_nodes[index]
        keepouts.append({"frame":station.global_transform,
            "half_length":.5*float(station.get_meta("platform_length_m",166.0)),
            "half_width":7.5,"bottom":-1.3,"top":TRANSFER_KEEPOUT_TOP})
    var planner := Passage.new()
    var rail_blocked := func(point: Vector3) -> bool: return Passage.blocked_by_rails(point,track_mesh)
    var nearby_rails := StreetBuilder.RailIndex.new(track_mesh)
    _try_bryant_galleries(planner,keepouts,nearby_rails.blocked)
    for index in roster:
        for target in available_transfers(index):
            if target <= index or not station_nodes.has(target) or _world_transfer_paths.has(Vector2i(index,target)):
                continue
            var from: Dictionary = stops[index]
            var to: Dictionary = stops[target]
            var a_id := String(from.id)
            var b_id := String(to.id)
            var origin: Node3D = station_nodes[index]
            var destination: Node3D = station_nodes[target]
            var recipe := _world_transfer_recipe(a_id,b_id,evidence.pair(a_id,b_id))
            var ao := -origin.global_basis.z if a_id == "142" else origin.global_basis.x
            var bo := -destination.global_basis.z if b_id == "142" else destination.global_basis.x
            var path: PackedVector3Array
            if transfer_layouts.get(Vector2i(index,target)) == "shared_platform":
                path = PackedVector3Array([_landing(origin),_landing(destination)])
            elif recipe.get("myrtle_wyckoff_mezzanine",false):
                var lower_first := a_id == "L17"
                path = planner.plan_myrtle_mezzanines(_landing(origin) if lower_first else _landing(destination),
                    _landing(destination) if lower_first else _landing(origin),ao if lower_first else bo,
                    bo if lower_first else ao,keepouts,rail_blocked)
                if not lower_first: path.reverse()
                if path.is_empty():
                    path = planner.plan_network(_landing(origin),_landing(destination),ao,bo,
                        keepouts,recipe,a_id,b_id,rail_blocked)
            elif recipe.get("jamaica_mezzanine",false):
                path = planner.plan_jamaica_mezzanine(origin.global_transform,origin.to_global(origin.archer_transfer_landing()),
                    destination.to_global(destination.archer_transfer_landing()),rail_blocked)
            elif recipe.get("west_fourth_mezzanine",false):
                var upper_a := a_id == StationKit.WestFourth.UPPER
                var a: Vector3 = origin.to_global(origin.west_fourth_transfer_mouth())
                var b: Vector3 = destination.to_global(destination.west_fourth_transfer_mouth())
                ao = origin.global_basis*StationKit.WestFourth.outward(upper_a)
                bo = destination.global_basis*StationKit.WestFourth.outward(not upper_a)
                path = planner.plan_continuous(a,b,ao,bo,keepouts,recipe,a_id,b_id,rail_blocked)
            elif recipe.get("east_53_mezzanine",false):
                var local_a := a_id == StationKit.East53.LOCAL
                var a: Vector3 = origin.to_global(origin.east_53_transfer_mouth())
                var b: Vector3 = destination.to_global(destination.east_53_transfer_mouth())
                ao = origin.global_basis*StationKit.East53.outward(local_a)
                bo = destination.global_basis*StationKit.East53.outward(not local_a)
                path = planner.plan_continuous(a,b,ao,bo,keepouts,recipe,a_id,b_id,rail_blocked)
            elif recipe.has("bryant_passage"):
                var is_source_first := a_id!="D16"
                var bryant := destination if is_source_first else origin
                path = planner.plan_bryant_passage(_landing(origin) if is_source_first else _landing(destination),
                    _landing(bryant),ao if is_source_first else bo,bo if is_source_first else ao,
                    bryant.global_position.y+TRANSFER_KEEPOUT_TOP,recipe.bryant_passage=="north_connector",
                    keepouts,nearby_rails.blocked)
                if not is_source_first: path.reverse()
            elif recipe.has("times_square_passage"):
                var flip := a_id=="R16"
                var first := destination if flip else origin
                var last := origin if flip else destination
                var start := _landing(first)
                if first.has_meta("times_upper") and recipe.times_square_passage!="west_mezzanine":
                    start = first.to_global(first.get_meta("times_upper"))
                path = planner.plan_times_square_passage(start,_landing(last),first.global_basis.x,last.global_basis.x,
                    keepouts,recipe.times_square_passage,nearby_rails.blocked)
                if flip: path.reverse()
            elif _is_archer_deck(index) and _is_archer_deck(target):
                path = planner.plan_archer_flight(origin.to_global(origin.archer_transfer_landing()),
                    destination.to_global(destination.archer_transfer_landing()),a_id,b_id,recipe,rail_blocked)
            else:
                path = planner.plan_network(_landing(origin),_landing(destination),ao,bo,
                    keepouts,recipe,a_id,b_id,rail_blocked)
            if path.size() < 2: continue
            _world_transfer_paths[Vector2i(index,target)] = path
            var reverse := path.duplicate()
            reverse.reverse()
            _world_transfer_paths[Vector2i(target,index)] = reverse
    planner.free()


func _finish(station: Dictionary) -> Dictionary:
    var id := String(station["id"])
    if citywide_mode and AuthoredLineOne.supports(id):
        return {"style":"authored","form":"island" if id=="142" else "side","environment":"tunnel",
            "through_offset":AuthoredLineOne.track_offset(id),"platform_m":AuthoredLineOne.half_length(id)*2.0}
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
    var city_profile: Dictionary = station.get("city_evidence",{})
    var form := String(city_profile.get("form",evidence.used_form(id)))
    if form not in ["side","island","dual"]: form = "side"
    var result := {"style":style,"finish":style,"form":form,"environment":station["environment"],
        "through_offset":3.75 if form == "island" and station["environment"] == "tunnel" else 1.905}
    if citywide_mode and culver_local.sections.has(id):
        var section: CulverLocal.Section = culver_local.sections[id]
        result.merge({"form":"island" if section.is_island else "side","style":"ind","tracks":2,
            "through_offset":section.rail_offset(0.0),"island_coping_clearance_m":CulverLocal.COPING_M,
            "inner_coping_gap_m":CulverLocal.COPING_M,"island_mezzanine":section.is_island,
            "public_mezzanine":id!=CulverLocal.BERGEN,"public_platform_curve":section},true)
    if citywide_mode and id==ChurchAv.STATION and church_av.deck!=null:
        result.merge({"form":"dual","style":"ind","tracks":4,"platform_m":ChurchAv.LENGTH,
            "public_mezzanine":true,"public_platform_curve":church_av.deck},true)
    if citywide_mode and id==HoytCore.STATION and hoyt_core.configured:
        result.merge({"form":"dual","style":"ind","tracks":4,"platform_m":182.0,
            "four_track_widths":Vector2(HoytCore.G_HALF,HoytCore.AC_HALF),
            "inner_coping_gap_m":HoytCore.COPING_M,"public_platform_curve":hoyt_core.deck},true)
    if citywide_mode and id==CourtSquareG.STATION:
        result.merge({"form":"island","style":"ind","tracks":2,"through_offset":CourtSquareG.track_offset(),
            "island_coping_clearance_m":CourtSquareG.COPING_CLEARANCE_M,"island_mezzanine":true},true)
    if citywide_mode and id==TwentyFirstG.STATION and twenty_first_g.deck!=null:
        result.merge({"form":"island","style":"ind","tracks":2,"through_offset":twenty_first_g.deck.rail_offset(0.0),
            "island_coping_clearance_m":CourtSquareG.COPING_CLEARANCE_M,"island_mezzanine":true,
            "public_platform_curve":twenty_first_g.deck},true)
    if citywide_mode and id==StationKit.MidtownArt.TIMES:
        result["style"] = "irt"
        result["running_outer_tracks"] = true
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
    if citywide_mode and Brighton.four_tracks(id):
        result["brighton_tracks"] = true
        result["platform_shift"] = Brighton.platform_shift(id)
        result["form"] = "dual" if id in Brighton.EXPRESS_STOPS else "side"
    if citywide_mode and Fourth.has_station(id):
        result["fourth_tracks"] = true
        result["platform_shift"] = Fourth.deck_shift(id)
        result["through_offset"] = Fourth.INNER_OFFSET+Fourth.deck_shift(id)
        result["form"] = "dual" if id in Fourth.EXPRESS_STOPS else "side"
        result["tracks"] = 4
    if citywide_mode and Culver.has_station(id):
        var is_express := id==Culver.ISLAND_STOP
        result["culver_tracks"] = true
        result["platform_shift"] = 0.0 if is_express else Culver.SIDE_OFFSET-Culver.INNER_OFFSET
        result["through_offset"] = Culver.INNER_OFFSET if is_express else Culver.SIDE_OFFSET
        result["form"] = "dual" if is_express else "side"
        result["tracks"] = 4
    if citywide_mode and id in Flatbush.IRT_STOPS+Flatbush.BRIGHTON_STOPS:
        var name := "local" if id in Flatbush.IRT_STOPS else "brighton"
        var width := flatbush.station_width(id,name)
        result["style"] = "irt" if name=="local" else "bmt"
        result["form"] = "mixed" if id=="235" else "island" if id in ["237","D24"] else "side"
        result["through_offset"] = width
        if id=="237": result["platform_shift"] = maxf(0.0,width-3.75)
        elif id!="D24": result["platform_shift"] = width-StationKit.TRACK_X
        if id in ["235","236"]: result["bypass_offset"] = flatbush.station_width(id,"express")
        if id=="236": result["no_platform_crossover"] = true
    if citywide_mode and pelham.has_station(id):
        var width := pelham.station_width(id)
        result["pelham_tracks"] = true
        result["form"] = "dual" if id in Pelham.EXPRESS_STOPS else "side"
        result["through_offset"] = width
        result["platform_shift"] = width-StationKit.TRACK_X
        result["tracks"] = 3
        if id in ["618","617","616","615","614"]: result["no_platform_crossover"] = true
    if citywide_mode and flushing.has_station(id):
        var width := flushing.station_width(id)
        result["form"] = "dual" if id in Flushing.ISLAND_STOPS else "side"
        result["reversible_center"] = id in Flushing.ISLAND_STOPS
        result["through_offset"] = width
        result["platform_shift"] = width-StationKit.TRACK_X
        result["tracks"] = 3
        if id=="702": result["willets_center"] = flushing.station_middle(id)
        if id=="705":
            result["flushing_flyover"] = Flushing.FLYOVER
            result["flushing_flyover_x"] = flushing.station_middle(id)
    if citywide_mode and queens_boulevard.has_station(id):
        var outer := queens_boulevard.station_width(id,"local")
        var inner := queens_boulevard.station_width(id,"express")
        result["form"] = "dual" if id==QueensBoulevard.ISLAND_STOP else "side"
        result["style"] = "ind"
        result["four_track_widths"] = Vector2(inner,outer)
        result["tracks"] = 4
        if id!=QueensBoulevard.ISLAND_STOP: result["platform_shift"] = outer-StationKit.TRACK_X
    if citywide_mode and id == "725":
        result.merge({"form":"island","tracks":2,"through_offset":TIMES_FLUSHING_OFFSET,
            "platform_shift":TIMES_FLUSHING_OFFSET-3.75,"island_mezzanine":true},true)
    if citywide_mode and id == "902":
        result["platform_m"] = 102.0
        result["through_offset"] = StationKit.TIMES_SQUARE_SHUTTLE_TRACK_OFFSET
        result["platform_shift"] = StationKit.TIMES_SQUARE_SHUTTLE_TRACK_OFFSET - 3.75
    if citywide_mode and StationKit.INNER_COPING_GAPS.has(id):
        result["inner_coping_gap_m"] = StationKit.INNER_COPING_GAPS[id]
    if citywide_mode and TIMES_FOUR_TRACKS.has(id):
        var deck: Dictionary = TIMES_FOUR_TRACKS[id]
        if id=="D16":
            result["running_outer_tracks"] = true
        else:
            result.merge({"form":"dual","tracks":4,"platform_m":TIMES_PLATFORM_M,
                "four_track_widths":Vector2(deck.inner,deck.outer),"platform_stagger_m":deck.stagger},true)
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
        var from_id := String(stops[a].id)
        var to_id := String(stops[b].id)
        if citywide_mode and from_id in TIMES_SQUARE_STOPS and to_id in TIMES_SQUARE_STOPS \
                and _transfer_key_pair(from_id,to_id) not in TIMES_SQUARE_CONCOURSE_BRANCHES:
            continue
        if not neighbors.has(a): neighbors[a] = []
        if not neighbors.has(b): neighbors[b] = []
        if b not in neighbors[a]: neighbors[a].append(b)
        if a not in neighbors[b]: neighbors[b].append(a)
        var connection := String(edge.get("layout","passage"))
        transfer_layouts[Vector2i(a,b)] = connection
        transfer_layouts[Vector2i(b,a)] = connection

func available_transfers(index: int) -> Array[int]:
    var results: Array[int] = []
    results.assign(neighbors.get(index,[]))
    results.sort()
    return results

func _is_archer_deck(index: int) -> bool:
    return citywide_mode and index>=0 and CityScope.is_archer_deck(String(stops[index].id))


func _is_west_fourth(index: int) -> bool:
    return citywide_mode and index>=0 and StationKit.WestFourth.supports(String(stops[index].id))


func _is_east_53(index: int) -> bool:
    return citywide_mode and index>=0 and StationKit.East53.supports(String(stops[index].id))


func _has_separate_transfer(index: int) -> bool:
    return _is_archer_deck(index) or _is_west_fourth(index) or _is_east_53(index)


func _has_bryant_galleries(index: int) -> bool:
    return index>=0 and not _bryant_gallery_layout.is_empty() and stops[index].id==StationKit.BryantGalleries.STATION


func _times_targets(index: int, upper: bool) -> Array[int]:
    var targets := _walkable_transfer_targets(index)
    if is_instance_valid(_times_upper_portal) and stops[index].id=="127":
        targets = targets.filter(func(i: int) -> bool: return (stops[i].id in ["R16","902"])==upper)
    return targets


func _transfer_portal_for(index: int, target: int) -> Node3D:
    if is_instance_valid(_times_upper_portal) and index>=0 and target>=0 and stops[index].id=="127" and stops[target].id in ["902","R16"]:
        return _times_upper_portal
    if _has_bryant_galleries(index) and _bryant_gallery_portals.has(target):
        return _bryant_gallery_portals[target]
    return transfer_portals.get(index)


func _make_bryant_gallery_portals(model: Node3D, index: int) -> void:
    for id: String in StationKit.BryantGalleries.TARGETS:
        var gallery: Dictionary = _bryant_gallery_layout[id]
        var mouth := TransferPortal.new()
        mouth.name = "PaidGallery_"+id
        model.add_child(mouth)
        mouth.position = gallery.mouth
        mouth.rotation.y = 0.0 if float(gallery.out.x)>0.0 else PI
        var is_shuttle := id==StationKit.BryantGalleries.SHUTTLE
        var title := StationKit.BryantGalleries.TIMES_SQ_TITLE if is_shuttle else "5 Av"
        var labels := " / ".join(StationKit.BryantGalleries.TIMES_SQ_ROUTES) if is_shuttle else "7 / 7X"
        var target := int(by_id[id])
        var path: PackedVector3Array = _world_transfer_paths.get(Vector2i(index,target),PackedVector3Array()) if is_shuttle \
            else PackedVector3Array()
        var opening := Vector2(StationKit.BryantGalleries.GALLERY_HALF,StationKit.BryantGalleries.GALLERY_HEADROOM)
        mouth.build(title,labels,false,false,path,opening)
        _bryant_gallery_portals[target] = mouth


func _make_transfer_portal(index: int) -> void:
    var model := station_nodes[index] as Node3D
    var form := String(model.get_meta("station_form","side"))
    var shares_deck := not citywide_mode
    var routes: Array[String] = []
    if model.has_meta("times_upper"):
        _times_upper_portal = TransferPortal.new()
        _times_upper_portal.name = "UpperConcourse"
        model.add_child(_times_upper_portal)
        _times_upper_portal.position = model.get_meta("times_upper")
        _times_upper_portal.build("Broadway / Shuttle","N / Q / R / W / GS")
    for target in _times_targets(index,false):
        if transfer_layouts.get(Vector2i(index,target),"passage") != "shared_platform":
            shares_deck = false
        for route: String in stops[target].routes:
            if route not in routes: routes.append(route)
    var compact := not citywide_mode and (shares_deck or form in ["island","dual"])
    var portal := TransferPortal.new()
    portal.name = "PublicTransferPortal"
    model.add_child(portal)
    if not _is_west_fourth(index):
        portal.position = model.walk_spawn(1)+Vector3(0,-.024,-16.0) if shares_deck else model.transfer_landing()
    if compact or (citywide_mode and stops[index].id == "142"): portal.rotation.y = PI*.5
    var sign := "Exit" if routes.is_empty() else ("Same platform" if shares_deck else "Transfer")
    if _is_archer_deck(index):
        var is_upper: bool = not stops[index].has("public_stop_id")
        portal.position = model.archer_transfer_landing()
        portal.rotation.y = (PI*.5 if is_upper else -PI*.5)*model.archer_z_sign()
        sign = "Lower level" if is_upper else "Upper level"
    elif _is_west_fourth(index):
        var is_upper: bool = stops[index].id == StationKit.WestFourth.UPPER
        portal.position = model.west_fourth_transfer_mouth()
        portal.rotation.y = PI*.5 if is_upper else PI
        sign = "Lower level" if is_upper else "Upper level"
    elif _is_east_53(index):
        var local: bool = stops[index].id == StationKit.East53.LOCAL
        portal.position = model.east_53_transfer_mouth()
        portal.rotation.y = PI if local else -PI*.5
        sign = "Lexington Av / 53 St" if local else "51 St / Lexington Av"
    if _is_east_53(index) or (_is_archer_deck(index) and not stops[index].has("public_stop_id")) or \
            (_is_west_fourth(index) and stops[index].id == StationKit.WestFourth.UPPER):
        var exit_portal := TransferPortal.new()
        exit_portal.name = "PublicExitPortal"
        model.add_child(exit_portal)
        exit_portal.position = model.transfer_landing()
        exit_portal.build("Exit","",false,false)
        _separate_exit_portals[index] = exit_portal
    if _is_east_53(index) and stops[index].id==StationKit.East53.IND:
        var side_exit := StreetBuilder.east_53_side_exit(model.global_transform)
        if not side_exit.is_empty():
            var out: Vector3 = side_exit.out
            _east_53_side_exit = TransferPortal.new()
            _east_53_side_exit.name = "ThirdAvPublicStair"
            model.add_child(_east_53_side_exit)
            _east_53_side_exit.position = side_exit.mouth
            _east_53_side_exit.rotation.y = atan2(-out.z,out.x)
            _east_53_side_exit.build("3 Av / Exit","",false,false)
    if _has_bryant_galleries(index):
        portal.build("Exit","",false,false)
        _make_bryant_gallery_portals(model,index)
    else:
        if model.has_meta("times_upper"): sign = "41 St / Exit"
        portal.build(sign," / ".join(routes),compact,shares_deck)
    transfer_portals[index] = portal


static func _crossed_portal(a: Vector3, b: Vector3, point: Vector3, forward: Vector3, half_width: float) -> bool:
    var depth_a := (a-point).dot(forward)
    var depth_b := (b-point).dot(forward)
    var approach := depth_b-depth_a
    if depth_a > .055 or depth_b < 0.0 or approach < maxf(.001,(b-a).length()*.22):
        return false
    var hit := a.lerp(b,clampf(-depth_a/approach,0.0,1.0))-point
    return absf(hit.y) < .37 and absf(hit.dot(Vector3.UP.cross(forward))) < half_width


func _walk_station_portal(a: Vector3, b: Vector3) -> bool:
    if controls_blocked() or not transfer_portals.has(current_index): return false
    if _has_bryant_galleries(current_index):
        for target: int in _bryant_gallery_portals:
            var mouth: Node3D = _bryant_gallery_portals[target]
            if mouth.visible and _crossed_portal(a,b,mouth.trigger_point(),mouth.approach_direction(),mouth.trigger_half_width()):
                return start_transfer(target)
    if _is_east_53(current_index) and stops[current_index].id==StationKit.East53.IND:
        var side := _east_53_side_exit
        if is_instance_valid(side) and side.visible and _crossed_portal(a,b,side.trigger_point(),side.approach_direction(),side.trigger_half_width()):
            _choose_street_path({"id":StationKit.East53.SIDE_STAIR})
            return true
    if _separate_exit_portals.has(current_index):
        var exit := _separate_exit_portals[current_index]
        if exit.visible and _crossed_portal(a,b,exit.trigger_point(),exit.approach_direction(),exit.trigger_half_width()):
            _open_transfer_choices([])
            return true
    if is_instance_valid(_times_upper_portal) and stops[current_index].id=="127":
        var upper := _times_upper_portal
        if upper.visible and _crossed_portal(a,b,upper.trigger_point(),upper.approach_direction(),upper.trigger_half_width()):
            _open_transfer_choices(_times_targets(current_index,true),false)
            return true
    var portal: Node3D = transfer_portals[current_index]
    if not _crossed_portal(a,b,portal.trigger_point(),portal.approach_direction(),portal.trigger_half_width()):
        return false
    var destinations := _times_targets(current_index,false)
    if citywide_mode and not portal.visible: return false
    if _has_separate_transfer(current_index):
        return not destinations.is_empty() and start_transfer(destinations[0])
    if citywide_mode and not AuthoredLineOne.supports(stops[current_index].id):
        _open_transfer_choices([] if _has_bryant_galleries(current_index) else destinations)
        return true
    if destinations.is_empty(): return false
    if destinations.size() == 1: return start_transfer(destinations[0])
    _portal_choice_station = current_index
    _open_transfer_choices(destinations)
    return true


func _walk_passage_exit(a: Vector3, b: Vector3) -> bool:
    var path: PackedVector3Array = active_passage.walk_points()
    if citywide_mode: _stream_transfer_halls(b)
    if citywide_mode and _world_passage_reversed: path.reverse()
    if path.size() < 2: return false
    var outward := path[-1]-path[-2]
    outward.y = 0.0
    outward = outward.normalized()
    if _crossed_portal(a,b,path[-1]+outward*.22,outward,Passage.HALF_WIDTH-.30):
        _finish_transfer()
        return true
    outward = path[0]-path[1]
    outward.y = 0.0
    outward = outward.normalized()
    if _crossed_portal(a,b,path[0]+outward*.22,outward,Passage.HALF_WIDTH-.30):
        if citywide_mode: _finish_world_transfer(current_index)
        else: _return_to_station_mouth(current_index)
        return true
    return false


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
    transfer_hud.add_theme_font_override("font",Glass.body())
    transfer_hud.add_theme_font_size_override("font_size",16)
    transfer_hud.add_theme_color_override("font_color",Glass.TEXT)
    transfer_hud.add_theme_color_override("font_outline_color",Color("#102035"))
    transfer_hud.add_theme_constant_override("outline_size",4)
    transfer_hud.add_theme_color_override("font_shadow_color",Color("#111820"))
    transfer_hud.add_theme_constant_override("shadow_offset_x",1)
    transfer_hud.add_theme_constant_override("shadow_offset_y",2)
    controls.add_child(transfer_hud)
    layer.add_child(transfer_menu)
    transfer_menu.theme = Glass.shared()
    transfer_menu.id_pressed.connect(func(id: int):
        if id >= 0 and id < transfer_targets.size():
            _portal_choice_station = -1
            start_transfer(transfer_targets[id])
        elif id >= 10000 and id-10000 < _street_choices.size():
            _choose_street_path(_street_choices[id-10000]))
    transfer_menu.popup_hide.connect(_after_transfer_popup)
    layer.add_child(exit_menu)
    exit_menu.theme = Glass.shared()
    exit_menu.id_pressed.connect(func(id: int):
        if id >= 0 and id < exit_options.size() and start_exit(exit_options[id]):
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
    exit_menu.popup_hide.connect(func():
        if not is_instance_valid(exit_preview): Input.mouse_mode = prior_mouse)

func _after_transfer_popup() -> void:
    if not is_instance_valid(active_passage):
        Input.mouse_mode = prior_mouse
        if not citywide_mode and _portal_choice_station == current_index and transfer_portals.has(current_index):
            var portal: Node3D = transfer_portals[current_index]
            body.global_position = portal.trigger_point()-portal.approach_direction()*.60+Vector3.UP*.045
            body.velocity = Vector3.ZERO
            body.reset_physics_interpolation()
    _portal_choice_station = -1


func public_exits(index: int) -> Array[Dictionary]:
    if index < 0 or index >= stops.size(): return []
    var station: Dictionary = stops[index]
    var entries: Array = evidence.entrances_by_complex.get(String(station["complex"]),[])
    var exits := entries.filter(func(row: Dictionary) -> bool: return row.get("exit_allowed",true))
    var options := PublicExit.nearest(station,exits,project,exits.size())
    options.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        var a_match: bool = a.get("stop_id","") == station["id"]
        var b_match: bool = b.get("stop_id","") == station["id"]
        if a_match != b_match: return a_match
        return float(a["distance_m"]) < float(b["distance_m"])
    )
    return options

func _exit_key() -> void:
    if passenger.is_aboard(): return
    if citywide_mode:
        show_overview()
        return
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
    if citywide_mode or passenger.is_aboard(): return false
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
    if _passenger_key() or _climb_from_track(): return
    if citywide_mode:
        if not street_active and not fullscreen_passage() and transfer_portals.has(current_index):
            var gate: Node3D = transfer_portals[current_index]
            if is_instance_valid(_times_upper_portal) and stops[current_index].id=="127" and body.global_position.distance_to(_times_upper_portal.trigger_point())<2.7:
                _open_transfer_choices(_times_targets(current_index,true),false)
                return
            if _has_bryant_galleries(current_index):
                for target: int in _bryant_gallery_portals:
                    var mouth: Node3D = _bryant_gallery_portals[target]
                    if mouth.visible and body.global_position.distance_to(mouth.trigger_point())<2.7:
                        start_transfer(target)
                        return
                if gate.visible and body.global_position.distance_to(gate.trigger_point())<2.7:
                    _open_transfer_choices([])
            elif _has_separate_transfer(current_index):
                var exit: Node3D = _separate_exit_portals.get(current_index)
                if is_instance_valid(exit) and exit.visible and body.global_position.distance_to(exit.trigger_point())<2.7:
                    _open_transfer_choices([])
            elif body.global_position.distance_to(gate.trigger_point()) < 2.7:
                _open_transfer_choices(_times_targets(current_index,false))
        return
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
            _return_to_station_mouth(current_index)
        return
    if not station_nodes.has(current_index): return
    var portal: Node3D = transfer_portals.get(current_index)
    var near_mouth: bool = portal != null and body.global_position.distance_to(portal.trigger_point()) <= 2.3
    if not near_mouth and body.global_position.distance_to(_landing(station_nodes[current_index])) > 3.5: return
    _open_transfer_choices(available_transfers(current_index))


func _open_transfer_choices(destinations: Array[int], include_street := true) -> void:
    _street_choices.clear()
    if include_street and citywide_mode and not AuthoredLineOne.supports(stops[current_index].id):
        for entry in StreetBuilder.options(self,current_index):
            if entry.get("exit_allowed",true) and not _street_failed.has(entry.id):
                _street_choices.append(entry)
    if destinations.is_empty() and _street_choices.is_empty(): return
    transfer_targets = destinations
    prior_mouse = Input.mouse_mode
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    transfer_menu.clear()
    for i in transfer_targets.size():
        var stop: Dictionary = stops[transfer_targets[i]]
        var target := int(transfer_targets[i])
        var shared: bool = transfer_layouts.get(Vector2i(current_index,target),"passage") == "shared_platform"
        var detail := " · общая платформа" if shared else ""
        transfer_menu.add_item("%s  ·  %s%s" % [stop["name"]," / ".join(stop["routes"]),detail], i)
    if not _street_choices.is_empty():
        transfer_menu.add_separator("Выходы в город")
        for i in _street_choices.size():
            var entry := _street_choices[i]
            var delta: Vector3 = entry.point-placements[current_index].origin
            var compass := ["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"][posmod(roundi(atan2(delta.x,-delta.z)*4/PI),8)] as String
            transfer_menu.add_item("%s  ·  %s  ·  %d м  ·  %s" % [entry.name,compass,Vector2(delta.x,delta.z).length(),entry.kind],10000+i)
    transfer_menu.popup_centered(Vector2i(430,0))

func start_transfer(target: int) -> bool:
    if passenger.is_aboard() or passenger.transitioning(): return false
    if citywide_mode: return _start_world_transfer(target)
    if current_index < 0 or not station_nodes.has(target) or target not in available_transfers(current_index):
        return false
    if transfer_layouts.get(Vector2i(current_index,target),"passage") == "shared_platform":
        _return_to_station_mouth(target)
        return true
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
    var from_stop: Dictionary = stops[current_index]
    var to_stop: Dictionary = stops[target]
    var recipe := evidence.pair(String(from_stop.id),String(to_stop.id)).duplicate()
    recipe["platform_names"] = {String(from_stop.id):String(from_stop.name),String(to_stop.id):String(to_stop.name)}
    var route_labels: Dictionary = recipe.get("platform_routes",{}).duplicate()
    route_labels.merge({String(from_stop.id):" / ".join(from_stop.routes),String(to_stop.id):" / ".join(to_stop.routes)})
    recipe["platform_routes"] = route_labels
    recipe["walk_through"] = true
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

func _start_world_transfer(target: int) -> bool:
    var key := Vector2i(current_index,target)
    if not _world_transfer_paths.has(key): return false
    var mouth := _transfer_portal_for(current_index,target)
    if mouth==null or body.global_position.distance_to(mouth.trigger_point())>2.7: return false
    if transfer_layouts.get(key) == "shared_platform":
        # Queensboro Plaza shares a deck. Switch the departure board in place.
        _show_station(target,false)
        return true
    if not is_instance_valid(_world_passage) or not [current_index,target].all(
            func(index: int) -> bool: return index in [_world_passage_from,_world_passage_to]):
        _discard_world_passage()
        var path: PackedVector3Array = _world_transfer_paths[key]
        var from_stop: Dictionary = stops[current_index]
        var to_stop: Dictionary = stops[target]
        var a_id := String(from_stop.id)
        var b_id := String(to_stop.id)
        var recipe := _world_transfer_recipe(a_id,b_id,evidence.pair(a_id,b_id))
        recipe["continuous_route"] = path
        recipe["platform_names"] = {a_id:String(from_stop.name),b_id:String(to_stop.name)}
        recipe["platform_routes"] = {a_id:" / ".join(from_stop.routes),b_id:" / ".join(to_stop.routes)}
        if a_id in TIMES_SQUARE_STOPS and b_id in TIMES_SQUARE_STOPS:
            recipe["platform_names"] = {"127":"7 Av","725":"Flushing Line","902":"42 St Shuttle",
                "A27":"Port Authority","R16":"Broadway"}
            recipe["times_guides"] = true
        var material := "tiled_bands" if recipe.has("times_guides") or "tiled_bands" in recipe.get("features",[]) else "schematic"
        var title := String(recipe.get("title","%s / %s" % [from_stop.name,to_stop.name]))
        _world_passage = Passage.new()
        _world_passage.name = "WorldPaidPassage"
        add_child(_world_passage)
        _world_passage.build(path[0],path[-1],title,material,Vector3.ZERO,Vector3.ZERO,recipe,a_id,b_id)
        if _world_passage.walk_points().size() < 2:
            _discard_world_passage()
            return false
        _world_passage_from = current_index
        _world_passage_to = target
    _world_passage_reversed = current_index == _world_passage_to
    active_passage = _world_passage
    _stream_transfer_halls(body.global_position)
    _sync_street_links()
    transfer_destination = target
    _scene_lighting(false,true)
    passage_fill.global_position = body.global_position+Vector3.UP*2.35
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _update_transfer_hint()
    return true


# Adjacent decks are independent streamed interiors. Keep the two floors
# loaded across a seam, then retire the hall behind the first bend.
func _stream_transfer_halls(feet: Vector3) -> void:
    var path: PackedVector3Array = _world_transfer_paths[Vector2i(_world_passage_from,_world_passage_to)]
    for index in [_world_passage_from,_world_passage_to]:
        var station: Node3D = station_nodes[index]
        var mouth := path[0] if index==_world_passage_from else path[-1]
        var distance := feet.distance_to(mouth)
        var bend := path[0].distance_to(path[1]) if index==_world_passage_from else path[-1].distance_to(path[-2])
        # Keep the hall visible along the straight approach, including a look
        # back from the turn. Only its near landing needs active collision.
        if distance < 3.35:
            var other := _world_passage_to if index==_world_passage_from else _world_passage_from
            if station.process_mode == Node.PROCESS_MODE_DISABLED or _transfer_portal_for(index,other).visible:
                _reveal_link_side(index)
        else:
            if station.process_mode != Node.PROCESS_MODE_DISABLED:
                station.process_mode = Node.PROCESS_MODE_DISABLED
                station.set_lighting_active(false)
            station.visible = distance < bend+4.0


func _reveal_link_side(index: int) -> void:
    var station: Node3D = station_nodes[index]
    station.show()
    station.process_mode = Node.PROCESS_MODE_INHERIT
    station.set_lighting_active(true)
    var other := _world_passage_to if index==_world_passage_from else _world_passage_from
    var portal := _transfer_portal_for(index,other)
    if portal != null:
        portal.hide()
        portal.process_mode = Node.PROCESS_MODE_DISABLED


func _finish_world_transfer(index: int) -> void:
    _reveal_link_side(index)
    for other in [_world_passage_from,_world_passage_to]:
        if other != index:
            station_nodes[other].hide()
            station_nodes[other].process_mode = Node.PROCESS_MODE_DISABLED
            station_nodes[other].set_lighting_active(false)
    active_passage = null
    transfer_destination = -1
    current_index = index
    _discard_world_passage()
    _use_street_link(index)
    selector.set_current_station(index)
    _scene_lighting(stops[index].environment != "tunnel")
    _update_transfer_hint()
    arrivals.refresh()


func _discard_world_passage() -> void:
    if is_instance_valid(_world_passage):
        if active_passage == _world_passage: active_passage = null
        remove_child(_world_passage)
        _world_passage.queue_free()
    for index in [_world_passage_from,_world_passage_to]:
        var other := _world_passage_to if index==_world_passage_from else _world_passage_from
        var portal := _transfer_portal_for(index,other)
        if portal != null:
            portal.process_mode = Node.PROCESS_MODE_INHERIT
            portal.show()
    _world_passage = null
    _world_passage_from = -1
    _world_passage_to = -1
    _world_passage_reversed = false


func _remove_passage() -> void:
    if citywide_mode: _discard_world_passage()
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
    if transfer_destination < 0: return
    if citywide_mode: _finish_world_transfer(transfer_destination)
    else: _return_to_station_mouth(transfer_destination)


func _return_to_station_mouth(index: int) -> void:
    select_station(index)
    var portal: Node3D = transfer_portals.get(index)
    if portal != null:
        body.global_position = portal.to_global(Vector3(-.84,.045,0))
        body.rotation.y = PassengerRide.heading_yaw(-portal.approach_direction())
        body.reset_physics_interpolation()
    body.velocity = Vector3.ZERO
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _update_transfer_hint() -> void:
    if fly_camera.current:
        transfer_hud.text = "Нет места для посадки. Наведи камеру на улицу или платформу." \
            if Time.get_ticks_msec() < _fly_notice_until \
            else "Свободная камера · Пробел / Q: выше / ниже · G: встать здесь"
        return
    if passenger.is_aboard():
        _update_passenger_hint()
        return
    if passenger_notice_until > Time.get_ticks_msec():
        transfer_hud.text = "Рейс закончился. Ты на последней платформе."
        return
    if not street_active and not fullscreen_passage() and current_index >= 0:
        var platform := _boarding_platform()
        var entry := passenger.boarding_point(train_draw.boardable_cars(),platform,body.global_position)
        if not entry.is_empty():
            transfer_hud.text = "В поезд %s можно зайти пешком через открытую дверь" % entry.route
            return
        if body.is_on_floor() and PassengerRide.track_return_point(body.global_position,platform).is_finite():
            transfer_hud.text = "E: подняться на платформу"
            return
    if citywide_mode and street_active:
        transfer_hud.text = "WASD: идти   ·   Ищи открытые входы на карте   ·   M: карта"
    elif citywide_mode and _inside_street_entrance:
        transfer_hud.text = "WASD: иди по лестнице   ·   M: карта"
    elif street_active:
        if arrival_deck:
            transfer_hud.text = "Вход MTA · условная площадка   ·   E / X: на станцию   ·   M: карта"
        else:
            transfer_hud.text = "Улица: рельеф NYC LiDAR   ·   WASD: ходить   ·   E / X: на станцию   ·   M: карта"
    elif is_instance_valid(exit_preview):
        transfer_hud.text = "У точки MTA: T на улицу   ·   E / X обратно на станцию   ·   M: карта"
    elif is_instance_valid(active_passage):
        transfer_hud.text = "Иди по указателям к платформам   ·   M: карта"
    elif _is_archer_deck(current_index):
        transfer_hud.text = "Пересадка E ↔ J/Z: иди к указателю Upper / Lower level   ·   M: карта"
    elif _is_west_fourth(current_index):
        transfer_hud.text = "Пересадка A/C/E ↔ B/D/F/M: иди к указателю Upper / Lower level   ·   M: карта"
    elif _is_east_53(current_index):
        transfer_hud.text = "Пересадка E/F ↔ 6: иди по указателям Lexington Av / 53 St или 51 St   ·   M: карта"
    elif citywide_mode and transfer_portals.has(current_index):
        transfer_hud.text = "У лестницы Exit / Transfer нажми E для выбора пути   ·   M: карта"
    elif current_index >= 0 and station_nodes.has(current_index) and not _walkable_transfer_targets(current_index).is_empty():
        transfer_hud.text = "Пересадка: иди к указателю Transfer   ·   X: выходы MTA   ·   M: карта"
    elif current_index >= 0 and stops[current_index]["environment"] != "tunnel":
        transfer_hud.text = "WASD: ходить   ·   T: на улицу   ·   X: выходы MTA   ·   M: карта"
    else:
        transfer_hud.text = "Клик: захват мыши   ·   WASD: ходить   ·   X: выходы MTA   ·   M: карта"

func _update_passenger_hint() -> void:
    var station_id := String(passenger_state.get("station_id",""))
    var next_id := String(passenger_state.get("next_station_id",""))
    var name_id := station_id if not station_id.is_empty() else next_id
    var index := int(by_id.get(name_id,-1))
    var label := String(stops[index].name) if index >= 0 else ""
    var next := "Следующая: %s" % label if not label.is_empty() else "Поезд в пути"
    if passenger_state.get("dwell",false):
        if not passenger.alighting_point(train_draw.door_cars(),_boarding_platform()).is_empty():
            next = "%s · Можно выйти через открытую дверь" % label
        else:
            next = "%s · Подойди к открытой двери" % label
    elif passenger_state.get("turnaround",false):
        next = "Смена направления"
    transfer_hud.text = "Поезд %s   ·   %s   ·   WASD и мышь   ·   M: карта" % [passenger.route,next]


func return_to_line_one() -> void:
    if citywide_mode: return
    get_tree().call_deferred("change_scene_to_file",DEMO)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1:
        get_viewport().set_input_as_handled()
        return_to_line_one()
        return
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F4:
        get_viewport().set_input_as_handled()
        if citywide_mode: show_overview()
        else: get_tree().call_deferred("change_scene_to_file",CITY)
        return
    if current_index < 0 or borough_map.opened: return
    if event is InputEventKey and event.pressed and not event.echo:
        if citywide_mode and event.physical_keycode == KEY_G:
            toggle_free_camera()
            get_viewport().set_input_as_handled()
            return
        if event.physical_keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif fly_camera.current:
            return
        elif event.physical_keycode == KEY_T:
            enter_street()
            get_viewport().set_input_as_handled()
        elif event.physical_keycode == KEY_X:
            _exit_key()
            get_viewport().set_input_as_handled()
        elif event.physical_keycode == KEY_E:
            _transfer_key()
            get_viewport().set_input_as_handled()
        elif (event.physical_keycode == KEY_J or (event.physical_keycode == KEY_NONE and event.keycode == KEY_J)) \
                and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed or event.shift_pressed):
            wait_for_train()
            get_viewport().set_input_as_handled()
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        if fly_camera.current:
            fly_camera.rotation.y -= event.screen_relative.x*.002
            fly_camera.rotation.x = clampf(fly_camera.rotation.x-event.screen_relative.y*.002,-1.52,1.52)
        else:
            body.rotate_y(-event.screen_relative.x * .002)
            camera.rotation.x = clampf(camera.rotation.x-event.screen_relative.y*.002,-1.52,1.52)

func _physics_process(delta: float) -> void:
    if passenger.transitioning():
        _walk_door_step(delta)
        return
    if current_index < 0 or controls_blocked(): return
    var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
    var x := 0.0
    var z := 0.0
    if captured:
        x = float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
        z = float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
    var sprinting := captured and Input.is_physical_key_pressed(KEY_SHIFT)
    if fly_camera.current:
        if _fly_land_requested:
            _land_free_camera()
            return
        if captured:
            var lift := float(Input.is_physical_key_pressed(KEY_SPACE))-float(Input.is_physical_key_pressed(KEY_Q))
            fly_step(delta,Vector3(x,lift,z),sprinting)
        _city_sound.foot_travel(Vector3.ZERO,Vector3.ZERO,false,false)
        return
    var before := body.global_position
    var riding := passenger.is_aboard()
    walk_step(delta,Vector2(x,z),captured and Input.is_physical_key_pressed(KEY_SPACE),sprinting)
    var on_ground := body.is_on_floor()
    if riding: on_ground = passenger.is_aboard()
    elif street_active: on_ground = absf(body.global_position.y-street_foot_y-.026) < .015
    var steady := riding == passenger.is_aboard() and not passenger.transitioning()
    _city_sound.foot_travel(before,body.global_position,on_ground and steady,sprinting)

func _walkable_floor_ahead(feet: Vector3) -> bool:
    var probe := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.43,feet-Vector3.UP*3.1,1,[body.get_rid()])
    return not get_world_3d().direct_space_state.intersect_ray(probe).is_empty()


func _has_door_footing(feet: Vector3, platform: Dictionary) -> bool:
    if body.is_on_floor(): return true
    if body.velocity.y < -.66 or body.velocity.y > .05 or not PassengerRide.is_on_platform(
            feet,platform,-PassengerRide.WALK_FLOOR_MARGIN):
        return false
    var contact := KinematicCollision3D.new()
    return body.test_move(body.global_transform,Vector3.DOWN*.095,contact) and contact.get_normal().y > .64


func walk_step(delta: float, wish: Vector2, jumping: bool, sprinting := false) -> void:
    if passenger.transitioning():
        _walk_door_step(delta)
        return
    if passenger.is_aboard():
        _walk_passenger(delta,wish,sprinting)
        return
    if street_active:
        _walk_surface(delta,wish,jumping,sprinting)
        return
    if citywide_mode and not fullscreen_passage() and station_nodes.has(current_index):
        var deck = station_nodes[current_index]
        if deck is StationKit and deck.ride_times_lift(body,delta): return
    if citywide_mode and street_entrance is ContinuousEntrance and not is_instance_valid(active_passage):
        if street_entrance.lift_step(body,delta): return
    var walk := body.transform.basis * Vector3(wish.x,0,wish.y).normalized()*walk_speed(3.05,sprinting)
    var on_station := current_index >= 0 and not fullscreen_passage()
    if on_station and walk.length_squared() > 0.0:
        var feet := body.global_position
        var motion := walk*delta
        var grounded := not jumping and body.is_on_floor()
        var cars := train_draw.boardable_cars()
        if not jumping and not cars.is_empty():
            var platform := _boarding_platform()
            grounded = _has_door_footing(feet,platform)
            if grounded and _board_passenger(passenger.walking_entry(cars,platform,feet,motion),true):
                return
        if train_draw.blocks_walking_step(feet,feet+motion,PassengerRide.WALKER_RADIUS,grounded):
            walk = Vector3.ZERO
    if citywide_mode and walk.length_squared() > 0.0 and not _walkable_floor_ahead(body.global_position+walk*delta):
        walk = Vector3.ZERO
    body.velocity.x = walk.x
    body.velocity.z = walk.z
    body.velocity.y = maxf(-29.0,body.velocity.y-delta*17.0)
    if jumping and body.is_on_floor(): body.velocity.y = 5.5
    if body.is_on_floor() and walk.length_squared() > 0.0:
        var step := Vector3.UP*.058
        if body.test_move(body.global_transform,walk*delta) and not body.test_move(body.global_transform.translated(step),walk*delta):
            body.global_position += step
    var before := body.global_position
    body.move_and_slide()
    if not jumping and body.is_on_floor():
        if citywide_mode and _walk_city_entrance(before,body.global_position): return
        if on_station and _walk_station_portal(before,body.global_position): return
        if is_instance_valid(active_passage) and _walk_passage_exit(before,body.global_position): return
    if on_station: _remember_platform_floor()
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
    if not citywide_mode and not on_station and body.global_position.y < -75.0:
        if is_instance_valid(exit_preview):
            start_exit(chosen_exit)
        elif transfer_destination >= 0:
            start_transfer(transfer_destination)
        else:
            select_station(current_index)
