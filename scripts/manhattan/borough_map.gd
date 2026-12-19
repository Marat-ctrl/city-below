extends CanvasLayer

signal map_open_changed(opened: bool)
signal exit_fast_travel_requested(exit_id: String)

const Evidence := preload("res://scripts/manhattan/evidence.gd")
const Glass := preload("res://scripts/ui/city_glass_theme.gd")
const FleetCatalog := preload("res://scripts/manhattan/fleet_catalog.gd")
const BORDER := Glass.LINE
const TEXT := Glass.TEXT
const MUTED := Glass.MUTED
const PLAYER := Color("#8cedd8")
const WAYPOINT := Color("#ffd166")
const LAND_SOURCE := "res://data/manhattan_map_land.json"
const STREET_SOURCE := "res://data/manhattan_street_centerlines.json"
const CITY_SOURCE := "res://data/nyc_subway_overview.json"
const OUTER_SOURCE := "res://data/outer_shuttles.json"
const SHORE := Color("#5e7d8c")
const LAND := Color("#293e50")
const PARK := Color("#335147")
const VolumePanel := preload("res://scripts/line_1/volume.gd")

var audio_control := VolumePanel.new()
const WATER := Color("#152b3de9")

class MapText:
	static func scale_for(view: Vector2) -> float:
		return clampf(minf(view.x / 1280.0, view.y / 720.0), 0.75, 2.25)

	static func pixels(design_px: int, factor: float) -> int:
		return maxi(12, roundi(float(design_px) * factor))

class ShoreRing:
	var points := PackedVector2Array()
	var fill := LAND

class RouteInk:
	var id: String
	var color: Color
	var paths: Array[PackedVector2Array] = []

class StopDot:
	var id := ""
	var complex_id := ""
	var name := ""
	var point := Vector2.ZERO
	var routes := PackedStringArray()

class EntranceDot:
	var row: Dictionary
	var search_text := ""
	var station_name := ""
	var route_names := PackedStringArray()
	var name := ""
	var kind := ""
	var point := Vector2.ZERO
	var accessible := false
	var ground := NAN
	var station_offset := Vector2.INF

class TrainDot:
	var id := ""
	var route := ""
	var point := Vector2.ZERO
	var color := Color.WHITE

class TrainMarkers extends Control:
	var trains: Array[TrainDot] = []
	var project_point: Callable
	var radius := 5.2
	var named := false
	var ui_scale := 1.0

	func _draw() -> void:
		if not project_point.is_valid():
			return
		var dot_radius := radius * ui_scale
		var viewport := Rect2(Vector2.ZERO, size).grow(dot_radius)
		var label_boxes: Array[Rect2] = []
		var font := Glass.body()
		for train in trains:
			var at: Vector2 = project_point.call(train.point)
			if viewport.has_point(at):
				var diamond := PackedVector2Array([
					at - Vector2(0, dot_radius), at + Vector2(dot_radius, 0),
					at + Vector2(0, dot_radius), at - Vector2(dot_radius, 0)
				])
				draw_colored_polygon(diamond, train.color)
				diamond.append(diamond[0])
				draw_polyline(diamond, Color("#f0f3f6"), 1.15 * ui_scale, true)
				var label_at := at + Vector2(radius + 3.0, -9.0) * ui_scale
				var label_font := MapText.pixels(13, ui_scale)
				var label_width := font.get_string_size(train.route, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_font).x
				var plate := Rect2(label_at,Vector2(label_width + 6.0 * ui_scale, 17.0 * ui_scale))
				if not named or train.route.is_empty() or label_boxes.size() >= 32: continue
				if not viewport.encloses(plate): continue
				var blocked := false
				for other in label_boxes:
					if plate.grow(3).intersects(other):
						blocked = true
						break
				if blocked: continue
				label_boxes.append(plate)
				draw_rect(plate,Color("#17232c"))
				draw_string(font, label_at + Vector2(3, 13) * ui_scale, train.route, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_font, TEXT)

class RouteRibbon:
	var route: String
	var color: Color
	var points := PackedVector2Array()
	var pixels := PackedVector2Array()
	var map_anchors := PackedVector2Array()
	var map_lanes := PackedVector2Array()

class RouteSlice:
	var ribbon: RouteRibbon
	var indices := Vector2i.ZERO
	var bounds := Rect2()

class RibbonSegment:
	var route: String
	var start: Vector2
	var end: Vector2
	var direction: Vector2

class RouteKey:
	var route: String
	var color: Color
	var point: Vector2

class MinimapInk extends Node2D:
	# All source distances are kilometers; ribbon width is measured in chart pixels.
	const PIXELS_PER_KM := 310.0
	const SAMPLE_STEP := .026
	const BUNDLE_DISTANCE := .014
	const SEGMENT_CELL := .032
	const LANE_GAP := .009
	const KEY_CELL := .21
	const KEY_SPACING := .086
	const LINE_WIDTH := 1.75

	var ribbons: Array[RouteRibbon] = []
	var stations: Array[StopDot] = []
	var shorelines: Array[ShoreRing] = []
	var key_cells: Dictionary[Vector2i, Array] = {}

	func load_routes(routes: Array[RouteInk]) -> void:
		ribbons.clear()
		key_cells.clear()
		var segment_cells: Dictionary[Vector2i, Array] = {}
		for route in routes:
			for path in route.paths:
				if path.size() < 2: continue
				var ribbon := RouteRibbon.new()
				ribbon.route = route.id
				ribbon.color = route.color
				ribbon.points.append(path[0])
				for i in range(1, path.size()):
					var a := path[i - 1]
					var b := path[i]
					var length := a.distance_to(b)
					if length < .00001: continue
					var pieces := ceili(length / SAMPLE_STEP)
					var direction := (b - a) / length
					for j in range(pieces):
						var segment := RibbonSegment.new()
						segment.route = route.id
						segment.start = ribbon.points[-1]
						segment.end = a.lerp(b, float(j + 1) / pieces)
						segment.direction = direction
						var cell := Vector2i(((segment.start + segment.end) * (0.5 / SEGMENT_CELL)).floor())
						if not segment_cells.has(cell): segment_cells[cell] = []
						segment_cells[cell].append(segment)
						ribbon.points.append(segment.end)
				if ribbon.points.size() > 1: ribbons.append(ribbon)

		for ribbon in ribbons:
			var shifted := PackedVector2Array()
			for i in ribbon.points.size():
				var point := ribbon.points[i]
				var tangent := ribbon.points[mini(i + 1, ribbon.points.size() - 1)] - ribbon.points[maxi(i - 1, 0)]
				var bundle := _bundle_point(point,tangent.normalized(),ribbon.route,segment_cells)
				var axis := Vector2(bundle.x,bundle.y)
				var lane := Vector2(bundle.z,bundle.w)
				ribbon.map_anchors.append(axis)
				ribbon.map_lanes.append(lane)
				shifted.append(axis+lane*LANE_GAP)
			ribbon.points = shifted
			for point in shifted:
				ribbon.pixels.append(point * PIXELS_PER_KM)
			_index_keys(ribbon)

	func _bundle_point(point: Vector2, tangent: Vector2, route: String,
			segment_cells: Dictionary[Vector2i, Array]) -> Vector4:
		if tangent.is_zero_approx(): return Vector4(point.x,point.y,0.0,0.0)
		if tangent.x - tangent.y < 0: tangent = -tangent
		var normal := Vector2(-tangent.y, tangent.x)
		var neighbors: Dictionary[String, Vector2] = {}
		var cell := Vector2i((point / SEGMENT_CELL).floor())
		for x in range(cell.x - 1, cell.x + 2):
			for y in range(cell.y - 1, cell.y + 2):
				for segment: RibbonSegment in segment_cells.get(Vector2i(x, y), []):
					if segment.route == route or absf(segment.direction.dot(tangent)) < .94: continue
					var along := clampf((point - segment.start).dot(segment.direction), 0.0, segment.start.distance_to(segment.end))
					var offset := segment.start + segment.direction * along - point
					var distance := offset.length()
					if distance >= BUNDLE_DISTANCE: continue
					var previous: Vector2 = neighbors.get(segment.route, Vector2.INF)
					if distance < previous.x:
						neighbors[segment.route] = Vector2(distance, offset.dot(normal))
		var displacement := 0.0
		var center_sum := 0.0
		var center_weight := 1.0
		for neighbor in neighbors:
			var offset := neighbors[neighbor]
			var weight := 1.0 - smoothstep(BUNDLE_DISTANCE * .55, BUNDLE_DISTANCE, offset.x)
			center_sum += offset.y * weight
			center_weight += weight
			displacement += weight * (.5 if neighbor < route else -.5)
		var axis := point+normal*(center_sum/center_weight)
		var lane := normal*displacement
		return Vector4(axis.x,axis.y,lane.x,lane.y)

	func _index_keys(ribbon: RouteRibbon) -> void:
		var until_key := KEY_SPACING * .4
		for i in range(1, ribbon.points.size()):
			var a := ribbon.points[i - 1]
			var b := ribbon.points[i]
			var length := a.distance_to(b)
			while until_key < length:
				var key := RouteKey.new()
				key.route = ribbon.route
				key.color = ribbon.color
				key.point = a.lerp(b, until_key / length)
				var cell := Vector2i((key.point / KEY_CELL).floor())
				if not key_cells.has(cell): key_cells[cell] = []
				key_cells[cell].append(key)
				until_key += KEY_SPACING
			until_key -= length

	func _draw() -> void:
		for ring in shorelines:
			var outline := PackedVector2Array()
			for point in ring.points:
				outline.append(point * PIXELS_PER_KM)
			draw_colored_polygon(outline, ring.fill)
			outline.append(outline[0])
			draw_polyline(outline, SHORE, 1.1, true)
		for ribbon in ribbons:
			draw_polyline(ribbon.pixels, Color("#101a24"), LINE_WIDTH + 1.05, true)
		for ribbon in ribbons:
			draw_polyline(ribbon.pixels, ribbon.color, LINE_WIDTH, true)
		for station in stations:
			var at := station.point * PIXELS_PER_KM
			draw_circle(at, 2.45, Color("#102031"), true, -1.0, true)
			draw_circle(at, 1.4, Color("#d0dbe4"), true, -1.0, true)

class RouteBadgeAnchors:
	# Keep a route's chosen world point until it actually leaves the view.
	var chosen: Dictionary = {}

	func reset() -> void:
		chosen.clear()

	func layout(candidates: Array[Dictionary], project_key: Callable, viewport: Rect2,
			obstacles: Array[Rect2], scale: float, limit := 36) -> Array[Dictionary]:
		var accepted: Array[Dictionary] = []
		var occupied := obstacles.duplicate()
		for route in chosen.keys():
			var key: Dictionary = chosen[route]
			var at: Vector2 = project_key.call(key)
			var ratio := scale / float(key.scale)
			var extent := Vector2(key.extent) * ratio
			var box := Rect2(at - extent * .5, extent)
			if not viewport.grow(8.0 * scale).intersects(box):
				chosen.erase(route)
				continue
			# A cursor, heading change or moving player can cover this position.
			# Hide the badge without choosing a different place on the line.
			if viewport.encloses(box) and not _overlaps(box, occupied):
				_append(accepted, occupied, key, box, scale)
		for key in candidates:
			if accepted.size() >= limit:
				break
			if chosen.has(key.route):
				continue
			var box: Rect2 = key.box
			if not viewport.encloses(box) or _overlaps(box, occupied):
				continue
			var fixed := key.duplicate()
			fixed.scale = scale
			chosen[key.route] = fixed
			_append(accepted, occupied, key, box, scale)
		return accepted

	func _append(accepted: Array[Dictionary], occupied: Array[Rect2], key: Dictionary,
			box: Rect2, scale: float) -> void:
		var placed := key.duplicate()
		placed.box = box
		placed.width = float(key.width) * box.size.x / Vector2(key.extent).x
		accepted.append(placed)
		occupied.append(box.grow(3.0 * scale))

	func _overlaps(box: Rect2, occupied: Array[Rect2]) -> bool:
		for other in occupied:
			if box.intersects(other):
				return true
		return false


