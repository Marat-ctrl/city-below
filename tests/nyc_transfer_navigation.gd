extends SceneTree
## Run on a citywide candidate checkout with the official outer transfer dataset.

const LINE_ONE := "res://scenes/line_1_stations.tscn"
const CITY := "res://scenes/city_preview.tscn"
const PUBLIC_TRANSFERS := "res://data/nyc_public_transfers.json"
const OUTER_ENTRANCES := "res://data/nyc_outer_public_entrances.json"
const YANKEE_PUBLIC_PIN := "row-wk7s_bff2-k54d"
const STEP := 1.0/60.0
const SAMPLE_WALKS := [["414","D11"],["719","F09"],["A51","L22"]]

var checks := 0
var failures := 0
var walks := 0

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    if not _expect(change_scene_to_file(LINE_ONE)==OK,"load F5 scene at the real entry point"):
        _finish()
        return
    await scene_changed
    var line_one := current_scene
    var full_line = line_one.get_node("FullLine1")
    if not full_line.built:
        await full_line.route_ready
    await process_frame
    _press(KEY_F4)
    var deadline := Time.get_ticks_msec()+90000
    while (current_scene==null or current_scene.scene_file_path!=CITY
            or not current_scene.get("network_built")) and Time.get_ticks_msec()<deadline:
        await process_frame
    var scene := current_scene
    if not _expect(scene!=null and scene.scene_file_path==CITY and scene.get("network_built"),
            "F4 enters the playable citywide scene"):
        await _finish()
        return
    scene.set_process(false)
    scene.set_physics_process(false)
    await process_frame
    var borough_map = scene.borough_map
    if not borough_map.opened:
        _press(KEY_M)
        await process_frame
    if _expect(borough_map.opened,"M opens the 2D city map"):
        _check_outer_map_station(scene)
        await _check_real_entrance(scene)
        if not borough_map.opened:
            _press(KEY_M)
        _press(KEY_ESCAPE)
        _expect(not borough_map.opened,"Escape restores the loaded city platform")
    _check_graph(scene)
    _expect(scene.stops.size()==499 and scene.by_id.has("S31"),"496 public stations include SIR, plus three separate deck records")
    if scene.by_id.has("S31"):
        _expect(scene.available_transfers(scene.by_id["S31"]).is_empty(),"no fake paid subway tunnel at Staten Island ferry terminal")
    var pairs := _walk_choices()
    for pair: Array in pairs:
        await _walk_passage(scene,pair[0],pair[1])
        await _walk_passage(scene,pair[1],pair[0])
    _expect(walks==pairs.size()*2,"every selected passage walked in both directions")
    await _shared_platform(scene,"718","R09")
    await _shared_platform(scene,"R09","718")
    await _street_only(scene)
    await _finish()

func _check_outer_map_station(scene: Node) -> void:
    var surface = scene.borough_map._surface
    var record: Dictionary = scene.stops[scene.by_id["A51"]]
    var point: Vector2 = surface.geo_to_map(Vector2(record["lat"],record["lon"]))
    surface.map_center=point
    surface.zoom=12.0
    var old_index: int = scene.current_index
    for is_down: bool in [true,false]:
        var click := InputEventMouseButton.new()
        click.button_index=MOUSE_BUTTON_LEFT
        click.pressed=is_down
        click.position=surface.project(point)
        click.global_position=surface.global_position+click.position
        surface._gui_input(click)
    var station = surface.select_stop()
    _expect(station!=null and station.id=="A51","click identifies the Brooklyn station in the live map")
    _expect(scene.current_index==old_index and scene.borough_map.opened,
        "station info click does not pretend to be an entrance or a connector")

func _check_real_entrance(scene: Node) -> void:
    var contents: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUTER_ENTRANCES))
    var known := {}
    for row: Dictionary in contents.get("entries",[]):
        if row.get("id","")==YANKEE_PUBLIC_PIN:
            known=row
            break
    if not _expect(not known.is_empty(),"published outer Bronx stair entry exists"):
        return
    var surface = scene.borough_map._surface
    var geography := Vector2(known["lat"],known["lon"])
    var point: Vector2 = surface.geo_to_map(geography)
    surface.map_center=point
    surface.zoom=16.0
    await process_frame
    var found := false
    for dot in surface.visible_entrances():
        if dot.row.get("id","")==YANKEE_PUBLIC_PIN:
            found=true
            break
    if not _expect(found,"outer entrance pin is truly visible when zoomed"):
        return
    var feet: Vector3 = scene.body.global_position
    var current: int = scene.current_index
    for is_down: bool in [true,false]:
        var click := InputEventMouseButton.new()
        click.button_index=MOUSE_BUTTON_LEFT
        click.pressed=is_down
        click.position=surface.project(point)
        click.global_position=surface.global_position+click.position
        surface._gui_input(click)
    await process_frame
    var entry = surface.selected_entrance
    _expect(entry!=null and entry.row.id==YANKEE_PUBLIC_PIN,"click selects the canonical Bronx pin")
    _expect(scene.borough_map.opened and scene.current_index==current and scene.body.global_position==feet,
        "selecting a map pin sets wayfinding without moving the player")

func _walk_choices() -> Array:
    if OS.get_environment("CITY_FULL_TRANSFER_QA") != "1":
        return SAMPLE_WALKS
    var pairs := []
    var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PUBLIC_TRANSFERS))
    for link: Dictionary in doc["transfers"]:
        if link["kind"]=="paid" and link["layout"]=="passage":
            pairs.append([link["from"],link["to"]])
    return pairs

