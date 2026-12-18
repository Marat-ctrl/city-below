extends CanvasLayer

const INK := Color("#12181f")
const PANEL := Color("#171f28")
const CONTROL := Color("#202a35")
const BORDER := Color("#344452")
const TEXT := Color("#eef4fa")
const MUTED := Color("#a9b9c9")
const ACCENT := Color("#299886")
const LINE_CATALOG := "res://data/manhattan_line_descriptions.json"
const JUNCTION_CATALOG := "res://data/nyc_public_junctions.json"
const REFERENCE_INK := Color("#15171a")
const REFERENCE_EDGE := Color("#3e4247")
const REFERENCE_MUTED := Color("#bfc4ca")
const SERVICE_TYPES := {
	"local": "Локальная", "express": "Экспресс", "local_express": "Локальная и экспресс",
	"mixed": "Локальная и экспресс", "shuttle": "Шаттл", "railway": "Железная дорога",
}

class Station:
	var name := ""
	var search_name := ""
	var complex_id := ""
	var routes: Array[String] = []

class Interchange:
	var stops := 0
	var routes: Array[String] = []

var current_index := -1
var _stations: Array[Station] = []
var _interchanges: Dictionary[String, Interchange] = {}
var _routes: Array[String] = []
var _route_ids: Dictionary[String, int] = {}
var _visible_indices: Array[int] = []
var _on_select: Callable
var _on_overview: Callable
var _on_return: Callable
var _back_to_demo: Button
var _selected_name: Label
var _selected_meta: Label
var _complex_label: Label
var _toggle: Button
var map_open := false
var _menu: PanelContainer
var _search: LineEdit
var _route_filter: OptionButton
var _list: ItemList
var _result_count: Label
var _restore_mouse := Input.MOUSE_MODE_VISIBLE
var _station_page: VBoxContainer
var _line_page: VBoxContainer
var _stations_tab: Button
var _lines_tab: Button
var _line_picker: OptionButton
var _current_line_station: Label
var _line_badges: HFlowContainer
var _line_scroll: ScrollContainer
var _line_body: VBoxContainer
var _citywide := false
var _junctions: Array = []
var _junction_source := ""
var _line_cards: Dictionary = {}
var _line_aliases: Dictionary = {}
var _line_route := ""
var _line_choices: Array[String] = []
var _last_line_station := -2
var _line_context_dirty := true

func setup(stops: Array, on_select: Callable, on_overview: Callable, on_return: Callable, citywide := false) -> void:
	_citywide = citywide
	if is_instance_valid(_back_to_demo): _back_to_demo.visible = not _citywide
	_on_select = on_select
	_on_overview = on_overview
	_on_return = on_return
	_stations.clear()
	_interchanges.clear()
	_routes.clear()
	for stop: Dictionary in stops:
		var station := Station.new()
		station.name = str(stop.get("name", stop.get("id", "")))
		station.search_name = _normalize(station.name)
		station.complex_id = str(stop.get("complex", "")).strip_edges()
		if station.complex_id.to_lower() in ["0", "0.0", "none", "null", "<null>"]:
			station.complex_id = ""
		for raw_route in stop.get("routes", []):
			var route := str(raw_route).strip_edges().to_upper()
			if route.is_empty():
				continue
			if route not in station.routes:
				station.routes.append(route)
			if route not in _routes:
				_routes.append(route)
		_stations.append(station)
		if not station.complex_id.is_empty():
			var link := _interchanges.get(station.complex_id) as Interchange
			if link == null:
				link = Interchange.new()
				_interchanges[station.complex_id] = link
			link.stops += 1
			for route in station.routes:
				if route not in link.routes:
					link.routes.append(route)
	_routes.sort()
	current_index = -1
	_last_line_station = -2
	if is_node_ready():
		_populate_routes()
		_filter()
		_refresh_state()

func set_current_station(index: int) -> void:
	current_index = index if index >= 0 and index < _stations.size() else -1
	if is_node_ready():
		_refresh_state()