class MinimapRouteKeys extends Control:
	var ink: MinimapInk
	var project_point: Callable
	var map_center := Vector2.ZERO
	var ui_scale := 1.0
	var badge_anchors := RouteBadgeAnchors.new()

	func visible_keys() -> Array[Dictionary]:
		var center := size * .5
		var radius := center.length() / (MinimapInk.PIXELS_PER_KM * ui_scale)
		var first := Vector2i(((map_center - Vector2.ONE * radius) / MinimapInk.KEY_CELL).floor())
		var last := Vector2i(((map_center + Vector2.ONE * radius) / MinimapInk.KEY_CELL).floor())
		var viewport := Rect2(Vector2.ZERO, size).grow(-3.0 * ui_scale)
		var occupied: Array[Rect2] = [Rect2(center - Vector2(16, 17) * ui_scale, Vector2(32, 34) * ui_scale)]
		var candidates: Array[Dictionary] = []
		var font := Glass.body()
		var font_size := roundi(11.0 * ui_scale)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				for key: RouteKey in ink.key_cells.get(Vector2i(x, y), []):
					var at: Vector2 = project_point.call(key.point)
					if not viewport.has_point(at): continue
					var label := "S" if key.route in ["GS", "FS", "H"] else ("SIR" if key.route == "SI" else key.route)
					var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
					var extent := Vector2(maxf(width + 6.0 * ui_scale, 14.0 * ui_scale), 14.0 * ui_scale)
					var box := Rect2(at - extent * .5, extent)
					if not viewport.encloses(box): continue
					candidates.append({"route":key.route, "label":label, "color":key.color,
						"point":key.point, "extent":extent, "box":box, "width":width,
						"distance":center.distance_squared_to(at)})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.distance == b.distance: return a.route < b.route
			return a.distance < b.distance
		)
		return badge_anchors.layout(candidates, _project_badge, viewport, occupied, ui_scale)

	func _project_badge(key: Dictionary) -> Vector2:
		return project_point.call(key.point)

	func _draw() -> void:
		var font := Glass.body()
		var font_size := roundi(11.0 * ui_scale)
		for key in visible_keys():
			var box: Rect2 = key.box
			var color: Color = key.color
			var text_color := Color("#101820") if color.get_luminance() > .32 else Color.WHITE
			draw_rect(box.grow(ui_scale), Color("#101a24"))
			draw_rect(box, color)
			var baseline := box.position + Vector2((box.size.x - key.width) * .5,
				(box.size.y - font.get_height(font_size)) * .5 + font.get_ascent(font_size))
			draw_string(font, baseline, key.label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, text_color)

class MinimapChart extends Control:
	var ink := MinimapInk.new()
	var markers := TrainMarkers.new()
	var route_keys := MinimapRouteKeys.new()
	var map_center := Vector2.ZERO
	var heading := 0.0
	var goal := Vector2.INF
	var trains: Array[TrainDot] = []
	var player_dot := PositionDot.new()
	var goal_dot := PositionDot.new()

	func _ready() -> void:
		clip_contents = true
		mouse_filter = MOUSE_FILTER_IGNORE
		add_child(ink)
		add_child(route_keys)
		route_keys.ink = ink
		route_keys.project_point = project
		route_keys.mouse_filter = MOUSE_FILTER_IGNORE
		route_keys.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(markers)
		markers.mouse_filter = MOUSE_FILTER_IGNORE
		markers.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		markers.project_point = project
		markers.radius = 4.5
		markers.named = true
		add_child(player_dot)
		player_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		player_dot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		player_dot.screen_position = size * 0.5
		player_dot.show_player = true
		player_dot.heading_arrow = true
		add_child(goal_dot)
		goal_dot.mouse_filter = MOUSE_FILTER_IGNORE
		goal_dot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		goal_dot.ink = WAYPOINT
		resized.connect(func():
			player_dot.screen_position = size * 0.5
			player_dot.queue_redraw()
			_reposition()
		)

	func load_network(routes: Array[RouteInk], stations: Array[StopDot]) -> void:
		ink.load_routes(routes)
		route_keys.badge_anchors.reset()
		route_keys.queue_redraw()
		ink.stations = stations
		ink.queue_redraw()

	func set_trains(in_service: Array[TrainDot]) -> void:
		trains = in_service
		markers.trains = in_service
		if is_visible_in_tree():
			markers.queue_redraw()

	func center_at(point: Vector2) -> void:
		if map_center == point:
			return
		map_center = point
		_reposition()

	func set_heading(yaw: float) -> void:
		if not is_finite(yaw) or is_equal_approx(yaw,heading): return
		heading = yaw
		_reposition()

	func set_goal(point: Vector2) -> void:
		goal = point
		_reposition()

	func resize_chart(factor: float) -> void:
		ink.scale = Vector2.ONE * factor
		markers.ui_scale = factor
		route_keys.ui_scale = factor
		player_dot.ui_scale = factor
		goal_dot.ui_scale = factor * .78
		player_dot.queue_redraw()
		_reposition()

	func _reposition() -> void:
		ink.position = project(Vector2.ZERO)
		ink.rotation = heading
		route_keys.map_center = map_center
		route_keys.queue_redraw()
		goal_dot.show_player = goal.is_finite() and goal.distance_squared_to(map_center) > .00015
		if goal_dot.show_player:
			var center := size*.5
			var delta := project(goal)-center
			var bounds := (center-Vector2.ONE*14.0).max(Vector2.ONE)
			var limit := maxf(1.0,maxf(absf(delta.x)/bounds.x,absf(delta.y)/bounds.y))
			goal_dot.screen_position = center+delta/limit
		goal_dot.queue_redraw()
		markers.queue_redraw()

	func project(point: Vector2) -> Vector2:
		return (point-map_center).rotated(heading)*(MinimapInk.PIXELS_PER_KM*ink.scale.x)+size*.5

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), WATER)

class Minimap extends Control:
	const FRAME_SIZE := Vector2(310, 230)
	var chart := MinimapChart.new()
	var ui_scale := 1.0

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size = FRAME_SIZE
		chart.position = Vector2(7, 27)
		chart.size = size - Vector2(14, 34)
		add_child(chart)

	func place(view_size: Vector2, reserve_hud: bool) -> void:
		var compact := clampf(minf(view_size.x / 1040.0, view_size.y / 680.0), 0.60, 1.0)
		ui_scale = maxf(compact, MapText.scale_for(view_size))
		size = (FRAME_SIZE * ui_scale).round()
		chart.position = (Vector2(7, 28) * ui_scale).round()
		chart.size = size - (Vector2(14, 35) * ui_scale).round()
		chart.resize_chart(ui_scale)
		var lower_margin := (84.0 if reserve_hud else 70.0) * maxf(1.0, ui_scale)
		position = Vector2(18, maxf(18.0, view_size.y - lower_margin - size.y))
		queue_redraw()

	func _draw() -> void:
		draw_style_box(Glass.card(),Rect2(Vector2.ZERO,size))
		Glass.sheen(self,size)
		var font := Glass.title()
		var title_font := MapText.pixels(14, ui_scale)
		var legend := "Район  ·  M"
		if chart.goal.is_finite():
			var km := chart.goal.distance_to(chart.map_center)
			legend += "   ·   " + ("%d м" % roundi(km*1000.0) if km < 1.0 else "%.1f км" % km)
		draw_string(font, Vector2(9,20)*ui_scale, legend, HORIZONTAL_ALIGNMENT_LEFT, -1.0,title_font,TEXT)
		var center := Vector2(size.x-27.0*ui_scale,15.0*ui_scale)
		var north := Vector2.UP.rotated(chart.heading)
		draw_circle(center,10.0*ui_scale,BORDER,false,1.0,true)
		draw_line(center-north*6.0*ui_scale,center+north*6.0*ui_scale,MUTED,1.15*ui_scale,true)
		draw_circle(center+north*6.0*ui_scale,2.0*ui_scale,TEXT,true,-1.0,true)

class PositionDot extends Control:
	var map_position := Vector2.ZERO
	var screen_position := Vector2.ZERO
	var show_player := false
	var heading_arrow := false
	var screen_heading := 0.0
	var ink := PLAYER
	var ui_scale := 1.0

	func _draw() -> void:
		if not show_player or not Rect2(Vector2.ZERO, size).has_point(screen_position):
			return
		if heading_arrow:
			var outline := PackedVector2Array([Vector2(0,-12),Vector2(9,8),Vector2(0,4),Vector2(-9,8)])
			for i in outline.size(): outline[i] = screen_position+outline[i].rotated(screen_heading)*ui_scale
			draw_colored_polygon(outline,ink)
			outline.append(outline[0])
			draw_polyline(outline,Color("#141d24"),1.5*ui_scale,true)
			return
		draw_circle(screen_position,13.0*ui_scale,Color(ink,.22),true,-1.0,true)
		draw_circle(screen_position,8.0*ui_scale,Color("#111921"),true,-1.0,true)
		draw_circle(screen_position,6.0*ui_scale,ink,true,-1.0,true)
		draw_circle(screen_position,2.5*ui_scale,Color.WHITE,true,-1.0,true)

class OverviewRouteBadges extends Control:
	var keys: Array[Dictionary] = []
	var ui_scale := 1.0

	func _draw() -> void:
		var font := Glass.body()
		var font_size := MapText.pixels(12,ui_scale)
		for key in keys:
			var box: Rect2 = key.box
			var color: Color = key.color
			var baseline := box.position+Vector2((box.size.x-key.width)*.5,
				(box.size.y-font.get_height(font_size))*.5+font.get_ascent(font_size))
			var copy_color := Color("#121b23") if color.get_luminance() > .32 else Color.WHITE
			draw_rect(box.grow(ui_scale),Color("#142029"))
			draw_rect(box,color)
			draw_string(font,baseline,key.label,HORIZONTAL_ALIGNMENT_LEFT,-1.0,font_size,copy_color)