func _check_graph(scene: Node) -> void:
    var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PUBLIC_TRANSFERS))
    var found := {}
    var checked_rows := 0
    var paid := 0
    for link: Dictionary in doc["transfers"]:
        var a: int = scene.by_id.get(link["from"],-1)
        var b: int = scene.by_id.get(link["to"],-1)
        var label := "%s / %s" % [link["from"],link["to"]]
        if not _expect(a>=0 and b>=0 and a!=b and not found.has(label),"canonical unique row "+label):
            continue
        found[label]=true
        var a_links: Array = scene.available_transfers(a)
        var b_links: Array = scene.available_transfers(b)
        if link["kind"]=="paid":
            paid+=1
            _expect(b in a_links and a in b_links,"bidirectional paid UI links for "+label)
            _expect(scene.transfer_layouts.get(Vector2i(a,b),"")==link["layout"]
                    and scene.transfer_layouts.get(Vector2i(b,a),"")==link["layout"],
                "explicit layout preserved for "+label)
        else:
            _expect(b not in a_links and a not in b_links,"street-only transfer excluded from paid links: "+label)
        checked_rows+=1
    _expect(checked_rows==24 and paid==23,"city data preserves the complete official outer transfer index")

func _walk_passage(scene: Node, from_id: String, to_id: String) -> void:
    var a: int = scene.by_id[from_id]
    var b: int = scene.by_id[to_id]
    var label := "%s → %s" % [from_id,to_id]
    scene.select_station(a)
    await physics_frame
    if not await _click_transfer(scene,b,label):
        return
    var passage: Node3D = scene.active_passage
    if not _expect(is_instance_valid(passage) and scene.current_index==a,
            "paid selection opens a walkable passage, not a teleport: "+label):
        return
    var path: PackedVector3Array = passage.walk_points()
    if not _expect(path.size()>1 and path[0].distance_to(path[-1])>0.05,
            "walkable chainage anchors exist: "+label):
        return
    for tick in 4:
        await physics_frame
    for target: Vector3 in path.slice(1):
        var reached := await _walk_to(scene,target)
        for frame in 6:
            await physics_frame
            scene.walk_step(STEP,Vector2.ZERO,false)
        if not _expect(reached and scene.body.is_on_floor() and scene.body.global_position.distance_to(target)<.43,
                "walkable floor reaches checkpoint %s from %s (%s)" % [str(target),str(scene.body.global_position),label]):
            return
    var toward := path[-1]-path[-2]
    toward.y = 0.0
    var out := path[-1]+toward.normalized()*.58
    if _expect(await _walk_to(scene,out) and scene.current_index==b and scene.active_passage==null,
            "walking across the threshold enters the destination without E: "+label):
        walks+=1

func _walk_to(scene: Node, target: Vector3) -> bool:
    for frame in ceili(_flat(target,scene.body.global_position)*28.0)+120:
        var motion: Vector3 = target-scene.body.global_position
        motion.y = 0.0
        if motion.length()<.10: return true
        scene.body.rotation.y = atan2(-motion.x,-motion.z)
        await physics_frame
        scene.walk_step(STEP,Vector2(0,-1),false)
    return false

func _shared_platform(scene: Node, from_id: String, to_id: String) -> void:
    var a: int = scene.by_id[from_id]
    var b: int = scene.by_id[to_id]
    var label := "%s ↔ %s shared level" % [from_id,to_id]
    scene.select_station(a)
    await physics_frame
    if await _click_transfer(scene,b,label,true):
        _expect(scene.current_index==b and scene.active_passage==null,
            "switches shared-platform group without inventing a corridor: "+label)

func _street_only(scene: Node) -> void:
    var a: int = scene.by_id["254"]
    var b: int = scene.by_id["L26"]
    scene.select_station(a)
    await physics_frame
    var model := scene.station_nodes[a] as Node3D
    scene.body.global_position=scene._landing(model)+Vector3.UP*.043
    _press(KEY_E)
    await process_frame
    _expect(b not in scene.transfer_targets and not scene.start_transfer(b) and scene.active_passage==null,
        "Junius / Livonia remains street-only even if the exit menu is open")

func _click_transfer(scene: Node, target: int, label: String, shared := false) -> bool:
    var model := scene.station_nodes[scene.current_index] as Node3D
    scene.body.global_position=scene._landing(model)+Vector3.UP*.043
    scene.body.velocity=Vector3.ZERO
    _press(KEY_E)
    await process_frame
    var popup: PopupMenu = scene.transfer_menu
    var item: int = scene.transfer_targets.find(target)
    if not _expect(popup.visible and item>=0 and item<popup.item_count,"E offers published paid target: "+label):
        return false
    if shared:
        _expect(popup.get_item_text(item).contains("общая платформа"),"UI labels a shared platform instead of passage")
    popup.id_pressed.emit(popup.get_item_id(item))
    popup.hide()
    await process_frame
    return true

func _flat(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x-b.x,a.z-b.z).length()

func _press(key: Key) -> void:
    for is_down: bool in [true,false]:
        var input := InputEventKey.new()
        input.keycode=key
        input.physical_keycode=key
        input.pressed=is_down
        Input.parse_input_event(input)
        Input.flush_buffered_events()

func _expect(ok: bool, description: String) -> bool:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",description)
    return ok

func _finish() -> void:
    print("Citywide public transfers: %d paid passage walks, %d checks, %d failures." % [walks,checks,failures])
    if current_scene!=null:
        current_scene.queue_free()
    await process_frame
    await process_frame
    quit(0 if failures==0 else 1)
