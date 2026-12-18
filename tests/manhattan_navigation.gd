extends SceneTree
## Run with --script res://tests/manhattan_navigation.gd from a normal project copy.

const LINE_ONE := "res://scenes/line_1_stations.tscn"
const MANHATTAN := "res://scenes/manhattan_preview.tscn"
const ENTRANCES := "res://data/manhattan_public_entrances.json"
const TIMES_SQUARE := "row-c8a5_gxum.qruv"
const PORT_AUTHORITY_PASSAGE := "row-dxfb_eerp-56ky"
const STEP := 1.0/60.0

var checks := 0
var failures := 0

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    root.size = Vector2i(1280,840)
    await _open_main()
    await _check_flight()
    await _check_f3()
    await _open_main()
    await _check_entrance_click()
    await _finish()

func _open_main() -> void:
    var entry: String = ProjectSettings.get_setting("application/run/main_scene")
    _expect(entry == LINE_ONE,"F5 opens playable Line 1")
    if change_scene_to_file(entry) != OK:
        quit(1)
        return
    await scene_changed
    await _ready_for_input(current_scene)

func _ready_for_input(scene: Node) -> void:
    var extension = scene.get_node_or_null("FullLine1")
    if extension != null and not extension.built:
        await extension.route_ready
    elif scene.scene_file_path == MANHATTAN and not scene.get("network_built"):
        await scene.network_ready
    await process_frame
    await process_frame

func _check_flight() -> void:
    var demo := current_scene
    var observer: Node3D = demo.get_node("Observer")
    var extension = demo.get_node("FullLine1")
    var camera: Camera3D = root.get_camera_3d()
    var before := observer.global_transform
    var pitch := camera.rotation.x
    var fov := camera.fov
    var slab: Node3D = demo.get_node("Ground/Surface")
    var collision: CollisionShape3D = demo.get_node("Ground/Collider")
    var ground_was_visible := slab.visible
    _press(KEY_F,true)
    await process_frame
    var terrain := extension.get_node_or_null("FlightTerrain") as Node3D
    if _expect(terrain != null and terrain.visible,"Shift+F shows real terrain rather than the blank tiled slab"):
        var roads := terrain.get_node_or_null("StreetCenterlines") as Node3D
        _expect(roads != null and roads.is_visible_in_tree() and roads.get_child_count() > 0,
            "aerial mode draws actual street centerlines")
        _expect(not slab.visible and not collision.disabled,
            "aerial mode hides the legacy slab without changing station collision")
        _expect(observer.global_position.y > before.origin.y + 19.0 and root.get_camera_3d() == camera,
            "aerial mode raises the same player camera above the terrain")
        var geo_before: Vector2 = extension.position_on_map()
        var airborne := observer.global_position
        _key(KEY_W,true)
        for tick in 22:
            await physics_frame
        _key(KEY_W,false)
        _expect(observer.global_position.distance_to(airborne) > .75
            and extension.position_on_map().distance_to(geo_before) > .000004,
            "flight movement updates geographic map coordinates")
        await _snapshot("nav_after_flight.png")
    _press(KEY_F,true)
    _expect(current_scene == demo and not observer.get("flying") and root.get_camera_3d() == camera,
        "second Shift+F returns to playable Line 1")
    _expect(observer.global_transform.is_equal_approx(before) and is_equal_approx(camera.rotation.x,pitch)
        and is_equal_approx(camera.fov,fov),"flight restores exact body transform, view pitch and FOV")
    _expect(slab.visible == ground_was_visible and (terrain == null or not terrain.visible),
        "flight-only landscape and legacy slab visibility restore")
    await process_frame

func _check_f3() -> void:
    _press(KEY_F3)
    await _wait_view()
    var scene := current_scene
    var map := _map_in(scene)
    if not _expect(map != null and map.opened,"F3 opens populated 2D subway overview"):
        return
    _expect(map._surface.routes.size() >= 24 and map._surface.stations.size() >= 140,
        "F3 2D map has routes and stations, not empty overlay")
    await _snapshot("nav_after_f3.png")
    _press(KEY_ESCAPE)
    await process_frame
    _expect(not map.opened,"Escape closes the 2D overview")
    _check_playable_camera(scene,"Escape from F3")
    if scene.scene_file_path != MANHATTAN:
        return
    var viewport_camera := root.get_camera_3d()
    var saved_station: int = scene.current_index
    _press(KEY_F2)
    _press(KEY_HOME)
    _expect(map.opened,"Home opens the same 2D map")
    _press(KEY_ESCAPE)
    await process_frame
    _expect(not scene.selector._menu.visible and not scene.selector._search.has_focus(),
        "Home then Escape releases the old F2 search and menu")
    _expect(scene.current_index == saved_station and root.get_camera_3d() == viewport_camera,
        "Home then Escape restores previous playable station and camera")

