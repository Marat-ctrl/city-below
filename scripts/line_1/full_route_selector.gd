extends CanvasLayer

const INK := Color("#12181f")
const PANEL := Color("#171f28")
const BORDER := Color("#344452")
const TEXT := Color("#eef4fa")
const MUTED := Color("#a9b9c9")
const ROUTE_RED := Color("#ee352e")

var current_index := -1
var _names: Array[String] = []
var _on_select: Callable
var _rows: Array[Button] = []
var _dock: VBoxContainer
var _route_name: Label
var _position_label: Label
var _toggle: Button
var _list_panel: PanelContainer
var _scroll: ScrollContainer
var _station_list: VBoxContainer
var _restore_mouse := Input.MOUSE_MODE_VISIBLE

func setup(stops: Array, on_select: Callable, start_index := 2) -> void:
    _names.clear()
    for stop: Dictionary in stops:
        _names.append(str(stop.get("name", "")))
    _on_select = on_select
    current_index = clampi(start_index, 0, _names.size() - 1) if not _names.is_empty() else -1
    if is_node_ready():
        _populate()

func set_current_station(index: int) -> void:
    if _names.is_empty():
        current_index = -1
    else:
        current_index = clampi(index, 0, _names.size() - 1)
    if is_node_ready():
        _refresh()

func _ready() -> void:
    layer = 12
    var overlay := Control.new()
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    _dock = VBoxContainer.new()
    _dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _dock.anchor_left = 1.0
    _dock.anchor_right = 1.0
    _dock.anchor_bottom = 1.0
    _dock.offset_left = -361.0
    _dock.offset_right = -18.0
    _dock.offset_top = 106.0
    _dock.offset_bottom = -18.0
    _dock.add_theme_constant_override("separation", 6)
    overlay.add_child(_dock)

    var header := PanelContainer.new()
    header.add_theme_stylebox_override("panel", _surface(INK, BORDER, 8))
    _dock.add_child(header)
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation", 10)
    header.add_child(_margin(head, 9))

    var badge := PanelContainer.new()
    badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    badge.custom_minimum_size = Vector2(30, 30)
    badge.add_theme_stylebox_override("panel", _surface(ROUTE_RED, ROUTE_RED, 15, 0))
    head.add_child(badge)
    var one := _label("1", 19, Color.WHITE)
    one.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    one.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    badge.add_child(one)

    var captions := VBoxContainer.new()
    captions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    captions.add_theme_constant_override("separation", 0)
    head.add_child(captions)
    _route_name = _label("Линия 1", 17, TEXT)
    _route_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    captions.add_child(_route_name)
    _position_label = _label("", 12, MUTED)
    _position_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    captions.add_child(_position_label)

    _toggle = _button("Станции · F2")
    _toggle.tooltip_text = "Открыть список станций (F2)"
    _toggle.custom_minimum_size = Vector2(92, 32)
    _toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _toggle.pressed.connect(_toggle_list)
    head.add_child(_toggle)

    _list_panel = PanelContainer.new()
    _list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _list_panel.add_theme_stylebox_override("panel", _surface(PANEL, BORDER, 8))
    _dock.add_child(_list_panel)

    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 7)
    _list_panel.add_child(_margin(list, 8))
    var direction := _label("ЮЖНЫЙ ТЕРМИНАЛ → СЕВЕРНЫЙ", 12, MUTED)
    list.add_child(direction)
    _scroll = ScrollContainer.new()
    _scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    list.add_child(_scroll)
    _station_list = VBoxContainer.new()
    _station_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _station_list.add_theme_constant_override("separation", 2)
    _scroll.add_child(_station_list)
    list.add_child(_label("↑ на север    ↓ на юг    F2: свернуть", 12, MUTED))
    _list_panel.hide()
    _populate()

func _exit_tree() -> void:
    if is_instance_valid(_list_panel) and _list_panel.visible:
        Input.mouse_mode = _restore_mouse