class MapSurface extends Control:
	signal station_info(text: String)
	signal entrance_info(text: String)
	signal entrance_picked(dot: EntranceDot)
	signal entrance_activated(dot: EntranceDot)

	const GRID := Color("#173643")
	const FRAME := Color("#102031")
	const STATION := Color("#c0d0dd")
	const ENTRANCE := Color("#74cdd2")
	const GRID_CELL := 0.4
	const MIN_ENTRANCE_SCALE := 88.0
	const MIN_STREET_SCALE := 168.0
	const STREET_CELL_KM := 0.6
	const STREET_COLOR := Color("#456064")
	const PATH_COLOR := Color("#617369")
	const ROUTE_SLICE_POINTS := 42
	const ROUTE_PITCH_PX := 4.65
	const ROUTE_THICKNESS_PX := 2.60
	const ROUTE_INK := Color("#142029")

	var position_dot := PositionDot.new()
	var train_markers := TrainMarkers.new()
	var route_badges := OverviewRouteBadges.new()
	var _badge_anchors := RouteBadgeAnchors.new()
	var _route_slices: Array[RouteSlice] = []
	var _outer_slices: Array[RouteSlice] = []
	var route_colors: Dictionary[String, Color] = {}
	var routes: Array[RouteInk] = []
	var stations: Array[StopDot] = []
	var outer_routes: Array[RouteInk] = []
	var outer_stations: Array[StopDot] = []
	var outer_route_colors: Dictionary[String, Color] = {}
	var show_outer := false
	var full_city := false
	var selected_outer := -1
	var entrances: Array[EntranceDot] = []
	var shorelines: Array[ShoreRing] = []
	var selected_entrance: EntranceDot
	var show_entrances := true
	var entrance_title := "Входы MTA"
	var _entrance_cells: Dictionary[Vector2i, Array] = {}
	var _entrances_by_complex: Dictionary[String, Array] = {}
	var _entrances_by_stop: Dictionary[String, Array] = {}
	var _nearby: Array[EntranceDot] = []
	var _street_cells: Dictionary[Vector2i, PackedVector2Array] = {}
	var _path_cells: Dictionary[Vector2i, PackedVector2Array] = {}
	var street_archive := STREET_SOURCE
	var _street_load_attempted := false
	var zoom := 1.0
	var map_center := Vector2.ZERO
	var selected_index := -1
	var _bounds := Rect2(-1, -1, 2, 2)
	var _outer_bounds := Rect2()
	var _dragging := false
	var _anchor := Vector2.ZERO
	var _moved := false
	var _double_click := false
	var ui_scale := 1.0

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(train_markers)
		train_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
		train_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		train_markers.project_point = project
		add_child(route_badges)
		route_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
		route_badges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(position_dot)
		position_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		position_dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(_redraw)

	func set_ui_scale(factor: float) -> void:
		ui_scale = factor
		train_markers.ui_scale = factor
		route_badges.ui_scale = factor
		position_dot.ui_scale = factor
		_redraw()

	func load_network(line_data: Array, stop_data: Array) -> void:
		route_colors.clear()
		routes = _parse_routes(line_data, route_colors)
		_route_slices.clear()
		_badge_anchors.reset()
		stations = _parse_stops(stop_data)
		selected_index = -1
		_nearby.clear()
		_bounds = _fit_bounds(routes, stations)
		fit_network()

	func load_outer(line_data: Array, stop_data: Array) -> void:
		outer_route_colors.clear()
		outer_routes = _parse_routes(line_data, outer_route_colors)
		_outer_slices.clear()
		_badge_anchors.reset()
		full_city = line_data.size() >= 28
		var unique_stops: Array = []
		var local_ids := {}
		for dot: StopDot in stations: local_ids[dot.id] = true
		for row: Dictionary in stop_data:
			if not local_ids.has(str(row.get("id",""))): unique_stops.append(row)
		outer_stations = _parse_stops(unique_stops)
		selected_outer = -1
		_outer_bounds = _fit_bounds(outer_routes, outer_stations)
		if show_outer:
			fit_network()

	func set_outer_visible(enabled: bool) -> void:
		if show_outer == enabled:
			return
		show_outer = enabled
		_badge_anchors.reset()
		selected_outer = -1
		fit_network()

	func _parse_routes(lines: Array, colors: Dictionary[String, Color]) -> Array[RouteInk]:
		var inked: Array[RouteInk] = []
		for line: Dictionary in lines:
			var ink := RouteInk.new()
			ink.id = str(line.get("id", ""))
			ink.color = Color.from_string(str(line.get("color", "#ee352e")), Color("#ee352e"))
			colors[ink.id] = ink.color
			var paths: Array = line.get("paths", [line.get("shape", line.get("points", []))])
			for path in paths:
				var stroke := PackedVector2Array()
				for sample in path:
					var geo := _read_geo(sample)
					if geo.is_finite():
						stroke.append(geo_to_map(geo))
				if stroke.size() >= 2:
					ink.paths.append(stroke)
			if not ink.paths.is_empty():
				inked.append(ink)
		return inked

	func _parse_stops(records: Array) -> Array[StopDot]:
		var dots: Array[StopDot] = []
		for record: Dictionary in records:
			var geo := _read_geo(record)
			if not geo.is_finite():
				continue
			var stop := StopDot.new()
			stop.id = _key(record.get("id", ""))
			stop.complex_id = _key(record.get("complex", ""))
			stop.name = str(record.get("name", record.get("id", "")))
			stop.point = geo_to_map(geo)
			for route in record.get("routes", []):
				stop.routes.append(str(route))
			dots.append(stop)
		return dots

	func _fit_bounds(line_ink: Array[RouteInk], stop_dots: Array[StopDot]) -> Rect2:
		var points := PackedVector2Array()
		for ink in line_ink:
			for stroke in ink.paths:
				points.append_array(stroke)
		for dot in stop_dots:
			points.append(dot.point)
		var bounds := Rect2(-1, -1, 2, 2)
		if not points.is_empty():
			bounds = Rect2(points[0], Vector2.ZERO)
			for point in points:
				bounds = bounds.expand(point)
		return bounds

	func load_entrances(entries: Array) -> void:
		entrances.clear()
		selected_entrance = null
		var stops_by_id: Dictionary[String, StopDot] = {}
		var stops_by_complex: Dictionary[String, StopDot] = {}
		for stop in stations:
			stops_by_id[stop.id] = stop
			if not stops_by_complex.has(stop.complex_id):
				stops_by_complex[stop.complex_id] = stop
		_entrance_cells.clear()
		_entrances_by_complex.clear()
		_entrances_by_stop.clear()
		for value in entries:
			if not value is Dictionary:
				continue
			var entry: Dictionary = value
			var geo := _read_geo(entry)
			if not geo.is_finite():
				continue
			var dot := EntranceDot.new()
			dot.row = entry
			var linked := stops_by_id.get(_key(entry.get("stop_id")), stops_by_complex.get(_key(entry.get("complex")))) as StopDot
			if linked != null:
				dot.station_name = linked.name
				dot.route_names = linked.routes
			dot.point = geo_to_map(geo)
			if linked != null: dot.station_offset = dot.point-linked.point
			dot.name = str(entry.get("name", "")).strip_edges()
			dot.kind = str(entry.get("kind", "")).strip_edges()
			dot.accessible = not entry.has("lift_reference_note") and \
				str(entry.get("accessible", "")).strip_edges().to_lower() in ["yes","true","1","1.0","y","ada"]
			dot.ground = float(entry.get("ground_navd88_m", NAN))
			var route_words := " ".join(linked.routes) if linked != null else ""
			dot.search_text = ("%s %s %s %s %s %s" % [dot.name, dot.station_name, dot.kind,
				entrance_kind(dot.kind), route_words, str(entry.get("id",""))]).to_lower()
			if dot.accessible:
				dot.search_text += " ada"
			entrances.append(dot)
			var key := _cell(dot.point)
			if not _entrance_cells.has(key):
				_entrance_cells[key] = []
			_entrance_cells[key].append(dot)
			var complex_id := _key(entry.get("complex", ""))
			var stop_id := _key(entry.get("stop_id", ""))
			if not complex_id.is_empty():
				if not _entrances_by_complex.has(complex_id):
					_entrances_by_complex[complex_id] = []
				_entrances_by_complex[complex_id].append(dot)
			if not stop_id.is_empty():
				if not _entrances_by_stop.has(stop_id):
					_entrances_by_stop[stop_id] = []
				_entrances_by_stop[stop_id].append(dot)
		_update_nearby()
		queue_redraw()

	func set_entrances_visible(enabled: bool) -> void:
		show_entrances = enabled
		queue_redraw()

	func nearest_entrances() -> Array[EntranceDot]:
		return _nearby

	func select_stop() -> StopDot:
		return stations[selected_index] if selected_index >= 0 else null

	func visible_entrances() -> Array[EntranceDot]:
		var visible: Array[EntranceDot] = []
		if not show_entrances or _scale() < MIN_ENTRANCE_SCALE * ui_scale or _entrance_cells.is_empty():
			return visible
		var first := unproject(Vector2(-6, -6))
		var last := unproject(size + Vector2(6, 6))
		var view := Rect2(first, last - first)
		var from_cell := _cell(first)
		var to_cell := _cell(last)
		for x in range(from_cell.x, to_cell.x + 1):
			for y in range(from_cell.y, to_cell.y + 1):
				var bin := Vector2i(x, y)
				if _entrance_cells.has(bin):
					for dot: EntranceDot in _entrance_cells[bin]:
						if view.has_point(dot.point):
							visible.append(dot)
		return visible

	func _update_nearby() -> void:
		_nearby.clear()
		var stop := select_stop()
		if stop == null:
			return
		var matching: Array = _entrances_by_complex.get(stop.complex_id, [])
		if matching.is_empty():
			matching = _entrances_by_stop.get(stop.id, [])
		_nearby.assign(matching)
		_nearby.sort_custom(func(a: EntranceDot, b: EntranceDot) -> bool:
			return a.point.distance_squared_to(stop.point) < b.point.distance_squared_to(stop.point))
		_nearby.resize(mini(4, _nearby.size()))

	func _cell(point: Vector2) -> Vector2i:
		return Vector2i((point / GRID_CELL).floor())

	static func _key(value: Variant) -> String:
		if value == null:
			return ""
		var text := str(value).strip_edges()
		return "" if text in ["0","0.0","<null>"] else text

	static func entrance_kind(raw: String) -> String:
		var lower := raw.to_lower()
		if "elevat" in lower or "лифт" in lower:
			return "Лифт"
		if "escal" in lower and ("stair" in lower or "step" in lower):
			return "Лестница и эскалатор"
		if "escal" in lower:
			return "Эскалатор"
		if "stair" in lower or "step" in lower:
			return "Лестница"
		if lower == "station house":
			return "Входной павильон"
		if lower == "easement - passage":
			return "Публичный проход"
		if lower == "easement - street":
			return "Уличный вход"
		return raw if not raw.is_empty() else "Вход"

	func entrance_caption(dot: EntranceDot, compact := false) -> String:
		var kind := entrance_kind(dot.kind)
		var title := dot.name + " · " + kind if not compact and not dot.name.is_empty() else kind
		if dot.row.get("not_modeled",false):
			title += " · не смоделирован"
		if dot.row.get("entry_allowed",true) == false:
			title += " · только выход"
		elif dot.row.get("exit_allowed",true) == false:
			title += " · только вход"
		if dot.station_offset.is_finite():
			var metres := roundi(dot.station_offset.length()*1000.0)
			if metres > 3:
				var bearings := ["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"]
				var direction := posmod(roundi(Vector2.UP.angle_to(dot.station_offset)/ (PI*.25)),8)
				title += " · %s %d м" % [bearings[direction],metres]
		if dot.accessible: title += " · ADA"
		return title

	func set_player(geo: Vector2) -> void:
		var valid := geo.is_finite()
		if not valid:
			if position_dot.show_player:
				position_dot.show_player = false
				position_dot.queue_redraw()
			return
		var point := geo_to_map(geo)
		if not position_dot.show_player or not point.is_equal_approx(position_dot.map_position):
			position_dot.map_position = point
			position_dot.show_player = true
			_redraw_player()

	func _map_bounds() -> Rect2:
		return _bounds.merge(_outer_bounds) if show_outer and not outer_routes.is_empty() else _bounds

	func fit_network() -> void:
		map_center = _map_bounds().get_center()
		zoom = 1.0
		_redraw()

	func focus_entrance(dot: EntranceDot) -> void:
		zoom = clampf(zoom * maxf(1.0, 260.0 / _scale()), 0.65, 16.0)
		map_center = dot.point
		selected_entrance = dot
		_redraw()

	func center_on_player() -> void:
		if position_dot.show_player:
			map_center = position_dot.map_position
			_redraw()

	func zoom_at(target: Vector2, factor: float) -> void:
		var anchored := unproject(target)
		zoom = clampf(zoom * factor, 0.65, 16.0)
		map_center = anchored - (target - size * 0.5) / _scale()
		_redraw()

	func project(point: Vector2) -> Vector2:
		return (point - map_center) * _scale() + size * 0.5

	func unproject(screen: Vector2) -> Vector2:
		return (screen - size * 0.5) / _scale() + map_center

	static func geo_to_map(geo: Vector2) -> Vector2:
		# Local equirectangular map in kilometers. North is up.
		return Vector2((geo.y + 74.0) * 84.44, (40.75 - geo.x) * 111.32)

	static func _read_geo(value: Variant) -> Vector2:
		var point := Vector2(INF, INF)
		if value is Vector2:
			point = value
		elif value is Dictionary:
			point.x = _number_or_inf(value.get("lat", value.get("latitude", INF)))
			point.y = _number_or_inf(value.get("lon", value.get("longitude", INF)))
		elif value is Array and value.size() >= 2:
			point = Vector2(_number_or_inf(value[0]), _number_or_inf(value[1]))
		if absf(point.x) > 90.0 or absf(point.y) > 180.0:
			return Vector2(INF, INF)
		return point

	static func _number_or_inf(value: Variant) -> float:
		if value is float or value is int:
			return float(value)
		if value is String and value.is_valid_float():
			return value.to_float()
		return INF

	func _scale() -> float:
		var available := (size - Vector2(70.0, 60.0) * ui_scale).max(Vector2(60.0, 60.0))
		var bounds_size := _map_bounds().size.max(Vector2(0.5, 0.5))
		return minf(available.x / bounds_size.x, available.y / bounds_size.y) * zoom

	func _redraw() -> void:
		queue_redraw()
		train_markers.named = _scale() > 95.0 * ui_scale
		train_markers.radius = 2.85 if _scale() < 36.0*ui_scale else \
			3.65 if _scale() < 65.0*ui_scale else 5.2
		train_markers.queue_redraw()
		_redraw_player()

	func _redraw_player() -> void:
		position_dot.screen_position = project(position_dot.map_position)
		position_dot.queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
					if event.pressed:
						zoom_at(event.position, 1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18)
					accept_event()
				MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
					if event.pressed:
						_dragging = true
						_anchor = event.position
						_moved = false
						_double_click = event.double_click and event.button_index == MOUSE_BUTTON_LEFT
					else:
						if _dragging and not _moved and event.button_index == MOUSE_BUTTON_LEFT:
							var previous := selected_entrance
							_select_station(event.position)
							if _double_click and previous != null and previous == selected_entrance:
								entrance_activated.emit(previous)
						_dragging = false
					accept_event()
		elif event is InputEventMouseMotion and _dragging:
			if not _moved and event.position.distance_to(_anchor) >= 4.0:
				_moved = true
			if _moved:
				map_center -= event.relative / _scale()
				_redraw()
			accept_event()

	func _select_station(screen: Vector2) -> void:
		var picked := -1
		var best := 12.0 * ui_scale
		for i in stations.size():
			var distance := screen.distance_to(project(stations[i].point))
			if distance < best:
				picked = i
				best = distance
		var outer_pick := -1
		if show_outer:
			for i in outer_stations.size():
				var distance := screen.distance_to(project(outer_stations[i].point))
				if distance < best:
					best = distance
					outer_pick = i
		if show_entrances and _scale() >= MIN_ENTRANCE_SCALE * ui_scale:
			var point := unproject(screen)
			var key := _cell(point)
			var exit_pick: EntranceDot
			var exit_distance := minf(8.0 * ui_scale, maxf(0.0, best - ui_scale))
			for x in range(key.x - 1, key.x + 2):
				for y in range(key.y - 1, key.y + 2):
					var bin := Vector2i(x, y)
					if not _entrance_cells.has(bin):
						continue
					for dot: EntranceDot in _entrance_cells[bin]:
						var distance := screen.distance_to(project(dot.point))
						var same_point := exit_pick!=null and dot.point.distance_squared_to(exit_pick.point)<.00000001
						var prefer_modeled: bool = same_point and exit_pick.row.get("not_modeled",false) and not dot.row.get("not_modeled",false)
						if distance < exit_distance or prefer_modeled:
							exit_pick = dot
							exit_distance = distance
			if exit_pick != null:
				selected_entrance = exit_pick
				entrance_info.emit(entrance_caption(exit_pick) + "   ·   MTA")
				entrance_picked.emit(exit_pick)
				queue_redraw()
				return

		selected_entrance = null
		selected_outer = outer_pick
		selected_index = picked if outer_pick < 0 else -1
		_update_nearby()
		if selected_outer >= 0:
			var dot := outer_stations[selected_outer]
			station_info.emit("%s · %s · только карта" % [dot.name, _outer_labels(dot.routes)])
			queue_redraw()
			return
		var stop := select_stop()
		if stop == null:
			station_info.emit("")
		else:
			var details := "   ·   Линии: " + ", ".join(stop.routes) if not stop.routes.is_empty() else ""
			station_info.emit(stop.name + details)
		queue_redraw()

	static func _outer_labels(route_ids: PackedStringArray) -> String:
		var labels := PackedStringArray()
		for route in route_ids:
			match route:
				"FS": labels.append("S Franklin Av")
				"H": labels.append("S Rockaway Park")
				_: labels.append(route)
		return ", ".join(labels)

	func set_route_ribbons(ribbons: Array[RouteRibbon]) -> void:
		_route_slices = _slice_routes(ribbons)
		_badge_anchors.reset()
		queue_redraw()

	func _slice_routes(ribbons: Array[RouteRibbon]) -> Array[RouteSlice]:
		var pieces: Array[RouteSlice] = []
		for ribbon in ribbons:
			for first in range(0,ribbon.map_anchors.size()-1,ROUTE_SLICE_POINTS):
				var last := mini(first+ROUTE_SLICE_POINTS,ribbon.map_anchors.size()-1)
				var piece := RouteSlice.new()
				piece.ribbon = ribbon
				piece.indices = Vector2i(first,last)
				piece.bounds = Rect2(ribbon.map_anchors[first],Vector2.ZERO)
				for i in range(first+1,last+1):
					piece.bounds = piece.bounds.expand(ribbon.map_anchors[i])
				piece.bounds = piece.bounds.grow(.001)
				pieces.append(piece)
		return pieces

	func _slice_raw_routes(inks: Array[RouteInk]) -> Array[RouteSlice]:
		# Standalone map surfaces may not have a minimap to share their ribbon cache.
		var source := MinimapInk.new()
		source.load_routes(inks)
		var pieces := _slice_routes(source.ribbons)
		source.free()
		return pieces

	func visible_route_strokes() -> Array[Dictionary]:
		var strokes: Array[Dictionary] = []
		var scale_px := _scale()
		var pitch := maxf(ROUTE_PITCH_PX*ui_scale,MinimapInk.LANE_GAP*scale_px)
		var frame := Rect2(unproject(Vector2.ZERO),size/scale_px).grow(28.0*ui_scale/scale_px)
		var origin := size*.5-map_center*scale_px
		if show_outer:
			if _outer_slices.is_empty() and not outer_routes.is_empty():
				_outer_slices = _slice_raw_routes(outer_routes)
			_visible_route_slices(_outer_slices,strokes,frame,scale_px,origin,pitch)
		if not show_outer or not full_city:
			if _route_slices.is_empty() and not routes.is_empty():
				_route_slices = _slice_raw_routes(routes)
			_visible_route_slices(_route_slices,strokes,frame,scale_px,origin,pitch)
		return strokes

	func _visible_route_slices(pieces: Array[RouteSlice], strokes: Array[Dictionary],
			frame: Rect2, scale_px: float, origin: Vector2, pitch: float) -> void:
		var min_spacing := pow(1.35*ui_scale,2)
		var ribbon: RouteRibbon
		var ending := -1
		var screen := PackedVector2Array()
		var anchors := PackedVector2Array()
		var lanes := PackedVector2Array()
		for piece in pieces:
			if not frame.intersects(piece.bounds): continue
			var first := piece.indices.x
			var last := piece.indices.y
			if ribbon == piece.ribbon and first == ending:
				first += 1
			else:
				if screen.size() >= 2:
					strokes.append({"route":ribbon.route,"color":ribbon.color,"points":screen,
						"anchors":anchors,"lanes":lanes})
				ribbon = piece.ribbon
				screen = PackedVector2Array()
				anchors = PackedVector2Array()
				lanes = PackedVector2Array()
			for i in range(first,last+1):
				var at := ribbon.map_anchors[i]*scale_px+origin+ribbon.map_lanes[i]*pitch
				if i == last or screen.is_empty() or screen[-1].distance_squared_to(at) >= min_spacing:
					screen.append(at)
					anchors.append(ribbon.map_anchors[i])
					lanes.append(ribbon.map_lanes[i])
			ending = last
		if screen.size() >= 2:
			strokes.append({"route":ribbon.route,"color":ribbon.color,"points":screen,
						"anchors":anchors,"lanes":lanes})

	func visible_route_labels(strokes: Array) -> Array[Dictionary]:
		var margin := 16.0*ui_scale
		var interior := size-Vector2(2.0*margin,65.0*ui_scale)
		if minf(interior.x,interior.y) <= 0.0: return []
		var viewport := Rect2(Vector2(margin,33.0*ui_scale),interior)
		var center := size*.5
		var font := Glass.body()
		var font_size := MapText.pixels(12,ui_scale)
		var widths := {}
		var options := {}
		var sample_step := pow(38.0*ui_scale,2)
		var candidates: Array[Dictionary] = []
		for stroke: Dictionary in strokes:
			var route := String(stroke.route)
			var label := _route_label(route)
			if not widths.has(route):
				widths[route] = font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1.0,font_size).x
			var width := float(widths[route])
			var extent := Vector2(maxf(width+8.0*ui_scale,17.0*ui_scale),17.0*ui_scale)
			var points: PackedVector2Array = stroke.points
			var anchors: PackedVector2Array = stroke.anchors
			var lanes: PackedVector2Array = stroke.lanes
			var from := points.size()/2
			var previous := Vector2.INF
			for i in points.size():
				var index := (from+i)%points.size()
				var at := points[index]
				if previous.is_finite() and previous.distance_squared_to(at) < sample_step:
					continue
				var box := Rect2(at-extent*.5,extent)
				if not viewport.encloses(box): continue
				previous = at
				options[route] = int(options.get(route,0))+1
				candidates.append({"route":route,"label":label,"box":box,"width":width,
					"point":anchors[index],"lane":lanes[index],"extent":extent,
					"color":stroke.color,"distance":center.distance_squared_to(at)})
		candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			if options[a.route] != options[b.route]: return options[a.route] < options[b.route]
			if is_equal_approx(a.distance,b.distance): return a.route < b.route
			return a.distance < b.distance)
		var occupied: Array[Rect2] = []
		if position_dot.show_player:
			var player_at := project(position_dot.map_position)
			occupied.append(Rect2(player_at-Vector2.ONE*11.0*ui_scale,Vector2.ONE*22.0*ui_scale))
		if selected_entrance != null:
			var entrance_at := project(selected_entrance.point)
			occupied.append(Rect2(entrance_at-Vector2.ONE*9.0*ui_scale,Vector2.ONE*18.0*ui_scale))
		return _badge_anchors.layout(candidates, _project_badge, viewport, occupied, ui_scale)

	func _project_badge(key: Dictionary) -> Vector2:
		var pitch := maxf(ROUTE_PITCH_PX * ui_scale, MinimapInk.LANE_GAP * _scale())
		return project(key.point) + Vector2(key.lane) * pitch

	static func _route_label(route: String) -> String:
		match route:
			"GS": return "S"
			"FS": return "S-F"
			"H": return "S-R"
			"SI": return "SIR"
			_: return route

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), WATER)
		for ring in shorelines:
			var outline := PackedVector2Array()
			for point in ring.points:
				outline.append(project(point))
			draw_colored_polygon(outline, ring.fill)
			outline.append(outline[0])
			draw_polyline(outline, SHORE, 1.15, true)
		if _scale() >= MIN_STREET_SCALE * ui_scale:
			_draw_streets()
		else:
			_draw_grid()
		var area := Rect2(Vector2(-10, -10), size + Vector2(20, 20))
		var strokes := visible_route_strokes()
		for stroke in strokes:
			draw_polyline(stroke.points,ROUTE_INK,(ROUTE_THICKNESS_PX+1.9)*ui_scale,true)
		for stroke in strokes:
			draw_polyline(stroke.points,stroke.color,ROUTE_THICKNESS_PX*ui_scale,true)
		route_badges.keys = visible_route_labels(strokes)
		route_badges.queue_redraw()
		if show_outer:
			for i in outer_stations.size():
				var point := project(outer_stations[i].point)
				if not area.has_point(point):
					continue
				draw_rect(Rect2(point - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), FRAME)
				draw_rect(Rect2(point - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), STATION)
				if i == selected_outer:
					draw_circle(point, 7.0, Color.WHITE, false, 1.3, true)
		for i in stations.size():
			var stop := stations[i]
			var screen := project(stop.point)
			if not area.has_point(screen):
				continue
			if i == selected_index:
				draw_circle(screen, 6.0 * ui_scale, Color.WHITE, false, 1.3, true)
			draw_circle(screen, 3.1 * ui_scale, FRAME, true, -1.0, true)
			draw_circle(screen, 1.8 * ui_scale, STATION, true, -1.0, true)
		var dots := visible_entrances()
		dots.sort_custom(func(a: EntranceDot,b: EntranceDot) -> bool:
			return bool(a.row.get("not_modeled",false)) and not bool(b.row.get("not_modeled",false)))
		for dot in dots:
			var at := project(dot.point)
			var reference := bool(dot.row.get("not_modeled",false))
			if dot in _nearby and not reference:
				draw_circle(at, 4.5 * ui_scale, ENTRANCE, false, 1.15, true)
			var extent := (3.2 if _scale() > 200.0 * ui_scale else 2.1) * ui_scale
			if selected_entrance == dot:
				draw_circle(at, 8.0 * ui_scale, Color.WHITE, false, 1.45, true)
			var color := MUTED if reference else ENTRANCE if dot.accessible else Color(ENTRANCE,.78)
			draw_circle(at,extent,color,true,-1.0,true)
		var font := Glass.body()
		if show_entrances and not entrances.is_empty():
			var help := entrance_title + (": открой список или приблизь карту" if _scale() < MIN_ENTRANCE_SCALE * ui_scale else "")
			draw_string(font, Vector2(13.0, 22.0) * ui_scale, help, HORIZONTAL_ALIGNMENT_LEFT, -1.0, MapText.pixels(14, ui_scale), ENTRANCE)
		draw_string(font, Vector2(size.x - 39.0 * ui_scale, 24.0 * ui_scale), "↑ N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, MapText.pixels(15, ui_scale), STATION)
		var km := 1.0 if _scale() >= 48.0 else 2.0
		if _scale() > 200.0:
			km = 0.25
		elif _scale() > 98.0:
			km = 0.5
		var bar := Vector2(14.0 * ui_scale, size.y - 16.0 * ui_scale)
		draw_line(bar, bar + Vector2(km * _scale(), 0.0), STATION, 1.5, true)
		draw_string(font, bar - Vector2(0.0, 5.0 * ui_scale), "%d м" % roundi(km * 1000.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, MapText.pixels(13, ui_scale), STATION)

	func _load_streets() -> void:
		_street_load_attempted = true
		if not FileAccess.file_exists(street_archive):
			return
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(street_archive))
		if not decoded is Dictionary or int(decoded.get("format",0)) != 1:
			return
		for row: Array in decoded.get("streets", []):
			var bins := _path_cells if int(row[0]) == 3 else _street_cells
			var coordinates: Array = row[2]
			var previous := geo_to_map(Vector2(coordinates[0], coordinates[1]) * 0.00001)
			for i in range(2, coordinates.size(), 2):
				var next := geo_to_map(Vector2(coordinates[i],coordinates[i+1]) * 0.00001)
				var pieces := maxi(1, ceili(previous.distance_to(next) / (STREET_CELL_KM * 0.8)))
				for piece in pieces:
					var first := previous.lerp(next, float(piece) / float(pieces))
					var last := previous.lerp(next, float(piece + 1) / float(pieces))
					var cell := Vector2i(((first + last) / (2.0 * STREET_CELL_KM)).floor())
					if not bins.has(cell):
						bins[cell] = PackedVector2Array()
					bins[cell].append(first)
					bins[cell].append(last)
				previous = next

	func _draw_streets() -> void:
		if not _street_load_attempted:
			_load_streets()
		if _street_cells.is_empty() and _path_cells.is_empty():
			_draw_grid()
			return
		var start := unproject(Vector2.ZERO)
		var end := unproject(size)
		var min_cell := Vector2i((start / STREET_CELL_KM).floor()) - Vector2i.ONE
		var max_cell := Vector2i((end / STREET_CELL_KM).ceil()) + Vector2i.ONE
		_draw_street_bins(_street_cells, min_cell, max_cell, STREET_COLOR, 0.9)
		_draw_street_bins(_path_cells, min_cell, max_cell, PATH_COLOR, 0.75)

	func _draw_street_bins(bins: Dictionary[Vector2i, PackedVector2Array], begin: Vector2i,
			end: Vector2i, color: Color, width: float) -> void:
		var visible := PackedVector2Array()
		for x in range(begin.x, end.x + 1):
			for y in range(begin.y, end.y + 1):
				var cell := Vector2i(x, y)
				if bins.has(cell):
					for point in bins[cell]:
						visible.append(project(point))
		if not visible.is_empty():
			draw_multiline(visible, color, width, true)

	func _draw_grid() -> void:
		var corner := unproject(Vector2.ZERO)
		var end := unproject(size)
		var interval := 2.0 if _scale() >= 34.0 else 5.0
		if _scale() > 120.0:
			interval = 0.5
		var begin_x := floori(corner.x / interval)
		var begin_y := floori(corner.y / interval)
		for x in range(begin_x, ceili(end.x / interval)):
			var screen_x := project(Vector2(x * interval, 0.0)).x
			draw_line(Vector2(screen_x, 0.0), Vector2(screen_x, size.y), GRID)
		for y in range(begin_y, ceili(end.y / interval)):
			var screen_y := project(Vector2(0.0, y * interval)).y
			draw_line(Vector2(0.0, screen_y), Vector2(size.x, screen_y), GRID)

var opened := false
var _lines: Array = []
var _stops: Array = []
var _entrances: Array = []
var _profiles: Dictionary = {}
var _locate: Callable
var _overlay: PanelContainer
var _map_page: VBoxContainer
var _fleet_page: FleetCatalog
var _fleet_assignments: Dictionary = {}
var _map_tab: Button
var _fleet_tab: Button
var _surface: MapSurface
var _details: Label
var _my_location: Button
var _total_label: Label
var _entrance_toggle: CheckButton
var _evidence_card: PanelContainer
var _evidence_title: Label
var _evidence_status: Label
var _evidence_detail: Label
var _evidence_sources: Label
var _evidence_exits: Label
var _evidence_note: Label
var _restore_mouse := Input.MOUSE_MODE_VISIBLE
var _next_location := 0.0
var _minimap: Minimap
var _reserve_top_left := false
var _train_rows: Array = []
var _train_legend: Label
var _shorelines: Array[ShoreRing] = []
var _entrance_dock: PanelContainer
var _entrance_list_toggle: Button
var _entrance_filter: CheckButton
var _entrance_references: CheckButton
var _entrance_search: LineEdit
var _entrance_list: ItemList
var _entrance_count: Label
var _entrance_description: Label
var _entrance_travel_button: Button
var _entrance_travel_status: Label
var _entrance_focus_button: Button
var _selected_entrance: EntranceDot
var _entrance_travel: Callable
var _wayfinding_only := false
var _show_reference_entrances := false
var _walkable_entrance_ids: Dictionary[String,bool] = {}
var _heading: Callable
var _ui_scale := 1.0
var _surface_margin: MarginContainer
var _footer_help: Label
var _route_legend: HBoxContainer
var _outer_legend: HBoxContainer
var _outer_toggle: CheckButton
var _outer_lines: Array = []
var _outer_stops: Array = []
var _outer_configured := false
var outer_services_visible := false

func setup(lines: Array, stops: Array, locate: Callable, reserve_top_left := false) -> void:
	_lines = lines
	_stops = stops
	_locate = locate
	_reserve_top_left = reserve_top_left
	if is_node_ready():
		_load_network()
		_place_minimap()
		_refresh_location()

func set_player_heading(read_heading: Callable) -> void:
	_heading = read_heading
	if _heading.is_valid() and is_instance_valid(_minimap):
		_minimap.chart.set_heading(float(_heading.call()))


func set_wayfinding_only(enabled: bool) -> void:
	if _wayfinding_only == enabled: return
	_wayfinding_only = enabled
	if is_instance_valid(_entrance_travel_button):
		_update_entrance_travel_label()
		_entrance_references.visible = enabled
		set_fast_travel_status("")
		_load_evidence()


func focus_station(id: String) -> bool:
	if not is_instance_valid(_surface): return false
	for i in _surface.stations.size():
		var dot := _surface.stations[i]
		if dot.id != id: continue
		set_open(true)
		_show_fleet_catalog(false)
		_surface.selected_index = i
		_surface.selected_entrance = null
		_selected_entrance = null
		set_fast_travel_status("")
		_surface.map_center = dot.point
		_surface.zoom = clampf(_surface.zoom*maxf(1.0,236.0/_surface._scale()),0.65,16.0)
		_surface._redraw()
		_minimap.chart.set_goal(dot.point)
		_details.text = dot.name
		_entrance_filter.disabled = false
		_entrance_filter.set_pressed_no_signal(true)
		_entrance_dock.show()
		_filter_entrance_list()
		_update_evidence_card()
		return true
	return false


func set_walkable_entrance_ids(ids: Array) -> void:
	var walkable: Dictionary[String, bool] = {}
	for id in ids:
		if not Evidence.STREET_LIFT_REFERENCES.has(String(id)):
			walkable[String(id)] = true
	if _walkable_entrance_ids == walkable: return
	_walkable_entrance_ids = walkable
	if _wayfinding_only and is_instance_valid(_entrance_list): _load_evidence()


func _entrance_title() -> String:
	return "Игровые входы" if _wayfinding_only and not _show_reference_entrances else "Входы MTA"


func set_street_archive(path: String) -> void:
	if is_instance_valid(_surface):
		_surface.street_archive = path

func set_outer_services(lines: Array, stops: Array) -> void:
	_outer_configured = true
	_outer_lines = lines
	_outer_stops = stops
	if is_node_ready():
		_load_outer()

func _load_outer() -> void:
	_surface.load_outer(_outer_lines, _outer_stops)
	var has_routes := not _surface.outer_routes.is_empty()
	_outer_toggle.visible = has_routes
	_outer_toggle.text = "Вся сеть" if _surface.full_city else "G / шаттлы"
	_outer_toggle.tooltip_text = "Вся сеть метро Нью-Йорка на карте. Станции за Манхэттеном только в 2D." if _surface.full_city else "G и шаттлы Franklin Av и Rockaway Park"
	if not has_routes:
		_outer_toggle.button_pressed = false
	for badge in _outer_legend.get_children():
		_outer_legend.remove_child(badge)
		badge.queue_free()
	for line: Dictionary in _outer_lines:
		var route := str(line.get("id",""))
		if _surface.full_city and route not in ["G","FS","H"]: continue
		var color: Color = _surface.outer_route_colors.get(route, MUTED)
		var label := MapSurface._outer_labels(PackedStringArray([route]))
		_add_route_badge(_outer_legend, label, str(line.get("name", route)), color)
	_outer_legend.add_child(_label("Только карта", 11, MUTED))
	_outer_legend.visible = outer_services_visible and has_routes
	_load_trains()

func _refresh_station_count() -> void:
	var count: int = _surface.stations.size()
	if outer_services_visible:
		count += _surface.outer_stations.size()
	_total_label.text = "%d остановок" % count

func _toggle_outer(enabled: bool) -> void:
	outer_services_visible = enabled and not _surface.outer_routes.is_empty()
	_surface.set_outer_visible(outer_services_visible)
	_outer_legend.visible = outer_services_visible
	_refresh_station_count()
	if outer_services_visible:
		_details.text = "Вся сеть метро · 28 вариантов маршрутов · за Манхэттеном только карта" if _surface.full_city else "G и два шаттла в Бруклине и Куинсе · только карта"
	else:
		_station_info("")
	_load_trains()

func set_train_positions(rows: Array) -> void:
	_train_rows = rows
	if is_node_ready():
		_load_trains()

func _load_trains() -> void:
	var trains: Array[TrainDot] = []
	var local_trains: Array[TrainDot] = []
	for row in _train_rows:
		if not row is Dictionary:
			continue
		var outer := bool(row.get("overview_only", false))
		if outer and not outer_services_visible:
			continue
		var geo := MapSurface._read_geo(row)
		if not geo.is_finite():
			continue
		var train := TrainDot.new()
		train.id = str(row.get("id", ""))
		train.point = MapSurface.geo_to_map(geo)
		var route := str(row.get("route", ""))
		match route:
			"GS": train.route = "S"
			"FS": train.route = "S-F"
			"H": train.route = "S-R"
			_: train.route = route
		var palette := _surface.outer_route_colors if outer else _surface.route_colors
		var route_color: Color = palette.get(route, MUTED)
		var chosen: Variant = row.get("color", null)
		train.color = chosen if chosen is Color else Color.from_string(str(chosen), route_color)
		if not outer_services_visible or not _surface.full_city or outer:
			trains.append(train)
		if not outer:
			local_trains.append(train)
	_surface.train_markers.trains = trains
	if opened:
		_surface.train_markers.queue_redraw()
	_minimap.chart.set_trains(local_trains)
	_train_legend.visible = not trains.is_empty()


func set_entrance_travel(action: Callable) -> void:
	_entrance_travel = action
	if is_node_ready():
		_update_entrance_details()


func set_fast_travel_status(message: String) -> void:
	if not is_instance_valid(_entrance_travel_status): return
	_entrance_travel_status.text = message
	_entrance_travel_status.visible = _wayfinding_only and not message.is_empty()

func set_shorelines(rings: Array) -> void:
	_shorelines.clear()
	for entry in rings:
		var stroke: Variant = entry.get("points", []) if entry is Dictionary else entry
		if not stroke is Array:
			continue
		var ring := ShoreRing.new()
		if entry is Dictionary:
			match str(entry.get("kind", "land")):
				"park": ring.fill = PARK
				"water": ring.fill = WATER
		for sample in stroke:
			var geo := MapSurface._read_geo(sample)
			if geo.is_finite():
				var point := MapSurface.geo_to_map(geo)
				if ring.points.is_empty() or point != ring.points[-1]:
					ring.points.append(point)
		if ring.points.size() > 1 and ring.points[0] == ring.points[-1]:
			ring.points.resize(ring.points.size() - 1)
		if ring.points.size() >= 3 and not Geometry2D.triangulate_polygon(ring.points).is_empty():
			_shorelines.append(ring)
	if is_instance_valid(_surface):
		_surface.shorelines = _shorelines
		_surface.queue_redraw()
		_minimap.chart.ink.shorelines = _shorelines
		_minimap.chart.ink.queue_redraw()

func set_evidence(entries: Array, profiles: Dictionary) -> void:
	_entrances = entries
	_profiles = profiles
	if is_node_ready():
		_load_evidence()

func _ready() -> void:
	layer = 30
	_minimap = Minimap.new()
	_minimap.name = "Minimap"
	add_child(_minimap)
	_minimap.hide()
	get_viewport().size_changed.connect(_place_minimap)
	_place_minimap()

	_overlay = PanelContainer.new()
	_overlay.name = "FleetTabs"
	_overlay.theme = Glass.shared()
	_overlay.add_theme_stylebox_override("panel",Glass.card(false))
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.offset_left = 18.0
	_overlay.offset_top = 18.0
	_overlay.offset_right = -18.0
	_overlay.offset_bottom = -18.0
	_overlay.hide()

	var margins := MarginContainer.new()
	_surface_margin = margins
	for edge in ["left", "top", "right", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, 10)
	_overlay.add_child(margins)
	var pages := VBoxContainer.new()
	pages.add_theme_constant_override("separation", 8)
	margins.add_child(pages)
	_build_map_tabs(pages)

	var stack := VBoxContainer.new()
	_map_page = stack
	stack.name = "MapPage"
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 7)
	pages.add_child(stack)
	_fleet_page = FleetCatalog.new()
	_fleet_page.name = "FleetPage"
	_fleet_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fleet_page.hide()
	pages.add_child(_fleet_page)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 5)
	stack.add_child(toolbar)
	_total_label = _label("", 12, MUTED)
	_total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_total_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toolbar.add_child(_total_label)
	_outer_toggle = CheckButton.new()
	_outer_toggle.text = "G / шаттлы"
	_outer_toggle.tooltip_text = "Показать G и шаттлы Franklin Av и Rockaway Park в других районах (только карта)"
	_set_font(_outer_toggle, 14)
	_outer_toggle.focus_mode = Control.FOCUS_NONE
	_outer_toggle.toggled.connect(_toggle_outer)
	_outer_toggle.hide()
	toolbar.add_child(_outer_toggle)
	_entrance_toggle = CheckButton.new()
	_entrance_toggle.text = "Метки"
	_entrance_toggle.tooltip_text = "Показать официальные точки входов при приближении карты"
	_set_font(_entrance_toggle, 14)
	_entrance_toggle.focus_mode = Control.FOCUS_NONE
	_entrance_toggle.button_pressed = true
	_entrance_toggle.toggled.connect(_toggle_entrances)
	toolbar.add_child(_entrance_toggle)
	_entrance_list_toggle = _button("Входы MTA", _toggle_entrance_dock)
	toolbar.add_child(_entrance_list_toggle)
	_my_location = _button("К игроку", _center_player)
	toolbar.add_child(_my_location)
	toolbar.add_child(_button("Обзор", _fit))
	toolbar.add_child(_button("−", _zoom_out))
	toolbar.add_child(_button("+", _zoom_in))

	_route_legend = HBoxContainer.new()
	_route_legend.add_theme_constant_override("separation", 3)
	stack.add_child(_route_legend)
	_outer_legend = HBoxContainer.new()
	_outer_legend.add_theme_constant_override("separation", 6)
	stack.add_child(_outer_legend)
	_outer_legend.hide()
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	stack.add_child(body)

	_surface = MapSurface.new()
	_surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surface.station_info.connect(_station_info)
	_surface.entrance_info.connect(_entrance_info)
	_surface.entrance_picked.connect(_map_entrance_picked)
	_surface.entrance_activated.connect(_use_entrance)
	body.add_child(_surface)
	_build_evidence_card()
	_build_entrance_dock(body)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	stack.add_child(bottom)
	_details = _label("", 13, TEXT)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bottom.add_child(_details)
	_train_legend = _label("◆ Поезда в игре", 12, MUTED)
	bottom.add_child(_train_legend)
	bottom.add_child(_label("● Вы", 12, PLAYER))
	_footer_help = _label("Колесо: масштаб · Перетащи карту", 12, MUTED)
	bottom.add_child(_footer_help)
	bottom.add_child(audio_control)
	_station_info("")
	_load_network()
	_load_evidence()
	var outer_path := CITY_SOURCE if FileAccess.file_exists(CITY_SOURCE) else OUTER_SOURCE
	if not _outer_configured and FileAccess.file_exists(outer_path):
		var outer: Variant = JSON.parse_string(FileAccess.get_file_as_string(outer_path))
		if outer is Dictionary:
			_outer_lines = outer.get("lines", [])
			_outer_stops = outer.get("stations", [])
	_load_outer()
	if _shorelines.is_empty() and FileAccess.file_exists(LAND_SOURCE):
		var shoreline: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAND_SOURCE))
		if shoreline is Dictionary:
			set_shorelines(shoreline.get("rings", []))
	else:
		_surface.shorelines = _shorelines
		_minimap.chart.ink.shorelines = _shorelines
	_place_minimap()
	_refresh_location()