func _check_playable_camera(scene: Node, context: String) -> void:
    var viewpoint := root.get_camera_3d()
    _expect(viewpoint != null and viewpoint.projection == Camera3D.PROJECTION_PERSPECTIVE,
        context+" returns to 3D gameplay, not floating 3D atlas")
    if scene.scene_file_path == MANHATTAN:
        _expect(scene.current_index >= 0 and scene.camera == viewpoint,
            context+" exposes a walkable station with the player camera")

func _check_entrance_click() -> void:
    var demo := current_scene
    _press(KEY_M)
    await process_frame
    var old_map := _map_in(demo)
    if not _expect(old_map != null and old_map.opened,"M opens map from F5"):
        return
    var surface: Control = old_map._surface
    var official := _known_entrance(TIMES_SQUARE)
    if not _expect(not official.is_empty(),"official Times Sq exit fixture"):
        return
    var station_geo := Vector2.ZERO
    for stop in surface.stations:
        if stop.id == "127":
            station_geo = stop.point
            break
    _expect(station_geo != Vector2.ZERO,"Times Sq line 1 station marker exists")
    surface.map_center = station_geo
    surface.zoom = 16.0
    await process_frame
    _click(surface,surface.project(station_geo))
    await process_frame
    _expect(current_scene == demo and old_map.opened and surface.select_stop() != null,
        "one station click shows station details without teleporting")

    var official_geo := Vector2(official["lat"],official["lon"])
    var geo_point: Vector2 = surface.geo_to_map(official_geo)
    surface.map_center = geo_point
    await process_frame
    var found := false
    for dot in surface.visible_entrances():
        if dot.point.distance_to(geo_point) < .00004:
            found = true
            break
    if not _expect(found,"official entrance pin visibly selectable at full zoom"):
        return
    _click(surface,surface.project(geo_point))
    await _wait_view(true)
    var preview := current_scene
    if not _expect(preview.scene_file_path == MANHATTAN,"one entrance tap hands off from Line 1 to Manhattan"):
        return
    var received: Variant = preview.get("last_map_entry")
    if not _expect(received is Dictionary and received.get("id","") == TIMES_SQUARE,
            "Manhattan consumed the official entrance clicked on the F5 map"):
        return
    _expect(not has_meta("city_below_jump"),"one-shot cross-scene entrance payload cleared")
    _expect(Vector2(received["lat"],received["lon"]).distance_to(official_geo) <= .000001,
        "handoff preserved official coordinates")
    var stop_id: String = preview.stops[preview.current_index]["id"] if preview.current_index >= 0 else ""
    _expect(stop_id == official["stop_id"],"entrance uses its own public platform group")
    _expect(preview.street_active and not preview.borough_map.opened and root.get_camera_3d() == preview.camera,
        "pin opens playable street view instead of the atlas, map or underground platform")
    _expect(preview.street_paving.visible,"arrived street shows local street geometry")
    await _snapshot("nav_after_map_entrance.png")
    var before: Vector2 = preview.position_on_map()
    _expect(before.distance_to(official_geo) < .00028,"player starts at canonical entrance or its adjacent supported landing")
    var before_world: Vector3 = preview.body.global_position
    _expect(preview.terrain.ground_at(before_world.x,before_world.z) == preview.street_foot_y,
        "spawn follows actual local geographic terrain")
    var moved := false
    for wish: Vector2 in [Vector2(0,-1),Vector2(1,0),Vector2(0,1),Vector2(-1,0)]:
        for tick in 65:
            preview.walk_step(STEP,wish,false)
        var new_geo: Vector2 = preview.position_on_map()
        if preview.body.global_position.distance_to(before_world) > 1.1 and new_geo.distance_to(before) > .000007:
            moved = true
            break
    _expect(moved,"street movement updates both observer world position and live map coordinates")
    var station_before: int = preview.current_index
    _press(KEY_F3)
    await process_frame
    _expect(preview.borough_map.opened and preview.street_active,"F3 opens the 2D overview without replacing walked street mode")
    _press(KEY_ESCAPE)
    await process_frame
    _expect(not preview.borough_map.opened and preview.street_active and preview.current_index == station_before,
        "Escape restores the actual street, not the old top camera")
    var alternative := official.duplicate()
    alternative["id"] = "not-an-official-mta-entrance"
    _expect(not bool(preview.call("teleport_to_entrance",alternative)),"unknown entrance IDs cannot teleport")
    alternative = official.duplicate()
    alternative["lat"] = float(official["lat"])+.036
    var forwarded := bool(preview.call("teleport_to_entrance",alternative))
    if forwarded:
        var still_official: Dictionary = preview.get("last_map_entry")
        _expect(Vector2(still_official["lat"],still_official["lon"]).distance_to(official_geo) <= .000001,
            "entry coordinates resolve to the authoritative ID rather than an altered point")
    else:
        _expect(preview.current_index == station_before,"altered entry does not disturb the current view")

    await _check_entrance_row(preview)