func _ready() -> void:
	layer = 13
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dock := VBoxContainer.new()
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.anchor_left = 1.0
	dock.anchor_right = 1.0
	dock.anchor_bottom = 1.0
	dock.offset_left = -401.0
	dock.offset_right = -18.0
	dock.offset_top = 77.0
	dock.offset_bottom = -18.0
	dock.add_theme_constant_override("separation", 6)
	overlay.add_child(dock)
	get_viewport().size_changed.connect(_place_dock.bind(dock))
	_place_dock(dock)

	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _surface(INK, BORDER, 8))
	dock.add_child(header)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	header.add_child(_margin(head, 9))

	var captions := VBoxContainer.new()
	captions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.add_theme_constant_override("separation", 0)
	head.add_child(captions)
	_selected_name = _label("Обзор сети", 17, TEXT)
	_selected_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	captions.add_child(_selected_name)
	_selected_meta = _label("", 12, MUTED)
	_selected_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	captions.add_child(_selected_meta)
	_toggle = _button("Станции · F2")
	_toggle.tooltip_text = "Поиск станций (F2)"
	_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toggle.pressed.connect(_toggle_menu)
	head.add_child(_toggle)

	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _surface(PANEL, BORDER, 8))
	_menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dock.add_child(_menu)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	_menu.add_child(_margin(content, 9))

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	content.add_child(nav)
	var overview := _button("Обзор · Home")
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.pressed.connect(_show_overview)
	nav.add_child(overview)
	_back_to_demo = _button("К линии 1")
	_back_to_demo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_to_demo.pressed.connect(_return_to_line_one)
	_back_to_demo.visible = not _citywide
	nav.add_child(_back_to_demo)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	content.add_child(tabs)
	_stations_tab = _reference_tab("Станции", "StationsTab")
	_stations_tab.pressed.connect(_set_line_page.bind(false))
	tabs.add_child(_stations_tab)
	_lines_tab = _reference_tab("Линии", "LinesTab")
	_lines_tab.pressed.connect(_set_line_page.bind(true))
	tabs.add_child(_lines_tab)
	_station_page = VBoxContainer.new()
	_station_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_page.add_theme_constant_override("separation", 6)
	content.add_child(_station_page)

	_search = LineEdit.new()
	_search.placeholder_text = "Станция или линия"
	_search.tooltip_text = "Пример: 34 St или Times line:Q"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 34.0
	_search.add_theme_font_size_override("font_size", 15)
	var input_style := _surface(Color("#0e151d"), BORDER, 4)
	input_style.content_margin_left = 9.0
	input_style.content_margin_right = 5.0
	_search.add_theme_stylebox_override("normal", input_style)
	_search.text_changed.connect(_query_changed)
	_search.text_submitted.connect(_submit_search)
	_station_page.add_child(_search)

	_route_filter = OptionButton.new()
	_route_filter.tooltip_text = "Показывать только станции выбранной линии"
	_route_filter.custom_minimum_size.y = 32.0
	_route_filter.focus_mode = Control.FOCUS_NONE
	_style_button(_route_filter)
	_route_filter.item_selected.connect(_route_changed)
	_station_page.add_child(_route_filter)

	_result_count = _label("", 12, MUTED)
	_station_page.add_child(_result_count)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.allow_reselect = true
	_list.add_theme_font_size_override("font_size", 14)
	_list.add_theme_color_override("font_color", TEXT)
	_list.add_theme_color_override("font_selected_color", Color.WHITE)
	_list.add_theme_constant_override("v_separation", 8)
	_list.add_theme_stylebox_override("panel", _surface(INK, BORDER, 4))
	_list.add_theme_stylebox_override("selected", _surface(Color("#274941"), ACCENT, 4))
	_list.add_theme_stylebox_override("selected_focus", _surface(Color("#274941"), ACCENT, 4))
	_list.allow_rmb_select = true
	_list.item_clicked.connect(_select_result)
	_list.item_activated.connect(_activate_result)
	_station_page.add_child(_list)

	_complex_label = _label("", 12, MUTED)
	_complex_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_station_page.add_child(_complex_label)
	_load_line_catalog()
	_build_line_page(content)
	_set_line_page(false)
	_menu.hide()
	_populate_routes()
	_filter()
	_refresh_state()

func _exit_tree() -> void:
	if is_instance_valid(_menu) and _menu.visible:
		Input.mouse_mode = _restore_mouse

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match key:
		KEY_F2:
			if not map_open: _toggle_menu()
		KEY_HOME:
			_show_overview()
		KEY_F3:
			_show_overview()
		_:
			return
	get_viewport().set_input_as_handled()

func _place_dock(dock: VBoxContainer) -> void:
	var viewport := get_viewport().get_visible_rect().size
	dock.offset_left = -minf(401.0, viewport.x - 16.0)

func _reference_tab(title: String, node_name: String) -> Button:
	var tab := _button(title)
	tab.name = node_name
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.toggle_mode = true
	tab.add_theme_stylebox_override("pressed", _surface(Color("#303439"), Color("#8a929b"), 4))
	return tab

func _set_line_page(show_line: bool) -> void:
	_station_page.visible = not show_line
	_line_page.visible = show_line
	_stations_tab.set_pressed_no_signal(not show_line)
	_lines_tab.set_pressed_no_signal(show_line)
	if not _menu.visible:
		return
	if show_line:
		_render_line_context()
		_line_picker.grab_focus()
	else:
		_search.grab_focus()

func _load_line_catalog() -> void:
	if not FileAccess.file_exists(LINE_CATALOG):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINE_CATALOG))
	if parsed is Dictionary:
		_line_cards = parsed.get("lines", {})
		_line_aliases = parsed.get("aliases", {})
	if FileAccess.file_exists(JUNCTION_CATALOG):
		var public_junctions: Variant = JSON.parse_string(FileAccess.get_file_as_string(JUNCTION_CATALOG))
		if public_junctions is Dictionary:
			_junctions = public_junctions.get("junctions", [])
			_junction_source = str(public_junctions.get("source", ""))

func _build_line_page(content: VBoxContainer) -> void:
	_line_page = VBoxContainer.new()
	_line_page.name = "LinePage"
	_line_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_line_page.add_theme_constant_override("separation", 5)
	content.add_child(_line_page)
	_current_line_station = _reference_text("", 12, REFERENCE_MUTED)
	_current_line_station.name = "CurrentLineStation"
	_line_page.add_child(_current_line_station)
	_line_badges = HFlowContainer.new()
	_line_badges.name = "StationRouteBadges"
	_line_badges.add_theme_constant_override("h_separation", 5)
	_line_badges.add_theme_constant_override("v_separation", 3)
	_line_page.add_child(_line_badges)
	_line_picker = OptionButton.new()
	_line_picker.name = "LinePicker"
	_line_picker.custom_minimum_size.y = 31.0
	_line_picker.fit_to_longest_item = false
	_line_picker.clip_text = true
	_line_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line_picker.tooltip_text = "Выбрать любую линию в игре"
	_line_picker.item_selected.connect(_choose_line)
	_style_button(_line_picker)
	_line_page.add_child(_line_picker)
	var reader := PanelContainer.new()
	reader.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reader.add_theme_stylebox_override("panel", _surface(REFERENCE_INK, REFERENCE_EDGE, 5))
	_line_page.add_child(reader)
	_line_scroll = ScrollContainer.new()
	_line_scroll.name = "LineReferenceScroll"
	_line_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_line_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reader.add_child(_margin(_line_scroll, 7))
	_line_body = VBoxContainer.new()
	_line_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line_body.add_theme_constant_override("separation", 6)
	_line_scroll.add_child(_line_body)

func _populate_line_picker() -> void:
	_line_picker.clear()
	_line_choices = _routes.duplicate()
	for supplemental: String in ["G", "FS", "H"]:
		if supplemental not in _line_choices and _is_overview_only(supplemental):
			_line_choices.append(supplemental)
	for i in _line_choices.size():
		var route := _line_choices[i]
		var title := str(_line_card(route).get("title", ""))
		var label := _display_route(route) + " · " + title if not title.is_empty() else "Линия " + _display_route(route)
		if _is_overview_only(route):
			label += " · только карта"
		_line_picker.add_item(label, i)
		_line_picker.set_item_metadata(i, route)
	_line_route = _line_route if _line_route in _line_choices else (_line_choices[0] if not _line_choices.is_empty() else "")
	_select_line_picker()

func _display_route(route: String) -> String:
	var fallback := "S" if route in ["GS", "FS", "H"] else route
	return str(_line_card(route).get("public_label", fallback))

func _line_card(route: String) -> Dictionary:
	var known := str(_line_aliases.get(route, route))
	return _line_cards.get(known, {})

func _is_overview_only(route: String) -> bool:
	var game: Dictionary = _line_card(route).get("game", {})
	return bool(game.get("overview_only", false)) and route not in _routes

func _line_color(route: String) -> Color:
	return Color.from_string(str(_line_card(route).get("color", "#676e75")), Color("#676e75"))

func _select_line_picker() -> void:
	_line_picker.select(_line_choices.find(_line_route))

func _choose_line(index: int) -> void:
	if index >= 0 and index < _line_choices.size():
		show_line_details(_line_choices[index])

func show_line_details(route: String) -> void:
	var key := str(_line_aliases.get(route, route))
	if key not in _line_choices:
		return
	_line_route = key
	_select_line_picker()
	_refresh_line_context()

