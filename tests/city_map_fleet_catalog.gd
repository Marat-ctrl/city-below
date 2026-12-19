extends SceneTree

const METRO_MAP := preload("res://scripts/manhattan/borough_map.gd")
const HERE := Vector2(40.7003, -74.0139)

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var metro := METRO_MAP.new()
	metro.setup([], [{"id": "127", "name": "Times Sq", "lat": 40.7553, "lon": -73.9875,
		"routes": ["1"]}], func() -> Vector2: return HERE)
	root.add_child(metro)
	metro.set_open(true)
	if not metro.has_node("FleetTabs"):
		_check(false, "metro map has no fleet tabs")
		quit(1)
		return

	var tabs := metro.get_node("FleetTabs")
	var map_tab := tabs.find_child("MapTab", true, false) as Button
	var fleet_tab := tabs.find_child("FleetTab", true, false) as Button
	var world_page := tabs.find_child("MapPage", true, false) as Control
	var fleet_page := tabs.find_child("FleetPage", true, false) as Control
	_check(map_tab.button_pressed and world_page.is_visible_in_tree() and not fleet_page.visible,
		"opening M uses the map without building fleet cards")
	_check(fleet_page.find_child("R62A", true, false) == null, "thumbnails load lazily")
	var position: Vector2 = metro._surface.map_center
	metro._surface.zoom = 3.2
	fleet_tab.pressed.emit()
	await process_frame
	await process_frame
	_check(fleet_tab.button_pressed and fleet_page.is_visible_in_tree() and not world_page.visible,
		"fleet selection hides the map but leaves overlay open")
	_check(metro.opened and not metro._minimap.is_visible_in_tree(), "full map keeps minimap hidden")
	var grid := fleet_page.find_child("FleetCards", true, false) as GridContainer
	_check(grid.columns == 5, "Full HD lays out five cards in one row")
	for name: String in ["R62A", "R211A", "R211T", "R142", "R160B", "R179", "R188"]:
		var card := grid.get_node_or_null(name)
		_check(card != null, "%s has its own card" % name)
		if card == null:
			continue
		var picture := card.find_child("ModelImage", true, false) as TextureRect
		var game := card.find_child("GameUse", true, false) as Label
		var sources := card.find_child("RealUse", true, false) as Label
		_check(picture.texture != null and picture.texture.get_width() >= 500, "%s has an actual model image" % name)
		_check(game.text.begins_with("В игре") and sources.text.begins_with("В Нью-Йорке"),
			"%s separates simulated and real service" % name)
	map_tab.pressed.emit()
	_check(metro._surface.map_center == position and is_equal_approx(metro._surface.zoom, 3.2),
		"switching back restores the same map pan and zoom")
	_check(world_page.is_visible_in_tree() and not fleet_page.visible, "return leaves an interactive map")
	fleet_tab.pressed.emit()
	root.size = Vector2i(1280, 720)
	metro._place_minimap()
	await process_frame
	await process_frame
	_check(grid.columns == 5, "1280 × 720 keeps five readable columns")
	var last := grid.get_node_or_null("R160B") as Control
	_check(last != null and last.get_rect().end.x <= grid.size.x + 0.1,
		"1280 × 720 keeps the rightmost card within the scroll page")
	if last != null:
		var game := last.find_child("GameUse", true, false) as Label
		_check("расписании" in game.text and "пока нет" in game.text,
			"R160B real route evidence does not imply game fleet assignment")
	root.size = Vector2i(1050, 710)
	metro._place_minimap()
	await process_frame
	await process_frame
	_check(grid.columns == 2 and grid.get_parent() is ScrollContainer,
		"narrower windows use two scrollable columns")
	for name: String in ["R211A", "R211T", "R142", "R160B", "R179", "R188"]:
		var joint := grid.get_node(name).find_child("InsetView", true, false)
		_check(joint != null and (joint.get_child(0) as TextureRect).texture != null
			and joint.size.x > 0 and joint.size.y > 0,
			"%s has a visible rendered interior inset" % name)
	_press(KEY_ESCAPE)
	_check(not metro.opened, "Escape closes the full map from the catalog")
	_press(KEY_M)
	_check(metro.opened and world_page.is_visible_in_tree() and not fleet_page.visible,
		"M after closing reopens the existing map")
	fleet_tab.pressed.emit()
	metro.open_overview()
	_check(world_page.is_visible_in_tree() and not fleet_page.visible,
		"overview switches back to the map, not the catalog")
	metro.queue_free()
	await process_frame
	print("Fleet map catalog: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures else 0)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _check(passed: bool, label: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: ", label)