func _place_minimap() -> void:
	var view_size := get_viewport().get_visible_rect().size
	_ui_scale = MapText.scale_for(view_size)
	_minimap.place(view_size, _reserve_top_left)
	if not is_instance_valid(_entrance_dock):
		return
	var edge := roundf(18.0 * _ui_scale)
	_overlay.offset_left = edge
	_overlay.offset_top = edge
	_overlay.offset_right = -edge
	_overlay.offset_bottom = -edge
	for side in ["top", "left", "bottom", "right"]:
		_surface_margin.add_theme_constant_override("margin_" + side, roundi(10.0 * _ui_scale))
	_entrance_dock.custom_minimum_size.x = clampf(view_size.x * 0.29, 215.0 * _ui_scale, 340.0 * _ui_scale)
	_evidence_card.offset_left = -304.0 * _ui_scale
	_evidence_card.offset_right = -12.0 * _ui_scale
	_evidence_card.offset_top = 34.0 * _ui_scale
	_evidence_card.offset_bottom = 34.0 * _ui_scale
	_surface.set_ui_scale(_ui_scale)
	if is_instance_valid(_footer_help):
		_footer_help.visible = view_size.x >= 970.0
	_fleet_page.place(_catalog_view_size(), _ui_scale)
	_scale_control_tree(_overlay)

