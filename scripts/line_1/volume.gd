extends PanelContainer
signal adjusted(percent: int)
signal toggle_requested

const Glass := preload("res://scripts/ui/city_glass_theme.gd")
var slider := HSlider.new()
var readout := Label.new()
var toggle := Button.new()

func _ready() -> void:
    name = "MapVolume"
    mouse_filter = Control.MOUSE_FILTER_STOP
    theme = Glass.shared()
    add_theme_stylebox_override("panel",Glass.pane(Glass.NESTED,Glass.EDGE,9,Vector2(8,1)))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 6)
    add_child(row)
    toggle.focus_mode = Control.FOCUS_NONE
    toggle.flat = true
    toggle.text = "Звук"
    toggle.tooltip_text = "Выключить или включить звук (Shift + M)"
    toggle.add_theme_color_override("font_color",Glass.ACCENT)
    toggle.pressed.connect(func(): toggle_requested.emit())
    row.add_child(toggle)
    readout.add_theme_color_override("font_color",Glass.TEXT)
    slider.name = "Level"
    slider.focus_mode = Control.FOCUS_NONE
    slider.min_value = 0
    slider.max_value = 100
    slider.step = 1
    slider.custom_minimum_size = Vector2(120,20)
    slider.set_meta("min_width_dp",120)
    slider.tooltip_text = "Громкость игры"
    readout.custom_minimum_size.x = 40
    readout.set_meta("min_width_dp",40)
    readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    for part in ["slider","grabber_area","grabber_area_highlight"]:
        var line := StyleBoxFlat.new()
        line.set_corner_radius_all(3)
        line.content_margin_top = 3
        line.content_margin_bottom = 3
        line.bg_color = Glass.LINE if part=="slider" else Glass.ACCENT
        slider.add_theme_stylebox_override(part,line)
    slider.value_changed.connect(func(value): adjusted.emit(roundi(value)))
    row.add_child(slider)
    row.add_child(readout)

func display(percent: int, muted: bool) -> void:
    slider.set_value_no_signal(0 if muted else percent)
    readout.text = "Выкл." if muted else "%d%%" % percent
