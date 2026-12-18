extends SceneTree

const Selector := preload("res://scripts/manhattan/network_selector.gd")

var choices: Array[int] = []
var warp_requests: Array[int] = []

func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var menu := Selector.new()
    root.add_child(menu)
    menu.setup([{"id":"139","name":"Rector St","routes":["1"]},
        {"id":"138","name":"WTC Cortlandt","routes":["1"]}],choices.append,Callable(),Callable(),true)
    if menu.has_signal("inspect_station"):
        menu.connect("inspect_station",warp_requests.append)
    menu._select_result(1,Vector2.ZERO,MOUSE_BUTTON_RIGHT)
    var right_safe := warp_requests.is_empty()
    menu._select_result(1,Vector2.ZERO,MOUSE_BUTTON_LEFT)
    var left_wayfinding := choices == [1] and menu.current_index == -1
    print("Station picker: right click cannot warp: ",right_safe,
        "; left click focuses map only: ",left_wayfinding)
    quit(0 if right_safe and left_wayfinding else 1)