func _refresh_line_context() -> void:
	var station: Station = _stations[current_index] if current_index >= 0 else null
	if _last_line_station != current_index and station != null and not station.routes.is_empty() and _line_route not in station.routes:
		_line_route = station.routes[0]
		_select_line_picker()
	_last_line_station = current_index
	_line_context_dirty = true
	if _line_page.visible and _menu.visible:
		_render_line_context()

func _render_line_context() -> void:
	if not _line_context_dirty:
		return
	_line_context_dirty = false
	var station: Station = _stations[current_index] if current_index >= 0 else null
	_current_line_station.text = "Выбранная станция: " + station.name if station != null else "Выбери линию"
	_clear_children(_line_badges)
	_line_badges.visible = station != null and not station.routes.is_empty()
	if station != null:
		for route in station.routes:
			var badge := _route_badge(route)
			badge.pressed.connect(show_line_details.bind(route))
			_line_badges.add_child(badge)
	_render_line_details(station)

func _route_badge(route: String) -> Button:
	var badge := _button(_display_route(route))
	badge.custom_minimum_size = Vector2(28 if route.length() == 1 or route == "GS" else 34, 24)
	badge.tooltip_text = str(_line_card(route).get("title", "Линия " + _display_route(route)))
	var color := _line_color(route)
	var edge := Color.WHITE if route == _line_route else color.lightened(.18)
	for state: String in ["normal", "hover", "pressed"]:
		var fill := color.lightened(.16) if state == "hover" else color
		var style := _surface(fill,edge,10)
		style.content_margin_left = 6
		style.content_margin_right = 6
		badge.add_theme_stylebox_override(state, style)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		badge.add_theme_color_override(state, Color("#101214") if color.get_luminance() >= .31 else Color.WHITE)
	return badge