func _check_entrance_row(preview: Node) -> void:
    var map = preview.borough_map
    var indoors := _known_entrance(PORT_AUTHORITY_PASSAGE)
    _press(KEY_M)
    if not _expect(map.opened,"street M opens map for alternate entrance"):
        return
    if not map._entrance_dock.visible:
        map._entrance_list_toggle.pressed.emit()
    map._entrance_filter.set_pressed_no_signal(false)
    map._entrance_search.text = PORT_AUTHORITY_PASSAGE
    map._filter_entrance_list()
    var list: ItemList = map._entrance_list
    var row := -1
    for i in list.item_count:
        if list.get_item_metadata(i).row.get("id","") == PORT_AUTHORITY_PASSAGE:
            row=i
            break
    if not _expect(row >= 0,"entrance list searches for authority's exact entrance ID"):
        return
    list.select(row)
    list.ensure_current_is_visible()
    await process_frame
    if DisplayServer.get_name() == "headless":
        list.item_clicked.emit(row,Vector2.ZERO,MOUSE_BUTTON_LEFT)
    else:
        var row_location := list.get_item_rect(row).get_center()
        row_location.y -= list.get_v_scroll_bar().value
        _click(list,row_location)
    await process_frame
    var selected: Dictionary = preview.last_map_entry
    if not _expect(selected.get("id","") == PORT_AUTHORITY_PASSAGE and not map.opened,
            "one entrance list row click places player and closes full map"):
        return
    _expect(preview.arrival_deck and preview.street_active and is_instance_valid(preview.arrival_marker),
        "indoor passage uses a labelled local landing, not a fabricated walkable outdoor level")
    var geographic: Vector2 = preview.position_on_map()
    _expect(geographic.distance_to(Vector2(indoors["lat"],indoors["lon"])) < .000002,
        "indoor fallback remains geographically anchored at official entrance")

func _known_entrance(id: String) -> Dictionary:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENTRANCES))
    if parsed is Dictionary:
        for record: Dictionary in parsed.get("entries",[]):
            if record.get("id","") == id:
                return record
    return {}

func _wait_view(wait_cross_scene := false) -> void:
    var deadline := Time.get_ticks_msec() + (13000 if wait_cross_scene else 1100)
    while Time.get_ticks_msec() < deadline:
        var scene := current_scene
        if scene != null:
            if scene.scene_file_path == MANHATTAN and scene.get("network_built"):
                await process_frame
                return
            if not wait_cross_scene and scene.scene_file_path == LINE_ONE and _map_in(scene) != null                     and _map_in(scene).opened:
                await process_frame
                return
        await process_frame

func _map_in(scene: Node) -> Node:
    if scene == null:
        return null
    if scene.scene_file_path == MANHATTAN:
        return scene.get("borough_map")
    var extension = scene.get_node_or_null("FullLine1")
    return extension.borough_map if extension != null else null

func _press(key: Key, shift := false) -> void:
    _key(key,true,shift)
    _key(key,false,shift)

func _key(key: Key, is_down: bool, shift := false) -> void:
    var input := InputEventKey.new()
    input.keycode=key
    input.physical_keycode=key
    input.pressed=is_down
    input.shift_pressed=shift
    Input.parse_input_event(input)
    Input.flush_buffered_events()

func _click(surface: Control, local_point: Vector2) -> void:
    for is_down: bool in [true,false]:
        var input := InputEventMouseButton.new()
        input.button_index=MOUSE_BUTTON_LEFT
        input.pressed=is_down
        if DisplayServer.get_name() == "headless":
            input.position=local_point
            input.global_position=surface.global_position+local_point
            surface._gui_input(input)
        else:
            input.position=surface.global_position+local_point
            input.global_position=input.position
            root.push_input(input,true)

func _snapshot(name: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    for frame in 4:
        await process_frame
        RenderingServer.force_draw(false)
    var image := root.get_texture().get_image()
    _expect(not image.is_empty() and image.save_png(ProjectSettings.globalize_path("res://"+name)) == OK,
        "native screenshot recorded: "+name)

func _expect(ok: bool, text: String) -> bool:
    checks += 1
    if not ok:
        failures+=1
        print("FAIL ",text)
    return ok

func _finish() -> void:
    print("Manhattan navigation: %d checks, %d failures." % [checks,failures])
    if current_scene != null:
        current_scene.queue_free()
    await process_frame
    await process_frame
    quit(0 if failures == 0 else 1)