func _build_map_tabs(pages: VBoxContainer) -> void:
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 7)
	pages.add_child(nav)
	var title := _label("Карта метро", 18, TEXT)
	title.add_theme_font_override("font", Glass.title())
	nav.add_child(title)
	_map_tab = _button("Карта", _show_fleet_catalog.bind(false))
	_map_tab.name = "MapTab"
	_map_tab.toggle_mode = true
	_map_tab.set_pressed_no_signal(true)
	nav.add_child(_map_tab)
	_fleet_tab = _button("Составы", _show_fleet_catalog.bind(true))
	_fleet_tab.name = "FleetTab"
	_fleet_tab.toggle_mode = true
	nav.add_child(_fleet_tab)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(space)
	nav.add_child(_button("Закрыть · M", _close))

func set_fleet_assignments(assignments: Dictionary) -> void:
	_fleet_assignments = assignments.duplicate(true)


func _show_fleet_catalog(show_catalog: bool) -> void:
	if show_catalog:
		_entrance_search.release_focus()
		_fleet_page.assigned_routes = _fleet_assignments
		_fleet_page.build()
		_fleet_page.place(_catalog_view_size(), _ui_scale)
		_scale_control_tree(_fleet_page)
	_fleet_page.visible = show_catalog
	_map_page.visible = not show_catalog
	_fleet_tab.set_pressed_no_signal(show_catalog)
	_map_tab.set_pressed_no_signal(not show_catalog)

