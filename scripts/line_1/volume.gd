extends PanelContainer
## Child of the HUD so H also hides the mixer. The panel consumes mouse clicks,
## keeping the game from recapturing the pointer during a drag.
signal adjusted(percent: int)
signal toggle_requested
var slider := HSlider.new()
var readout := Label.new()
var toggle := Button.new()

func _ready() -> void:
    name = "Volume"
    mouse_filter = Control.MOUSE_FILTER_STOP
    var style := StyleBoxFlat.new()
    style.bg_color = Color(.035,.05,.066,.93)
    style.set_corner_radius_all(10)
    style.set_content_margin_all(15)
    add_theme_stylebox_override("panel",style)
    var column := VBoxContainer.new()
    add_child(column)
    var row := HBoxContainer.new()
    column.add_child(row)
    toggle.focus_mode = Control.FOCUS_NONE
    toggle.flat = true
    toggle.text = "⇧M"
    toggle.tooltip_text = "Выключить или включить звук (Shift + M)"
    toggle.add_theme_color_override("font_color",Color("95eabb"))
    toggle.pressed.connect(func(): toggle_requested.emit())
    row.add_child(toggle)
    var caption := Label.new()
    caption.text = "Громкость"
    caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(caption)
    readout.add_theme_color_override("font_color",Color("c7d7e5"))
    row.add_child(readout)
    slider.name = "Level"
    slider.focus_mode = Control.FOCUS_NONE
    slider.min_value = 0
    slider.max_value = 100
    slider.step = 1
    slider.custom_minimum_size = Vector2(220,20)
    for part in ["slider","grabber_area","grabber_area_highlight"]:
        var line := StyleBoxFlat.new()
        line.set_corner_radius_all(3)
        line.content_margin_top = 3
        line.content_margin_bottom = 3
        line.bg_color = Color("495663") if part=="slider" else Color("94e8b3")
        slider.add_theme_stylebox_override(part,line)
    slider.value_changed.connect(func(value): adjusted.emit(roundi(value)))
    column.add_child(slider)
    set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_MINSIZE,25)

func display(percent: int, muted: bool) -> void:
    slider.set_value_no_signal(0 if muted else percent)
    readout.text = "Выкл." if muted else "%d%%" % percent

func _process(_delta: float) -> void:
    visible = Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED
