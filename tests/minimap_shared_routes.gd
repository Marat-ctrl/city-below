extends SceneTree

const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const FIXTURE := Vector2(40.7096, -74.0087)
const BLUE := Color("#0062cf")
const RED := Color("#d82233")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ", label)


func ribbon_at_y(ribbons: Array, target: float) -> Dictionary:
    var crossings := {}
    for ribbon in ribbons:
        for i in range(1, ribbon.points.size()):
            var a: Vector2 = ribbon.points[i - 1]
            var b: Vector2 = ribbon.points[i]
            if target < minf(a.y, b.y) or target > maxf(a.y, b.y) or is_equal_approx(a.y, b.y):
                continue
            crossings[ribbon.route] = lerpf(a.x, b.x, (target - a.y) / (b.y - a.y))
            break
    return crossings


func run() -> void:
    root.size = Vector2i(1280, 720)
    var map := BoroughMap.new()
    var south := FIXTURE + Vector2(-0.0025, 0)
    var north := FIXTURE + Vector2(0.0025, 0)
    var east_south := south + Vector2(0, 0.00005)
    var east_north := north + Vector2(0, 0.00005)
    map.setup([
        {"id":"C", "color":BLUE.to_html(), "paths":[[north, FIXTURE, south]]},
        {"id":"2", "color":RED.to_html(), "paths":[[east_south, east_north]]},
        {"id":"A", "color":BLUE.to_html(), "paths":[[south, north]]},
        {"id":"N", "color":"#f6bc26", "paths":[[
            FIXTURE + Vector2(0, -0.003), FIXTURE + Vector2(0, 0.003)
        ]]},
    ], [], func() -> Vector2: return FIXTURE)
    root.add_child(map)
    await process_frame
    var chart = map.get_node("Minimap").chart
    var ink: Node2D = chart.ink
    var center: Vector2 = chart.map_center
    var ribbons: Array = ink.get("ribbons") if "ribbons" in ink else []
    var crossings := ribbon_at_y(ribbons, center.y + .091)
    expect(crossings.size() == 3, "all three overlapping services retain distinct keyed strokes")
    if crossings.size() == 3:
        expect(crossings["2"] + .006 < crossings.A and crossings.A + .006 < crossings.C,
            "stable order and spacing for reversed and differently sampled same-color paths")
    var junction := ribbon_at_y(ribbons, center.y + .004)
    expect(junction.size() == 3 and absf(float(junction.get("A", 0.0)) - float(crossings.get("A", 0.0))) < .002,
        "an intersecting route does not join the parallel bundle")
    expect("route_keys" in chart, "minimap renders service IDs, not color alone")
    if "route_keys" in chart:
        var keys: Control = chart.route_keys
        var labels: Array = keys.visible_keys()
        var ids := []
        for label in labels:
            ids.append(label.route)
        expect(ids.has("A") and ids.has("C") and ids.has("2") and ids.has("N"),
            "both same-color services and the separate crossing have readable route keys")
        chart.set_heading(PI * .5)
        var rotated: Array = keys.visible_keys()
        expect(is_equal_approx(ink.rotation, PI * .5) and is_zero_approx(keys.rotation),
            "routes rotate with heading and letters remain upright")
        expect(rotated.size() == labels.size(), "heading does not hide shared services")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var frame := root.get_texture().get_image()
        if "--screens" in OS.get_cmdline_user_args(): frame.save_png("res://minimap-shared.png")
    map.queue_free()
    await process_frame
    print("%d checks, %d failures." % [checks, failures])
    quit(failures)