func _catalog_view_size() -> Vector2:
	var viewport := get_viewport()
	if viewport is Window:
		return Vector2((viewport as Window).size)
	return viewport.get_visible_rect().size

func _scale_control_tree(node: Node) -> void:
	if node is Control:
		if node.has_meta("font_dp"):
			node.add_theme_font_size_override("font_size", _px(int(node.get_meta("font_dp"))))
		if node is Button:
			node.custom_minimum_size = Vector2.ONE * roundf(32.0 * _ui_scale)
			for state in ["normal", "hover"]:
				var frame: StyleBox = node.get_theme_stylebox(state)
				if node.has_theme_stylebox_override(state):
					frame.content_margin_left = 9.0 * _ui_scale
					frame.content_margin_right = 9.0 * _ui_scale
		if node.has_meta("min_width_dp"):
			node.custom_minimum_size.x = roundf(float(node.get_meta("min_width_dp")) * _ui_scale)
	for child in node.get_children():
		_scale_control_tree(child)

func _px(design_px: int) -> int:
	return MapText.pixels(design_px, _ui_scale)

func _set_font(control: Control, design_px: int) -> void:
	control.set_meta("font_dp", design_px)
	control.add_theme_font_size_override("font_size", _px(design_px))

func _load_network() -> void:
	_surface.load_network(_lines, _stops)
	_minimap.chart.load_network(_surface.routes, _surface.stations)
	_surface.set_route_ribbons(_minimap.chart.ink.ribbons)
	_load_trains()
	_refresh_station_count()
	for badge in _route_legend.get_children():
		_route_legend.remove_child(badge)
		badge.queue_free()
	for line: Dictionary in _lines:
		var route := str(line.get("id",""))
		if route.is_empty():
			continue
		var color: Color = _surface.route_colors.get(route, MUTED)
		_add_route_badge(_route_legend, "S" if route == "GS" else route, str(line.get("name", route)), color)
	_update_evidence_card()

