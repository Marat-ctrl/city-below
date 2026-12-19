extends SceneTree

const BoroughMap := preload("res://scripts/manhattan/borough_map.gd")
const SITE := Vector2(40.7096, -74.0087)
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(detail)


func _badge(rows: Array, route: String) -> Vector2:
	for row: Dictionary in rows:
		if row.route == route:
			return row.box.get_center()
	return Vector2.INF


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var map := BoroughMap.new()
	map.setup([
		{"id":"F","color":"#f48022","paths":[[SITE + Vector2(-0.027,0), SITE + Vector2(0.027,0)]]},
		{"id":"FX","color":"#f48022","paths":[[SITE + Vector2(-0.027,.00006), SITE + Vector2(0.027,.00006)]]},
		{"id":"B","color":"#f48022","paths":[[SITE + Vector2(-0.027,.002), SITE + Vector2(.027,.002)]]},
	], [], func() -> Vector2: return SITE)
	root.add_child(map)
	await process_frame
	map.set_open(true)
	await process_frame
	var surface: Control = map._surface
	var large_origin: Vector2 = surface.map_center
	var base: Vector2 = surface.project(Vector2.ZERO)
	var large_start := _badge(surface.visible_route_labels(surface.visible_route_strokes()), "FX")
	_check(large_start.is_finite(), "FX starts visible on the main map")
	for step: int in [12, 24, 36, 48, -12, -24]:
		surface.map_center = large_origin
		surface.map_center = surface.unproject(surface.size * .5 + Vector2(0,step))
		var moved: Vector2 = surface.project(Vector2.ZERO) - base
		var point := _badge(surface.visible_route_labels(surface.visible_route_strokes()), "FX")
		_check(point.is_finite() and point.distance_to(large_start+moved) < .20,
			"FX jumps relative to the main map, pan %d: %s vs %s" % [step, point, large_start+moved])

	surface.map_center = large_origin
	var branch_start := _badge(surface.visible_route_labels(surface.visible_route_strokes()), "B")
	var branch_anchor: Vector2 = surface.unproject(branch_start)
	surface.zoom_at(surface.size * Vector2(.51,.48), 1.18)
	var branch_zoom := _badge(surface.visible_route_labels(surface.visible_route_strokes()), "B")
	_check(branch_zoom.is_finite() and branch_zoom.distance_to(surface.project(branch_anchor)) < .20,
		"B retains its world anchor when zooming")
	var zoom_center: Vector2 = surface.map_center
	surface.map_center += Vector2(999, 999)
	_check(surface.visible_route_labels(surface.visible_route_strokes()).is_empty(),
		"offscreen route badges leave no ghosts")
	surface.map_center = zoom_center
	_check(_badge(surface.visible_route_labels(surface.visible_route_strokes()), "B").is_finite(),
		"badges return after panning back to the network")

	var chart: Control = map.get_node("Minimap").chart
	var mini_origin: Vector2 = chart.map_center
	var mini_base: Vector2 = chart.project(Vector2.ZERO)
	var mini_start := _badge(chart.route_keys.visible_keys(), "F")
	_check(mini_start.is_finite(), "F starts visible on the minimap")
	for step: float in [.038,.074,.110,-.042]:
		chart.center_at(mini_origin + Vector2(.06,step))
		var moved: Vector2 = chart.project(Vector2.ZERO)-mini_base
		var point := _badge(chart.route_keys.visible_keys(), "F")
		_check(point.is_finite() and point.distance_to(mini_start+moved) < .20,
			"F jumps relative to the minimap, pan %.3f: %s vs %s" % [step, point, mini_start+moved])
	chart.center_at(mini_origin)
	var mini_badge := _badge(chart.route_keys.visible_keys(), "B")
	var world: Vector2 = (mini_badge-chart.size*.5) / (310.0*chart.ink.scale.x) + chart.map_center
	chart.set_heading(.18)
	var rotated := _badge(chart.route_keys.visible_keys(), "B")
	_check(rotated.is_finite() and rotated.distance_to(chart.project(world)) < .20,
		"minimap heading rotates the badge anchor along with its line")
	map.free()
	print("Stable route badge anchors: %d/%d checks" % [checks-failures,checks])
	quit(failures)
