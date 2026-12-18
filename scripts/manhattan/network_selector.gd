extends CanvasLayer

const INK := Color("#12181f")
const PANEL := Color("#171f28")
const CONTROL := Color("#202a35")
const BORDER := Color("#344452")
const TEXT := Color("#eef4fa")
const MUTED := Color("#a9b9c9")
const ACCENT := Color("#299886")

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
var _selected_name: Label
var _selected_meta: Label
var _complex_label: Label
var _toggle: Button
var _menu: PanelContainer
var _search: LineEdit
var _route_filter: OptionButton
var _list: ItemList
var _result_count: Label
var _restore_mouse := Input.MOUSE_MODE_VISIBLE

func setup(stops: Array, on_select: Callable, on_overview: Callable, on_return: Callable) -> void:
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
    var back := _button("Линия 1 · F3")
    back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    back.pressed.connect(_return_to_line_one)
    nav.add_child(back)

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
    content.add_child(_search)

    _route_filter = OptionButton.new()
    _route_filter.tooltip_text = "Показывать только станции выбранной линии"
    _route_filter.custom_minimum_size.y = 32.0
    _route_filter.focus_mode = Control.FOCUS_NONE
    _style_button(_route_filter)
    _route_filter.item_selected.connect(_route_changed)
    content.add_child(_route_filter)

    _result_count = _label("", 12, MUTED)
    content.add_child(_result_count)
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
    _list.item_clicked.connect(_select_result)
    _list.item_activated.connect(_activate_result)
    content.add_child(_list)

    _complex_label = _label("", 12, MUTED)
    _complex_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(_complex_label)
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
            _toggle_menu()
        KEY_HOME:
            _show_overview()
        KEY_F3:
            _return_to_line_one()
        _:
            return
    get_viewport().set_input_as_handled()

func _populate_routes() -> void:
    _route_filter.clear()
    _route_ids.clear()
    _route_filter.add_item("Все линии", 0)
    for i in _routes.size():
        var route := _routes[i]
        _route_ids[route] = i + 1
        _route_filter.add_item("Линия " + route, i + 1)
    _route_filter.select(0)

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
    set_current_station(_visible_indices[row])
    if _on_select.is_valid():
        _on_select.call(current_index)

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
    _search.grab_focus()
    _highlight_row()

func _close_menu() -> void:
    if not is_instance_valid(_menu) or not _menu.visible:
        return
    _search.release_focus()
    _menu.hide()
    _toggle.text = "Станции · F2"
    Input.mouse_mode = _restore_mouse

func _show_overview() -> void:
    set_current_station(-1)
    if _on_overview.is_valid():
        _on_overview.call()

func _return_to_line_one() -> void:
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