func _add_route_badge(legend: HBoxContainer, words: String, description: String, color: Color) -> void:
	var badge := Label.new()
	badge.text = words
	badge.tooltip_text = description
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.set_meta("min_width_dp", 20)
	badge.custom_minimum_size.x = roundf(20.0 * _ui_scale)
	_set_font(badge, 13)
	badge.add_theme_color_override("font_color", Color("#14212a") if color.get_luminance() > 0.4 else Color.WHITE)
	var frame := _style(color, color, 3)
	frame.content_margin_left = 3.0
	frame.content_margin_right = 3.0
	badge.add_theme_stylebox_override("normal", frame)
	legend.add_child(badge)

func _load_evidence() -> void:
	var retained_id := str(_selected_entrance.row.get("id", "")) if _selected_entrance != null else ""
	var displayed: Array = []
	for row: Variant in _entrances:
		if not row is Dictionary: continue
		var id := String(row.get("id",""))
		var note := String(Evidence.STREET_LIFT_REFERENCES.get(id,""))
		var playable := _walkable_entrance_ids.has(id)
		if note.is_empty() and (not _wayfinding_only or playable):
			displayed.append(row)
		elif not _wayfinding_only or _show_reference_entrances:
			var reference: Dictionary = row.duplicate()
			reference["not_modeled"] = true
			if not note.is_empty(): reference["lift_reference_note"] = note
			displayed.append(reference)
	_surface.entrance_title = _entrance_title()
	_surface.load_entrances(displayed)
	_entrance_toggle.visible = not _surface.entrances.is_empty()
	_entrance_toggle.tooltip_text = "Игровые входы отмечены цветом, справочные точки MTA серым" if _wayfinding_only else "Показать официальные точки входов при приближении карты"
	_entrance_list_toggle.visible = _wayfinding_only or _entrance_toggle.visible
	_entrance_list_toggle.text = "%s · %d" % [_entrance_title(), _surface.entrances.size()]
	_selected_entrance = null
	if not retained_id.is_empty():
		for dot: EntranceDot in _surface.entrances:
			if str(dot.row.get("id", "")) == retained_id:
				_selected_entrance = dot
				_surface.selected_entrance = dot
				break
		if _wayfinding_only and (_selected_entrance == null or _selected_entrance.row.get("not_modeled",false)):
			_minimap.chart.set_goal(Vector2.INF)
			set_fast_travel_status("")
	_filter_entrance_list(true)
	_update_evidence_card()

func _toggle_entrances(enabled: bool) -> void:
	_surface.set_entrances_visible(enabled)

func _build_entrance_dock(body: HBoxContainer) -> void:
	_entrance_dock = PanelContainer.new()
	_entrance_dock.add_theme_stylebox_override("panel", Glass.pane(Glass.NESTED,Glass.EDGE,11))
	body.add_child(_entrance_dock)
	var padding := MarginContainer.new()
	for edge in ["left","top","right","bottom"]:
		padding.add_theme_constant_override("margin_" + edge, 9)
	_entrance_dock.add_child(padding)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	padding.add_child(stack)
	var title := HBoxContainer.new()
	stack.add_child(title)
	_entrance_count = _label("Входы MTA", 16, TEXT)
	_entrance_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(_entrance_count)
	title.add_child(_button("Свернуть", _toggle_entrance_dock))
	_entrance_search = LineEdit.new()
	_entrance_search.placeholder_text = "Станция, линия, тип входа или ID"
	_entrance_search.clear_button_enabled = true
	_set_font(_entrance_search, 14)
	_entrance_search.text_changed.connect(func(_query: String): _filter_entrance_list())
	stack.add_child(_entrance_search)
	_entrance_filter = CheckButton.new()
	_entrance_filter.text = "Только выбранная станция"
	_entrance_filter.disabled = true
	_set_font(_entrance_filter, 14)
	_entrance_filter.toggled.connect(func(_only_station: bool): _filter_entrance_list())
	stack.add_child(_entrance_filter)
	_entrance_references = CheckButton.new()
	_entrance_references.text = "Несмоделированные точки MTA"
	_entrance_references.visible = _wayfinding_only
	_set_font(_entrance_references,14)
	_entrance_references.toggled.connect(_show_mta_reference_entrances)
	stack.add_child(_entrance_references)
	_entrance_list = ItemList.new()
	_entrance_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_set_font(_entrance_list, 14)
	_entrance_list.add_theme_constant_override("v_separation", 5)
	_entrance_list.item_selected.connect(_entrance_list_select)
	_entrance_list.item_clicked.connect(_entrance_list_click)
	_entrance_list.item_activated.connect(_entrance_list_use)
	stack.add_child(_entrance_list)
	_entrance_description = _wrapped_label("", 12, TEXT, 3)
	stack.add_child(_entrance_description)
	var actions := HBoxContainer.new()
	stack.add_child(actions)
	_entrance_focus_button = _button("Отметить", _focus_entrance)
	actions.add_child(_entrance_focus_button)
	_entrance_travel_button = _button("", _press_entrance_travel)
	_entrance_travel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entrance_travel_button.disabled = true
	actions.add_child(_entrance_travel_button)
	_update_entrance_travel_label()
	_entrance_travel_status = _wrapped_label("", 12, Color("#f1d48b"), 3)
	_entrance_travel_status.hide()
	stack.add_child(_entrance_travel_status)
	_entrance_dock.hide()
	_place_minimap()

func _update_entrance_travel_label() -> void:
	_entrance_travel_button.text = "Переместиться к выходу" if _wayfinding_only else "На улицу к входу"
	_entrance_travel_button.tooltip_text = ""


func _show_mta_reference_entrances(visible: bool) -> void:
	_show_reference_entrances = visible
	_load_evidence()


func _toggle_entrance_dock() -> void:
	_entrance_dock.visible = not _entrance_dock.visible
	if _entrance_dock.visible:
		_filter_entrance_list(true)
	_update_evidence_card()

func _filter_entrance_list(restore_selected := false) -> void:
	if not _entrance_dock.visible:
		return
	_entrance_list.clear()
	var stop := _surface.select_stop()
	var query := _entrance_search.text.strip_edges().to_lower()
	var terms := query.split(" ", false)
	var route_search := query.to_upper()
	var match_route := _surface.route_colors.has(route_search)
	var chosen := -1
	for dot in _surface.entrances:
		if _entrance_filter.button_pressed and stop != null:
			if MapSurface._key(dot.row.get("complex")) != stop.complex_id and MapSurface._key(dot.row.get("stop_id")) != stop.id:
				continue
		var matches := dot.route_names.has(route_search) if match_route else true
		if not match_route:
			for term in terms:
				if not dot.search_text.contains(term):
					matches = false
					break
		if not matches:
			continue
		var caption := _surface.entrance_caption(dot,_entrance_filter.button_pressed)
		var index := _entrance_list.add_item(caption)
		_entrance_list.set_item_metadata(index, dot)
		var id := str(dot.row.get("id",""))
		_entrance_list.set_item_tooltip(index, "%s
%.6f, %.6f
MTA · %s" %
			[_surface.entrance_caption(dot), float(dot.row.lat), float(dot.row.lon), id])
		if _selected_entrance == dot:
			chosen = index
	_entrance_count.text = "%s · %d" % [_entrance_title(), _entrance_list.item_count]
	if chosen >= 0:
		_entrance_list.select(chosen)
		if restore_selected:
			_entrance_list.ensure_current_is_visible()
	_update_entrance_details()

func _entrance_list_select(index: int) -> void:
	var dot := _entrance_list.get_item_metadata(index) as EntranceDot
	if _selected_entrance != dot:
		set_fast_travel_status("")
	_selected_entrance = dot
	_surface.selected_entrance = _selected_entrance
	if _wayfinding_only and _selected_entrance.row.get("not_modeled",false):
		_minimap.chart.set_goal(Vector2.INF)
	_surface.queue_redraw()
	_update_entrance_details()

func _entrance_list_use(index: int) -> void:
	_entrance_list_select(index)
	_travel_selected_entrance()

func _entrance_list_click(index: int, _at: Vector2, mouse_button: int) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT and opened:
		_entrance_list_use(index)

func _map_entrance_picked(dot: EntranceDot) -> void:
	if _selected_entrance != dot:
		set_fast_travel_status("")
	_selected_entrance = dot
	if _wayfinding_only:
		_entrance_dock.show()
		_entrance_filter.set_pressed_no_signal(false)
		_entrance_search.text = ""
		_filter_entrance_list(true)
		if dot.row.get("not_modeled",false):
			_minimap.chart.set_goal(Vector2.INF)
			_update_entrance_details()
		else:
			_use_entrance(dot)
		return
	if not _entrance_travel.is_valid():
		_update_entrance_details()
		return
	_entrance_dock.show()
	_entrance_filter.set_pressed_no_signal(false)
	_entrance_search.text = ""
	_filter_entrance_list(true)
	_update_evidence_card()
	_use_entrance(dot)

func _update_entrance_details() -> void:
	var reference := _selected_entrance == null or bool(_selected_entrance.row.get("not_modeled",false))
	_entrance_focus_button.disabled = reference
	if _wayfinding_only:
		var can_travel := not _selected_fast_travel_exit_id().is_empty()
		_entrance_travel_button.disabled = not can_travel
		if can_travel:
			_entrance_travel_button.tooltip_text = "Быстрое перемещение на улицу к выбранному выходу"
		elif _selected_entrance == null:
			_entrance_travel_button.tooltip_text = "Выбери игровой выход"
		else:
			_entrance_travel_button.tooltip_text = "Для этой точки перемещение недоступно"
	else:
		_entrance_travel_button.disabled = reference or not _entrance_travel.is_valid()
	if _selected_entrance == null:
		_entrance_description.tooltip_text = ""
		if _wayfinding_only and _entrance_list.item_count == 0:
			_entrance_description.text = "Карта показывает только входы, доступные пешком в игре."
		else:
			_entrance_description.text = "Выбери вход в списке или на карте."
		return
	var dot := _selected_entrance
	var lift_note := String(dot.row.get("lift_reference_note",""))
	if not lift_note.is_empty():
		_entrance_description.text = "Лифт · не смоделирован\n" + lift_note
		_entrance_description.tooltip_text = "Запись MTA · %s\n%.7f, %.7f" % [
			dot.row.id, float(dot.row.lat), float(dot.row.lon)]
		return
	_entrance_description.text = "%s
