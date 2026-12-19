extends SceneTree

const Selector := preload("res://scripts/manhattan/network_selector.gd")

func _initialize() -> void: run.call_deferred()

func run() -> void:
    var selector := Selector.new()
    root.add_child(selector)
    selector.setup([{"id":"R30","name":"DeKalb Av","routes":["B","D","N","Q","R"]},
        {"id":"R36","name":"36 St","routes":["D","N","R"]},
        {"id":"G22","name":"Court Sq","routes":["G"]}], Callable(), Callable(), Callable(), true)
    selector._toggle_menu()
    selector._set_line_page(true)
    selector.show_line_details("D")
    var failures := 0
    var names := PackedStringArray()
    for node in selector._line_body.get_children():
        if node is Label or node is LinkButton: names.append(node.text)
    var visible := "\n".join(names)
    if not visible.contains("DeKalb Av") or not visible.contains("Coney Island") or not visible.contains("ОСТАНОВКИ В ИГРЕ (2)"):
        print("FAIL public junctions in city D route", visible)
        failures += 1
    if visible.contains("No full out-of-borough") or visible.contains("ОСТАНОВКИ В ИГРЕ · МАНХЭТТЕН"):
        print("FAIL city keeps stale Manhattan-only scope")
        failures += 1
    if visible.contains("Nostrand Junction"):
        print("FAIL unrelated junctions not filtered")
        failures += 1
    if selector._is_overview_only("G"):
        print("FAIL G has a city model but was called map-only")
        failures += 1
    selector.queue_free()
    await process_frame
    print("City junctions in route menu: ", failures, " failures")
    quit(failures)