func _render_line_details(station: Station) -> void:
	_clear_children(_line_body)
	_line_scroll.scroll_vertical = 0
	if _line_route.is_empty():
		_line_body.add_child(_reference_text("Нет доступных линий", 13, REFERENCE_MUTED))
		return
	var card := _line_card(_line_route)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	top.add_theme_constant_override("separation", 8)
	var emblem := _route_badge(_line_route)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(emblem)
	var title := _reference_text(str(card.get("title", "Линия " + _display_route(_line_route))), 16, Color.WHITE)
	title.name = "LineTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_line_body.add_child(top)
	var overview_only := _is_overview_only(_line_route)
	var service_type := str(card.get("service_type", ""))
	var line_kind := str(SERVICE_TYPES.get(service_type, service_type))
	if overview_only:
		line_kind = line_kind + " · Только карта" if not line_kind.is_empty() else "Только карта"
	if not line_kind.is_empty():
		var kind_label := _reference_text(line_kind, 12, REFERENCE_MUTED)
		kind_label.name = "LineKind"
		_line_body.add_child(kind_label)
	var endpoints := _joined_lines(card.get("real_terminals", []), " · ")
	if not endpoints.is_empty():
		_add_reference_section("КОНЕЧНЫЕ В РЕАЛЬНОСТИ", endpoints)
	var serves_station := station != null and _line_route in station.routes
	if station != null and not overview_only:
		var status := _reference_text("◆  Вы здесь · " + station.name if serves_station else "Эта линия не обслуживает выбранную платформу", 12,
			Color("#f3f3f3") if serves_station else REFERENCE_MUTED)
		status.name = "CurrentRouteStatus"
		_line_body.add_child(status)
	_add_reference_section("РЕАЛЬНЫЙ МАРШРУТ", str(card.get("service_summary_ru", card.get("service_summary", ""))))
	var variants := _joined_lines(card.get("variants", []), "
")
	if not variants.is_empty():
		_add_reference_section("ВАРИАНТЫ", variants)
	if _citywide:
		_add_reference_section("В CITY BELOW",
			"Станции ниже доступны в 3D. Пути и переходы схематические. Расписание игровое.")
		_add_public_junctions()
	else:
		var game: Dictionary = card.get("game", {})
		var game_scope := str(game.get("scope_ru", game.get("scope", "")))
		var differences := _joined_lines(game.get("differences_ru", game.get("differences", [])), "
")
		if not differences.is_empty():
			game_scope = (game_scope + "
" if not game_scope.is_empty() else "") + differences
		_add_reference_section("В CITY BELOW", game_scope)
	var official := str(card.get("official_url", ""))
	if official.begins_with("https://www.mta.info/") or official.begins_with("https://new.mta.info/"):
		var link := LinkButton.new()
		link.text = "Страница маршрута MTA ↗"
		link.uri = official
		link.add_theme_color_override("font_color", Color("#a9d7e3"))
		link.add_theme_color_override("font_hover_color", Color.WHITE)
		link.add_theme_font_size_override("font_size", 12)
		_line_body.add_child(link)
	if overview_only:
		_line_body.add_child(_reference_text("Станции и поездка в 3D недоступны", 12, REFERENCE_MUTED))
		return
	var stations_on_line := 0
	for on_route in _stations:
		if _line_route in on_route.routes:
			stations_on_line += 1
	var stop_heading := "ОСТАНОВКИ В ИГРЕ (%d)" if _citywide else "ОСТАНОВКИ В ИГРЕ · МАНХЭТТЕН (%d)"
	_line_body.add_child(_reference_text(stop_heading % stations_on_line, 11, REFERENCE_MUTED))
	_line_body.add_child(_reference_text("Перечень, не порядок движения", 11, REFERENCE_MUTED))
	for i in _stations.size():
		var stop := _stations[i]
		if _line_route not in stop.routes:
			continue
		var here := i == current_index
		var row := PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if here:
			row.name = "CurrentRouteStop"
		row.add_theme_stylebox_override("panel", _surface(Color("#33383d") if here else Color("#1c1f22"),
			Color("#a6adb6") if here else Color("#303338"), 4))
		var name := _reference_text(("◆  " if here else "") + stop.name, 12, Color.WHITE if here else REFERENCE_MUTED)
		row.add_child(_margin(name, 5))
		_line_body.add_child(row)

func _add_public_junctions() -> void:
	var descriptions := PackedStringArray()
	for entry: Dictionary in _junctions:
		if _line_route in entry.get("routes", []):
			descriptions.append("%s. %s" % [entry.name, entry.summary_ru])
	if descriptions.is_empty():
		return
	_add_reference_section("КАК РАСХОДЯТСЯ ЛИНИИ", "\n".join(descriptions))
	if _junction_source.begins_with("https://future.mta.info/"):
		var link := LinkButton.new()
		link.text = "Отчёт MTA о развилках ↗"
		link.uri = _junction_source
		link.add_theme_color_override("font_color", Color("#a9d7e3"))
		link.add_theme_font_size_override("font_size", 12)
		_line_body.add_child(link)

func _add_reference_section(heading: String, details: String) -> void:
	if details.strip_edges().is_empty():
		return
	_line_body.add_child(_reference_text(heading, 11, REFERENCE_MUTED))
	_line_body.add_child(_reference_text(details, 13, TEXT))

func _reference_text(words: String, size: int, color: Color) -> Label:
	var label := _label(words, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _joined_lines(raw: Variant, separator: String) -> String:
	if not raw is Array and not raw is PackedStringArray:
		return str(raw) if raw is String else ""
	var lines := PackedStringArray()
	for sentence in raw:
		if sentence is String and not sentence.strip_edges().is_empty():
			lines.append(sentence)
	return separator.join(lines)

func _populate_routes() -> void:
	_route_filter.clear()
	_route_ids.clear()
	_route_filter.add_item("Все линии", 0)
	for i in _routes.size():
		var route := _routes[i]
		_route_ids[route] = i + 1
		_route_filter.add_item("Линия " + route, i + 1)
	_route_filter.select(0)
	_populate_line_picker()

func _query_changed(_text: String) -> void:
	_filter()

func _route_changed(_index: int) -> void:
	_filter()

func _filter() -> void:
	var required_route := ""
	var filter_id := _route_filter.get_selected_id()
	if filter_id > 0 and filter_id <= _routes.size():
		required_route = _routes[filter_id - 1]
	var terms := _search.text.strip_edges().to_lower().split(" ", false)
	var name_terms: Array[String] = []
	var route_terms: Array[String] = []
	for term in terms:
		if term.begins_with("line:") or term.begins_with("route:") or term.begins_with("линия:"):
			var route := term.get_slice(":", 1).to_upper()
			if not route.is_empty():
				route_terms.append(route)
		elif terms.size() == 1 and term.to_upper() in _routes:
			route_terms.append(term.to_upper())
		else:
			var word := _normalize(term)
			if not word.is_empty():
				name_terms.append(word)

	_list.clear()
	_visible_indices.clear()
	for index in _stations.size():
		var station := _stations[index]
		if not required_route.is_empty() and required_route not in station.routes:
			continue
		if not route_terms.all(func(route: String) -> bool: return route in station.routes):
			continue
		if not name_terms.all(func(word: String) -> bool: return station.search_name.contains(word)):
			continue
		var route_text := "   ·   " + " ".join(station.routes) if not station.routes.is_empty() else ""
		var row := _list.add_item(station.name + route_text)
		_list.set_item_tooltip(row, station.name + route_text)
		_visible_indices.append(index)
	_result_count.text = "Ничего не найдено" if _visible_indices.is_empty() else "Станции: %d / %d" % [_visible_indices.size(), _stations.size()]
	if _citywide and not _visible_indices.is_empty(): _result_count.text += "    ·    ЛКМ: показать на карте"
	_highlight_row()

func _refresh_state() -> void:
	if current_index < 0:
		_selected_name.text = "Обзор сети"
		_selected_meta.text = "Манхэттен   ·   %d станций" % _stations.size()
		_complex_label.text = ""
	else:
		var station := _stations[current_index]
		_selected_name.text = station.name
		_selected_meta.text = "Линии: " + ", ".join(station.routes) if not station.routes.is_empty() else "Манхэттен"
		_complex_label.text = ""
		if _interchanges.has(station.complex_id):
			var complex := _interchanges[station.complex_id]
			var connections: Array[String] = []
			for route in complex.routes:
				if route not in station.routes:
					connections.append(route)
			if complex.stops > 1 and not connections.is_empty():
				_complex_label.text = "Пересадки: " + ", ".join(connections)
	_complex_label.visible = not _complex_label.text.is_empty()
	_refresh_line_context()
	_highlight_row()

func _highlight_row() -> void:
	var row := _visible_indices.find(current_index)
	_list.deselect_all()
	if row >= 0:
		_list.select(row)
		if _menu.visible:
			_scroll_selected.call_deferred()

func _scroll_selected() -> void:
	if _menu.visible and _list.is_anything_selected():
		_list.ensure_current_is_visible()

func _select_result(row: int, _at: Vector2, mouse_button: int) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		_choose_row(row)

func _activate_result(row: int) -> void:
	if _list.has_focus() and Input.is_action_pressed("ui_accept"):
		_choose_row(row)

func _submit_search(_text: String) -> void:
	if not _visible_indices.is_empty():
		_choose_row(0)

func _choose_row(row: int) -> void:
	if row < 0 or row >= _visible_indices.size():
		return
	var selected := _visible_indices[row]
	if _citywide:
		if _on_select.is_valid(): _on_select.call(selected)
		return
	set_current_station(selected)
	if _on_select.is_valid(): _on_select.call(current_index)

func _toggle_menu() -> void:
	if not is_instance_valid(_menu):
		return
	if _menu.visible:
		_close_menu()
		return
	_restore_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.show()
	_toggle.text = "Свернуть · F2"
	if _line_page.visible:
		_render_line_context()
		_line_picker.grab_focus()
	else:
		_search.grab_focus()
	_highlight_row()

func _close_menu() -> void:
	if not is_instance_valid(_menu) or not _menu.visible:
		return
	_search.release_focus()
	_line_picker.release_focus()
	_line_picker.get_popup().hide()
	_route_filter.get_popup().hide()
	_menu.hide()
	_toggle.text = "Станции · F2"
	Input.mouse_mode = _restore_mouse

func saved_mouse_mode() -> int:
	return _restore_mouse

func has_open_panel() -> bool:
	return is_instance_valid(_menu) and _menu.visible

func close_station_panel() -> void:
	_close_menu()

func _show_overview() -> void:
	_close_menu()
	if _on_overview.is_valid():
		_on_overview.call()

func _return_to_line_one() -> void:
	if _citywide: return
	_close_menu()
	if _on_return.is_valid():
		_on_return.call()

func _normalize(text: String) -> String:
	var lower := text.to_lower()
	for mark in ["–", "—", "-", "/", ".", ",", "(", ")"]:
		lower = lower.replace(mark, " ")
	return " ".join(lower.split(" ", false))

func _label(words: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 31.0
	_style_button(button)
	return button

func _style_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 13)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, TEXT)
	var normal := _surface(CONTROL, BORDER, 4)
	var hover := _surface(Color("#30414b"), Color("#607284"), 4)
	for style in [normal, hover]:
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)

func _margin(content: Control, amount: int) -> MarginContainer:
	var margin := MarginContainer.new()
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, amount)
	margin.add_child(content)
	return margin

func _surface(fill: Color, outline: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style