%.5f, %.5f" % [
		_surface.entrance_caption(dot), float(dot.row.lat), float(dot.row.lon)]
	if _wayfinding_only and _surface.position_dot.show_player:
		var metres := dot.point.distance_to(_surface.position_dot.map_position)*1000.0
		_entrance_description.text += "\n%d м по прямой" % roundi(metres)
	_entrance_description.tooltip_text = "Запись MTA · " + str(dot.row.get("id", ""))
	if is_finite(dot.ground): _entrance_description.tooltip_text += "\nРельеф %.1f м NAVD88" % dot.ground

func _focus_entrance() -> void:
	if _selected_entrance != null:
		if _wayfinding_only: _use_entrance(_selected_entrance)
		else: _surface.focus_entrance(_selected_entrance)

func _selected_fast_travel_exit_id() -> String:
	if _selected_entrance == null: return ""
	var row := _selected_entrance.row
	if row.get("not_modeled",false) or row.get("exit_allowed",false)!=true: return ""
	var id := str(row.get("id",""))
	return id if _walkable_entrance_ids.has(id) else ""


func _press_entrance_travel() -> void:
	if not _wayfinding_only:
		_travel_selected_entrance()
		return
	if not opened or not _entrance_dock.visible: return
	var id := _selected_fast_travel_exit_id()
	if id.is_empty(): return
	set_fast_travel_status("")
	exit_fast_travel_requested.emit(id)


func _travel_selected_entrance() -> void:
	if _selected_entrance != null:
		_use_entrance(_selected_entrance)

func _use_entrance(dot: EntranceDot) -> void:
	if not opened or dot.row.get("not_modeled",false): return
	if _wayfinding_only:
		if not _walkable_entrance_ids.has(str(dot.row.get("id", ""))): return
		_selected_entrance = dot
		_surface.focus_entrance(dot)
		_minimap.chart.set_goal(dot.point)
		_update_entrance_details()
		_update_evidence_card()
		return
	if not _entrance_travel.is_valid(): return
	var spawned: Variant = _entrance_travel.call(dot.row.duplicate())
	if spawned == true:
		_surface.focus_entrance(dot)
		set_open(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_entrance_description.text = "Не удалось поставить игрока у этой точки. Выбери соседний вход."

func _build_evidence_card() -> void:
	_evidence_card = PanelContainer.new()
	_evidence_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_evidence_card.add_theme_stylebox_override("panel", Glass.pane(Glass.NESTED,Glass.EDGE,11))
	_surface.add_child(_evidence_card)
	_evidence_card.anchor_left = 1.0
	_evidence_card.anchor_right = 1.0
	_evidence_card.offset_left = -304.0
	_evidence_card.offset_right = -12.0
	_evidence_card.offset_top = 34.0
	_evidence_card.offset_bottom = 34.0
	var padding := MarginContainer.new()
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left","top","right","bottom"]:
		padding.add_theme_constant_override("margin_" + edge, 9)
	_evidence_card.add_child(padding)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	padding.add_child(column)

	_evidence_title = _wrapped_label("", 15, TEXT, 2)
	_evidence_status = _wrapped_label("", 12, MUTED, 1)
	_evidence_detail = _wrapped_label("", 12, MUTED, 3)
	_evidence_sources = _wrapped_label("", 11, MUTED, 2)
	_evidence_exits = _wrapped_label("", 12, Color("#abd8dc"), 6)
	_evidence_note = _wrapped_label("Расстояние по прямой от метки станции. Это не план подземных проходов.", 11, MUTED, 3)
	for label in [_evidence_title,_evidence_status,_evidence_detail,_evidence_sources,_evidence_exits,_evidence_note]:
		column.add_child(label)
	_evidence_card.hide()

func _wrapped_label(words: String, size: int, color: Color, lines: int) -> Label:
	var label := _label(words, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.max_lines_visible = lines
	return label

func _update_evidence_card() -> void:
	var stop := _surface.select_stop()
	if _entrance_dock.visible or stop == null or (_profiles.is_empty() and _surface.entrances.is_empty()):
		_evidence_card.hide()
		return
	_evidence_card.show()
	_evidence_title.text = stop.name
	var profile: Dictionary = _profiles.get(stop.id, {})
	var confidence := str(profile.get("confidence", "")).to_lower()
	match confidence:
		"documented_layout":
			_evidence_status.text = "Публичная планировка сверена"
			_evidence_status.add_theme_color_override("font_color", Color("#a3e4c9"))
		"public_layout_note":
			_evidence_status.text = "Публичные уровни сверены"
			_evidence_status.add_theme_color_override("font_color", Color("#a3e4c9"))
		"public_photo", "medium", "partial":
			_evidence_status.text = "Частично сверено по публичным фото"
			_evidence_status.add_theme_color_override("font_color", Color("#f1d48b"))
		"official_structure":
			_evidence_status.text = "Тип станции из реестра MTA · модель условная"
			_evidence_status.add_theme_color_override("font_color", MUTED)
		"historical_public":
			_evidence_status.text = "Есть историческое описание · без обмеров"
			_evidence_status.add_theme_color_override("font_color", Color("#f1d48b"))
		"reference_only":
			_evidence_status.text = "Есть только общие референсы"
			_evidence_status.add_theme_color_override("font_color", MUTED)
		_:
			_evidence_status.text = "Внутренний план не подтверждён"
			_evidence_status.add_theme_color_override("font_color", MUTED)

	_evidence_detail.text = str(profile.get("detail", "")).strip_edges()
	var level: Dictionary = profile.get("public_vertical", {})
	var measured: Array = level.get("vertical_values", [])
	var available_depth := PackedStringArray()
	for height: Dictionary in measured:
		if height.get("feature","") != "passenger_platform_deck": continue
		if not height.has("offset_ft"): continue
		available_depth.append("Платформа: %.1f м от улицы по опубликованным данным." % (float(height["offset_ft"])*.3048))
	if not available_depth.is_empty():
		_evidence_detail.text += "\n"+" ".join(available_depth)
	elif confidence != "public_layout_note" and int(level.get("public_platform_levels",0)) > 1:
		_evidence_detail.text += "\nПодтверждена многоуровневая станция."
	_evidence_detail.visible = not _evidence_detail.text.is_empty()
	var sources := _source_names(profile.get("sources", []))
	_evidence_sources.text = "Источники: " + ", ".join(sources)
	_evidence_sources.visible = not sources.is_empty()
	var exit_names := PackedStringArray()
	for dot in _surface.nearest_entrances():
		var meters := roundi(dot.point.distance_to(stop.point) * 1000.0)
		var name := dot.name if not dot.name.is_empty() else _surface.entrance_kind(dot.kind)
		var ada := " · ADA" if dot.accessible else " · Лифт" if _surface.entrance_kind(dot.kind) == "Лифт" else ""
		if dot.row.has("lift_reference_note"): ada += " · справочно"
		exit_names.append("%s · %d м%s" % [name, meters, ada])
	_evidence_exits.text = "Ближайшие входы MTA
" + "
".join(exit_names) if not exit_names.is_empty() else "Нет загруженных входов MTA для этой станции."

func _source_names(raw: Variant) -> PackedStringArray:
	var labels := PackedStringArray()
	var values: Array = raw if raw is Array else [raw]
	for source in values:
		var label := ""
		var url := ""
		if source is Dictionary:
			label = str(source.get("label", "")).strip_edges()
			url = str(source.get("url", "")).strip_edges()
		elif source is String:
			url = source.strip_edges()
		if label.is_empty():
			if url.begins_with("https://") or url.begins_with("http://"):
				label = url.get_slice("/", 2).trim_prefix("www.")
			else:
				label = url
		if not label.is_empty() and not labels.has(label):
			labels.append(label)
	return labels

func _process(delta: float) -> void:
	if _heading.is_valid():
		var yaw := float(_heading.call())
		if is_finite(yaw):
			if _minimap.visible:
				_minimap.chart.set_heading(lerp_angle(_minimap.chart.heading,yaw,1.0-exp(-14.0*delta)))
				_minimap.queue_redraw()
			elif opened:
				_surface.position_dot.heading_arrow = true
				_surface.position_dot.screen_heading = -yaw
				_surface.position_dot.queue_redraw()
	_next_location -= delta
	if _next_location > 0.0:
		return
	_next_location = 0.08
	_refresh_location()

func _refresh_location() -> void:
	var geo: Variant = _locate.call() if _locate.is_valid() else null
	var point := MapSurface._read_geo(geo)
	var has_location := point.is_finite()
	if opened:
		_surface.set_player(point)
		_my_location.disabled = not has_location
	var minimap_was_visible := _minimap.visible
	_minimap.visible = not opened and has_location and not _surface.routes.is_empty()
	if _minimap.visible:
		_minimap.chart.center_at(MapSurface.geo_to_map(point))
		if not minimap_was_visible:
			_minimap.chart.markers.queue_redraw()

func _exit_tree() -> void:
	if opened:
		Input.mouse_mode = _restore_mouse

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_M and not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		if opened and _entrance_search.has_focus():
			return
		set_open(not opened)
	elif key == KEY_ESCAPE and opened:
		_close()
	else:
		return
	get_viewport().set_input_as_handled()

func set_open(show_map: bool) -> void:
	if opened == show_map or not is_instance_valid(_overlay):
		return
	opened = show_map
	_overlay.visible = opened
	if opened:
		_show_fleet_catalog(false)
		_restore_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_surface.train_markers.queue_redraw()
	else:
		_entrance_search.release_focus()
		set_fast_travel_status("")
		Input.mouse_mode = _restore_mouse
	_next_location = 0.0
	_process(0.0)
	map_open_changed.emit(opened)

func remember_mouse_mode(mode: int) -> void:
	_restore_mouse = mode

func open_overview() -> void:
	if not is_instance_valid(_surface):
		return
	_entrance_dock.hide()
	_update_evidence_card()
	_surface.fit_network()
	set_open(true)
	_show_fleet_catalog(false)

func _close() -> void:
	set_open(false)

func _fit() -> void:
	_surface.fit_network()

func _center_player() -> void:
	_surface.center_on_player()

func _zoom_in() -> void:
	_surface.zoom_at(_surface.size * 0.5, 1.18)

func _zoom_out() -> void:
	_surface.zoom_at(_surface.size * 0.5, 1.0 / 1.18)

func _station_info(details: String) -> void:
	_details.text = "Щёлкни по станции, чтобы увидеть линии" if details.is_empty() else details
	_selected_entrance = null
	set_fast_travel_status("")
	_entrance_filter.disabled = _surface.select_stop() == null
	if _entrance_filter.disabled:
		_entrance_filter.set_pressed_no_signal(false)
	_filter_entrance_list()
	_update_evidence_card()

func _entrance_info(details: String) -> void:
	_details.text = details

func _label(words: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	_set_font(label, size + 2)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2.ONE * roundf(32.0 * _ui_scale)
	_set_font(button, 15)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, TEXT)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var frame := Glass.button(state).duplicate() as StyleBoxFlat
		if state != "focus":
			frame.content_margin_left = 9.0 * _ui_scale
			frame.content_margin_right = 9.0 * _ui_scale
		button.add_theme_stylebox_override(state,frame)
	button.pressed.connect(action)
	return button

func _style(fill: Color, outline: Color, radius: int) -> StyleBoxFlat:
	return Glass.pane(fill,outline,radius)
