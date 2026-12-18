extends Control
## Compact station sign and context-sensitive driving hints. H hides both.
const Train := preload("res://scripts/line_1/r62a.gd")
const INK := Color(0.035, 0.05, 0.066, 0.93)
const LIGHT := Color(0.8, 0.85, 0.89)
const GREEN := Color(0.56, 0.91, 0.7)
var train: Train
var muted := false
var location := ""
var on_foot := ""
var door_action := ""
var route_walk := false
var city_flight := false
var _state := ""
var _font: Font
var _panel := StyleBoxFlat.new()
var _keycap := StyleBoxFlat.new()

func _ready() -> void:
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _font = get_theme_default_font()
    _panel.bg_color = INK
    _panel.set_corner_radius_all(8)
    _keycap.bg_color = Color(0.21, 0.24, 0.27)
    _keycap.set_corner_radius_all(4)

func _process(_delta: float) -> void:
    var next := str(location, on_foot, door_action, route_walk, city_flight, muted, Input.mouse_mode, train.speed == 0, train.active, train.direction, train.view, train.focus_car,
        roundi(train.remaining()), roundi(train.speed*3.6), train.doors_open,
        train.door_amount == 0, train.door_amount == 1, train.at_station())
    if next != _state:
        _state = next
        queue_redraw()

func _text(pos: Vector2, label: String, px: int, color := Color.WHITE) -> void:
    draw_string(_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _draw() -> void:
    if not is_instance_valid(train): return
    var scale_factor := clampf(size.x / 1280.0, 0.68, 1.35)
    var canvas := size / scale_factor
    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
    var driving := train.active
    var docked := train.at_station()
    var destination := "Rector St" if train.direction == 1 else "South Ferry"
    var station := "South Ferry" if train.progress == train.departure else "Rector St"
    var title := station if docked else destination
    var detail := "До станции  ·  %d м" % ceili(train.remaining())
    if docked:
        if train.remaining() == 0:
            detail = "Прибытие"
        else:
            detail = "До %s  ·  %d м" % [destination, roundi(train.remaining())]
    if not driving and not location.is_empty():
        title = location
        detail = on_foot
    var width: float = 314.0 if driving else maxf(237, 93 + _width(title)*1.5 + 15)
    draw_style_box(_panel, Rect2(20, 20, width, 72))
    draw_circle(Vector2(56, 56), 22, Color("e5322d"), true, -1, true)
    _text(Vector2(47.5, 66), "1", 27)
    _text(Vector2(93, 51), title, 21)
    _text(Vector2(94, 74), detail, 13, LIGHT)
    if driving:
        draw_line(Vector2(247, 34), Vector2(247, 78), Color(1,1,1,0.23))
        draw_string(_font, Vector2(251,56), str(roundi(train.speed*3.6)), HORIZONTAL_ALIGNMENT_CENTER, 77, 25)
        _text(Vector2(273, 75), "км/ч", 13, LIGHT)
    var keys: Array = [] if route_walk else [["T", "За пульт R62A"]]
    if driving:
        keys = [["W", "Тяга"], ["S", "Тормоз"]]
        if train.remaining() == 0:
            keys = [["R", "В обратную сторону"]]
        if docked:
            keys.append(["E", "Закрыть двери" if train.doors_open else "Открыть двери"])
        if train.speed == 0:
            keys.append(["F", "Выйти из кабины"])
        keys.append(["V", "Вид"])
        keys.append(["C", "Вагон"])
        if docked:
            keys.append(["T", "На платформу"])
    elif not docked and not route_walk:
        keys = [["T", "Перехватить управление" if train.autonomous_enabled else "Продолжить поездку"]]
    if city_flight:
        keys = [["WASD", "Полёт"], ["Q/E", "Высота"], ["⇧F", "Назад"], ["M", "Карта"]]
    elif not driving:
        if not door_action.is_empty():
            keys.append(["E", door_action])
        keys.append(["WASD", "Идти"])
        keys.append(["F3", "Манхэттен"])
        keys.append(["F4", "Весь город"])
        keys.append(["M", "Карта"])
    if muted:
        keys.append(["⇧M","Включить звук"])
    elif Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        keys.append(["Esc","Громкость"])
    var length := 12.0
    for pair in keys:
        length += _key_width(pair[0]) + _width(pair[1]) + 29
    var x := floorf((canvas.x-length)/2)
    var y := canvas.y - 68.0
    draw_style_box(_panel, Rect2(x,y,length,48))
    x += 16.0
    for pair in keys:
        var w := _key_width(pair[0])
        draw_style_box(_keycap, Rect2(x,y+11,w,26))
        draw_string(_font, Vector2(x,y+29), pair[0], HORIZONTAL_ALIGNMENT_CENTER, w, 14)
        _text(Vector2(x+w+8, y+29), pair[1], 14)
        x += w + _width(pair[1]) + 29
    if driving and train.door_amount > 0:
        var status := "Двери открыты" if train.door_amount == 1 else ("Открытие дверей" if train.doors_open else "Закрытие дверей")
        draw_style_box(_panel, Rect2(20, 99, _width(status)+32, 34))
        _text(Vector2(36,121), status, 14, GREEN)

func _key_width(label: String) -> float:
    return maxf(26, _width(label)+14)

func _width(label: String) -> float:
    return ceilf(_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