var map_open := false

func _input(event: InputEvent) -> void:
    if map_open: return
    if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
        return
    var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
    match key:
        KEY_F2:
            _toggle_list()
        KEY_UP:
            if not _list_panel.visible:
                return
            _step(1)
        KEY_DOWN:
            if not _list_panel.visible:
                return
            _step(-1)
        _:
            return
    get_viewport().set_input_as_handled()

func _populate() -> void:
    for row in _rows:
        _station_list.remove_child(row)
        row.queue_free()
    _rows.clear()
    for i in _names.size():
        var row := _button("%02d   %s" % [i + 1, _names[i]])
        row.name = "Stop_%02d" % (i + 1)
        row.tooltip_text = _names[i]
        row.alignment = HORIZONTAL_ALIGNMENT_LEFT
        row.custom_minimum_size = Vector2(0, 29)
        row.clip_text = true
        row.toggle_mode = true
        row.pressed.connect(_choose.bind(i))
        _station_list.add_child(row)
        _rows.append(row)
    _toggle.disabled = _rows.is_empty()
    if _rows.is_empty() and _list_panel.visible:
        _toggle_list()
    _refresh()

func _refresh() -> void:
    for i in _rows.size():
        _rows[i].set_pressed_no_signal(i == current_index)
    if current_index < 0:
        _route_name.text = "Линия 1"
        _position_label.text = "Нет станций"
        return
    _route_name.text = _names[current_index]
    _position_label.text = "Линия 1 · Local   ·   %d из %d" % [current_index + 1, _names.size()]
    if _list_panel.visible:
        _scroll_to_active.call_deferred()

func _scroll_to_active() -> void:
    if _list_panel.visible and current_index >= 0 and current_index < _rows.size():
        _scroll.ensure_control_visible(_rows[current_index])

func has_open_list() -> bool:
    return is_instance_valid(_list_panel) and _list_panel.visible

func saved_mouse_mode() -> int:
    return _restore_mouse

func close_list() -> void:
    if has_open_list(): _toggle_list()

func _toggle_list() -> void:
    if not is_instance_valid(_list_panel):
        return
    if _list_panel.visible:
        _list_panel.hide()
        _toggle.text = "Станции · F2"
        _toggle.tooltip_text = "Открыть список станций (F2)"
        Input.mouse_mode = _restore_mouse
    elif not _rows.is_empty():
        _restore_mouse = Input.mouse_mode
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        _list_panel.show()
        _toggle.text = "Свернуть"
        _toggle.tooltip_text = "Свернуть список станций (F2)"
        _refresh()

func _step(by: int) -> void:
    if current_index < 0:
        return
    var next := clampi(current_index + by, 0, _names.size() - 1)
    if next != current_index:
        _choose(next)

func _choose(index: int) -> void:
    set_current_station(index)
    if _on_select.is_valid():
        _on_select.call(current_index)

func _label(words: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = words
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return label

func _margin(content: Control, amount: int) -> MarginContainer:
    var margin := MarginContainer.new()
    for edge in ["left", "top", "right", "bottom"]:
        margin.add_theme_constant_override("margin_" + edge, amount)
    margin.add_child(content)
    return margin

func _surface(fill: Color, outline: Color, radius: int, width := 1) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = outline
    style.set_border_width_all(width)
    style.set_corner_radius_all(radius)
    return style

func _button(words: String) -> Button:
    var button := Button.new()
    button.text = words
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.add_theme_font_size_override("font_size", 13)
    for state in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(state, TEXT)
    var normal := _surface(Color("#202a35"), BORDER, 4)
    var hover := _surface(Color("#2e3c49"), Color("#607284"), 4)
    var active := _surface(Color("#60302e"), ROUTE_RED, 4)
    for style in [normal, hover, active]:
        style.content_margin_left = 8.0
        style.content_margin_right = 8.0
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", active)
    button.add_theme_stylebox_override("hover_pressed", active)
    return button
