extends SceneTree

const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const FIXTURE := Vector2(40.7096,-74.0087)
const BLUE := "#0062cf"

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        printerr(label)


func run() -> void:
    root.size = Vector2i(1280,720)
    var map := BoroughMap.new()
    var south := FIXTURE+Vector2(-.046,0)
    var north := FIXTURE+Vector2(.046,0)
    map.setup([
        {"id":"C","color":BLUE,"paths":[[north,FIXTURE,south]]},
        {"id":"A","color":BLUE,"paths":[[south,north]]},
        {"id":"N","color":"#f6bc26","paths":[[FIXTURE+Vector2(0,-.091),
              FIXTURE+Vector2(0,.091)]]},
    ],[],func() -> Vector2: return FIXTURE)
    root.add_child(map)
    await process_frame
    map.set_open(true)
    await process_frame
    var surface: Control = map._surface
    expect(surface.has_method("visible_route_strokes"),"large map exposes parallel route strokes")
    if surface.has_method("visible_route_strokes"):
        var center: Vector2 = surface.project(surface.geo_to_map(FIXTURE))
        var anchor: Vector2 = surface.geo_to_map(FIXTURE)
        verify_geometry(surface,center,anchor,"city overview")
        var cursor := surface.size*Vector2(.43,.58)
        var fixed: Vector2 = surface.unproject(cursor)
        surface.zoom_at(cursor,4.0)
        expect(surface.unproject(cursor).distance_to(fixed) < .00001,"zoom stays anchored to cursor")
        center = surface.project(surface.geo_to_map(FIXTURE))
        verify_geometry(surface,center,anchor,"street zoom")
        expect(is_zero_approx(surface.rotation),"large map stays north-up")
        expect(surface.route_badges.get_index() > surface.train_markers.get_index(),
            "moving train diamonds do not paint over route names")
        expect(surface.route_badges.get_index() < surface.position_dot.get_index(),
            "route text never hides the player")
    map.free()
    print("Large map shared routes: %d checks, %d failures." % [checks,failures])
    quit(failures)


func verify_geometry(surface: Control, center: Vector2, anchor: Vector2, scope: String) -> void:
    var strokes: Array = surface.visible_route_strokes()
    var positions := {}
    for stroke: Dictionary in strokes:
        for i in range(1,stroke.points.size()):
            var a: Vector2 = stroke.points[i-1]
            var b: Vector2 = stroke.points[i]
            var target := center.y+22.0
            if minf(a.y,b.y) > target or maxf(a.y,b.y) < target or is_equal_approx(a.y,b.y):
                continue
            positions[stroke.route] = lerpf(a.x,b.x,inverse_lerp(a.y,b.y,target))
            break
    expect(positions.has("A") and positions.has("C"),scope+": equal colors retain separate strokes")
    if positions.has("A") and positions.has("C"):
        expect(float(positions.C)-float(positions.A) > 3.9*surface.ui_scale,
            scope+": route separation is visible in pixels")
        expect(absf((float(positions.A)+float(positions.C))*.5-center.x) < .15,
            scope+": pair remains centered over physical map alignment")
    var north: Vector2 = surface.project(anchor+Vector2.UP*.02)
    expect(north.y < center.y and is_equal_approx(north.x,center.x),scope+": north maps straight up")
    var labels: Array = surface.visible_route_labels(strokes)
    var by_route := {}
    for label in labels:
        by_route[label.route] = label
    expect(by_route.has("A") and by_route.has("C") and by_route.has("N"),
        scope+": equal colors and crossing use independent upright names")
    if by_route.has("A") and by_route.has("C"):
        var a: Rect2 = by_route.A.box
        var c: Rect2 = by_route.C.box
        expect(not a.intersects(c),scope+": equal-color badge boxes do not overlap")
