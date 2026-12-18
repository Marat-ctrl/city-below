extends Node3D
## Walkable transfers. Documented public level orders do not set survey elevations.
## Finish references, not plans: https://commons.wikimedia.org/wiki/File:Dey_Street_Concourse_(27618340356).jpg
## https://www.nytransitmuseum.org/wp-content/uploads/2023/09/Deep-Dive-IND-Tour-Backgrounder.pdf#page=12

const StationSigns := preload("res://scripts/manhattan/station_kit.gd")
const GUIDE_FAR := 48.0
const GUIDE_WIDTH := 2.46
const GUIDE_HEIGHT := .43
const DARK_GLYPHS := ["N","Q","R","W","G","L"]

const HALF_WIDTH := 1.46
const HEIGHT := 2.75
const LANDING := 1.25
const GRADE := .095
const APPROACH := 4.75
const MAX_FLIGHT_GRADE := .44
const WALL_TOE := .105
const END_RECESS := .74
const LEVELS := {
    # Western mezzanines and public escalators, MTA asset inventory.
    "127|725": ["127","split","escalator"],
    "725|902": ["902","split","escalator"],
    "725|A27": ["A27","split","escalator"],
    "725|R16": ["R16","split","escalator"],
    "631|723": ["631","sloped","stairs"],
    "631|901": ["901","split","stairs"],
    "723|901": ["901","split","escalator"],
    "635|L03": ["635","split","escalator"],
    "L03|R20": ["R20","split","escalator"],
    "A32|D20": ["A32","split","escalator"],
    "A12|D13": ["A12","split","escalator"],
    "D17|R17": ["R17","split","escalator"],
    "A31|L01": ["A31","split","stairs"],
    "D19|L02": ["D19","split","stairs"],
    "630|F11": ["630","split","escalator"],
    "637|D21": ["637","split","escalator"],
    # Shared upper mezzanine between lower public passenger levels.
    "142|R27": ["142","crest","escalator"],
    "229|A38": ["229","crest","stairs"],
}
const FINISH := {
    "floor": Color("#858178"), "tile": Color("#c9c7be"),
    "soffit": Color("#b1b3ae"), "steel": Color("#a09f98"), "trim": Color("#272c2f"),
    "lamp": Color("#fff5e8"), "step": Color("#5e5e58"), "step_edge": Color("#cba64a"),
    "escalator": Color("#5c686b"), "wayfinding": Color("#1b2326"),
    "portal": Color("#636c68"), "portal_edge": Color("#c4c7b9"),
    "threshold": Color("#a49d83")
}
const FINISH_SHADER := """
shader_type spatial;

uniform vec4 tint : source_color;
uniform vec2 module;
uniform float emission_strength = 0.05;
uniform bool wall_finish = false;
uniform bool tiled_bands = false;
uniform vec4 band_color : source_color;
uniform vec4 teal : source_color;
uniform vec4 ochre : source_color;
uniform vec4 blue : source_color;
uniform bool clip_street_shell = false;
uniform vec3 portal_origin;
uniform vec3 portal_out;
uniform vec2 portal_size;
varying vec3 shell_position;

void vertex() {
    shell_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float stripe(float y, float bottom, float top) {
    float edge = clamp(fwidth(y), 0.002, 0.03);
    return smoothstep(bottom - edge, bottom + edge, y)
        * (1.0 - smoothstep(top - edge, top + edge, y));
}

void fragment() {
    if (clip_street_shell) {
        vec3 eye = CAMERA_POSITION_WORLD - portal_origin;
        float eye_depth = dot(eye, portal_out);
        if (eye_depth > 0.02) {
            vec3 tile = shell_position - portal_origin;
            float tile_depth = dot(tile, portal_out);
            if (tile_depth > 0.006) {
                discard;
            }
            vec3 opening = mix(eye, tile, min(1.0, eye_depth / max(0.0001, eye_depth - tile_depth)));
            vec3 across = cross(vec3(0.0, 1.0, 0.0), portal_out);
            if (abs(dot(opening, across)) > portal_size.x + 0.005
                    || opening.y < -0.024 || opening.y > portal_size.y + 0.005) {
                discard;
            }
        }
    }
    float grout = 0.0;
    vec3 glaze = tint.rgb;
    if (wall_finish) {
        float height = UV2.x;
        glaze = mix(glaze, band_color.rgb, stripe(height, 2.125, 2.271));
        if (tiled_bands) {
            glaze = mix(glaze, teal.rgb, stripe(height, 1.957, 2.043));
            glaze = mix(glaze, ochre.rgb, stripe(height, 1.789, 1.875));
            glaze = mix(glaze, blue.rgb, stripe(height, 1.621, 1.707));
        }
    }
    if (module.x > 0.0) {
        vec2 units = UV / module;
        vec2 edge = min(fract(units), 1.0 - fract(units));
        vec2 aa = min(fwidth(units), vec2(0.35));
        vec2 gap = smoothstep(vec2(0.009), vec2(0.017) + aa * 0.49, edge);
        grout = (1.0 - gap.x * gap.y) * (1.0 - smoothstep(0.22, 0.46, max(aa.x, aa.y)));
        float variation = fract(dot(floor(units), vec2(0.5698, 0.7733)));
        ALBEDO = glaze * (0.958 + 0.042 * variation - 0.20 * grout);
    } else {
        ALBEDO = glaze;
    }
    ROUGHNESS = mix(0.72, 0.91, grout);
    EMISSION = ALBEDO * emission_strength;
}
"""

var _surfaces: Dictionary = {}
var _faces := PackedVector3Array()
var _points := PackedVector3Array()
var _world_origin := Vector3.ZERO
var _tiles: Shader
var _heading := "Transfer"
var _guide_count := 0
var _tile_bands := false
var _profile: Array[Vector3] = []
var _flight_material := ""
var _model_run := 0.0
var _fixture_index := 0
var _deck_origin := Vector3.ZERO
var _deck_heading := Vector3.FORWARD
var _wall_travel := Vector2.ZERO
var _portal_origin := Vector3.ZERO
var _portal_out := Vector3.ZERO


func build(a: Vector3, b: Vector3, title: String, kind: String = "schematic",
        a_out: Vector3 = Vector3.ZERO, b_out: Vector3 = Vector3.ZERO,
        recipe: Dictionary = {}, from_id: String = "", to_id: String = "") -> void:
    _world_origin = global_position
    _tile_bands = kind == "tile_bands"
    _fixture_index = 0
    _guide_count = 0
    set_meta("decorative_portals",0)
    _wall_travel = Vector2.ZERO
    _heading = title.strip_edges() if not title.strip_edges().is_empty() else "Transfer"
    var first_anchor := a - _world_origin
    var last_anchor := b - _world_origin
    _choose_profile(first_anchor.y,last_anchor.y,recipe,from_id,to_id)
    var a_direction := Vector3(a_out.x, 0, a_out.z).normalized()
    var b_direction := Vector3(b_out.x, 0, b_out.z).normalized()
    var first_stub := not a_direction.is_zero_approx()
    var last_stub := not b_direction.is_zero_approx()
    var core := _route(first_anchor + a_direction * APPROACH,
        last_anchor + b_direction * APPROACH, first_stub or last_stub,
        _required_run() if not _profile.is_empty() else -1.0)
    var route := PackedVector3Array()
    if first_stub:
        route.append(first_anchor)
    route.append_array(core)
    if last_stub:
        route.append(last_anchor)
    var spans := PackedFloat32Array()
    if _profile.is_empty():
        _grade_route(route, first_stub, last_stub)
    else:
        spans = _grade_profile(route,first_stub,last_stub)
    var first: Vector3 = route[0]
    var last: Vector3 = route[-1]
    var display_kind := "Schematic passage"
    if kind in ["outside", "out_of_system", "street", "street_transfer"]:
        display_kind = "Schematic street transfer"
    set_meta("layout", display_kind)
    _deck_origin = first
    _deck_heading = _flat_heading(first, route[1])
    var travelled := 0.0
    for i in range(route.size() - 1):
        var entry: Vector3 = route[i]
        var exit: Vector3 = route[i + 1]
        var direction := exit - entry
        direction.y = 0
        direction = direction.normalized()
        if i > 0:
            entry += direction * HALF_WIDTH
        if i + 1 < route.size() - 1:
            exit -= direction * HALF_WIDTH
        if spans.is_empty() or spans[i] <= 0.0:
            _leg(entry, exit, i == 0, i == route.size() - 2)
        else:
            _profile_leg(entry,exit,travelled,spans[i])
            travelled += spans[i]
        if i + 1 < route.size() - 1:
            _corner(route[i], route[i + 1], route[i + 2])
    var station_names: Dictionary = recipe.get("platform_names",{})
    var end_routes: Dictionary = recipe.get("platform_routes",{})
    var from_routes := _route_codes(String(end_routes.get(from_id,"")))
    var to_routes := _route_codes(String(end_routes.get(to_id,"")))
    var is_public_exit := kind in ["street","outside","out_of_system","street_transfer"]
    var first_name := String(station_names.get(from_id,"To platforms" if is_public_exit else "Platforms"))
    var last_name := String(station_names.get(to_id,_heading))
    if is_public_exit:
        var name := String(recipe.get("street_name","")).strip_edges()
        last_name = "Exit" if name.is_empty() else "Exit   " + name
    _wayfinding(first,route[1],last_name,first_name,to_routes,from_routes)
    _wayfinding(last,route[-2],first_name,last_name,from_routes,to_routes)
    var walk_through := bool(recipe.get("walk_through",false)) and not is_public_exit
    _portal_frame(first,route[1])
    if walk_through:
        _through_approach(first,route[1])
    else:
        _recess(first,route[1])
    if is_public_exit:
        # Keep the street approach open even though the rest of the staged shell is isolated.
        _portal_origin = last + _world_origin
        _portal_out = _flat_heading(route[-2],last)
    else:
        _portal_out = Vector3.ZERO
        _portal_frame(last,route[-2])
        if walk_through:
            _through_approach(last,route[-2])
        else:
            _recess(last,route[-2])
    set_meta("route_note","Documented levels / schematic layout" if not _profile.is_empty() else display_kind)
    _finish_meshes()


func walk_points() -> PackedVector3Array:
    return _points.duplicate()


func _choose_profile(from_y: float, to_y: float, recipe: Dictionary,
        from_id: String, to_id: String) -> void:
    _profile.clear()
    set_meta("level_order","schematic")
    if recipe.get("alignment","") != "documented_order" or recipe.get("source","").is_empty():
        return
    var key := "%s|%s" % [from_id,to_id] if from_id < to_id else "%s|%s" % [to_id,from_id]
    if not LEVELS.has(key):
        return
    var shape: Array = LEVELS[key]
    var from_named := from_id == String(shape[0])
    var variant := String(shape[1])
    var upper := from_y if from_named else to_y
    var lower := to_y if from_named else from_y
    # Never portray a documented high-to-low sequence in the wrong direction.
    if variant != "crest" and upper <= lower+.16:
        return
    _flight_material = shape[2]
    var markers: Array[Vector3] = []
    match variant:
        "crest":
            # South Ferry has two below-grade anchors and a higher common concourse.
            # Render the order, not the exact rises of specific escalator equipment.
            var middle := maxf(upper,lower)+2.25
            markers = [Vector3(0,upper,0),Vector3(.12,upper,0),Vector3(.38,middle,2),
                Vector3(.60,middle,0),Vector3(.86,lower,2),Vector3(1,lower,0)]
        "sloped":
            var intermediate := lerpf(upper,lower,.21)
            markers = [Vector3(0,upper,0),Vector3(.11,upper,0),Vector3(.57,intermediate,1),
                Vector3(.68,intermediate,0),Vector3(.91,lower,2),Vector3(1,lower,0)]
        _:
            var middle := lerpf(upper,lower,.49)
            markers = [Vector3(0,upper,0),Vector3(.12,upper,0),Vector3(.39,middle,2),
                Vector3(.58,middle,0),Vector3(.86,lower,2),Vector3(1,lower,0)]
    if from_named:
        _profile = markers
    else:
        _profile.append(Vector3(0,from_y,0))
        for i in range(markers.size()-2,-1,-1):
            _profile.append(Vector3(1.0-markers[i].x,markers[i].y,markers[i+1].z))
    set_meta("level_order","documented_order")
    set_meta("level_source",recipe["source"])
    set_meta("approximate_geometry",true)
    set_meta("level_variant",variant)


func _required_run() -> float:
    var run := 11.0
    for i in range(1,_profile.size()):
        var a := _profile[i-1]
        var b := _profile[i]
        var grade := GRADE if b.z == 1.0 else MAX_FLIGHT_GRADE
        run = maxf(run,absf(b.y-a.y)/(grade*(b.x-a.x)))
    return run


func _profile_height(at: float) -> float:
    var along := clampf(at,0.0,1.0)
    for i in range(1,_profile.size()):
        var b := _profile[i]
        if along <= b.x:
            var a := _profile[i-1]
            return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,along))
    return _profile[-1].y


func _grade_profile(route: PackedVector3Array, first_stub: bool, last_stub: bool) -> PackedFloat32Array:
    var spans := PackedFloat32Array()
    _model_run = 0.0
    for i in range(route.size()-1):
        var from := route[i]
        var to := route[i+1]
        var span := Vector2(to.x-from.x,to.z-from.z).length()
        span -= HALF_WIDTH if i>0 else 0.0
        span -= HALF_WIDTH if i+2<route.size() else 0.0
        if (i == 0 and first_stub) or (i+2 == route.size() and last_stub):
            span = 0.0
        spans.append(maxf(0.0,span))
        _model_run += spans[-1]
    var covered := 0.0
    for i in range(1,route.size()-1):
        covered += spans[i-1]
        route[i].y = _profile_height(covered/_model_run)
    return spans


func _profile_leg(a: Vector3, b: Vector3, covered: float, length: float) -> void:
    var heading := _flat_heading(a,b)
    var start := covered/_model_run
    var finish := (covered+length)/_model_run
    var at := a
    for i in range(1,_profile.size()):
        var marker := _profile[i]
        var w := minf(finish,marker.x)
        if w <= start+.000001:
            continue
        var advance := clampf(w*_model_run-covered,0.0,length)
        var goal := a+heading*advance
        goal.y = _profile_height(w)
        if advance >= length-.002:
            goal = b
        if at.distance_to(goal) > .004:
            if _points.is_empty() or _points[-1].distance_to(at+_world_origin)>.001:
                _points.append(at+_world_origin)
            _points.append(goal+_world_origin)
            _segment(at,goal,_flight_material if marker.z==2.0 else "")
            _flight_lamps(at,goal)
        at = goal
        start = w
        if advance >= length-.002:
            break


func _step_surfaces(a: Vector3, b: Vector3, flight: String) -> void:
    var forward := _flat_heading(a,b)
    var across := Vector3.UP.cross(forward)
    var span := Vector2(b.x-a.x,b.z-a.z).length()
    var steps := maxi(1,ceili(absf(b.y-a.y)/.16))
    var tread := span/steps
    var half := across*HALF_WIDTH
    var uv := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
    var metal := flight == "escalator"
    for i in steps:
        var start := a+forward*i*tread
        var finish := a+forward*(i+1)*tread
        start.y = lerpf(a.y,b.y,(i+.5)/steps)
        finish.y = start.y
        var lip := start if b.y>a.y else finish
        _quad("escalator" if metal else "step",[start-half,start+half,finish+half,finish-half],
            uv,Vector3.UP,false)
        var mark := minf(.039,tread*.24)
        var middle := lip+forward*(mark if b.y>a.y else -mark)
        var edge := Vector3.UP*.004
        _quad("step_edge" if metal or i==0 or i==steps-1 else "trim",
            [lip-half+edge,lip+half+edge,middle+half+edge,middle-half+edge],uv,Vector3.UP,false)
        var top := finish
        top.y = lerpf(a.y,b.y,minf(1.0,(i+1.5)/steps))
        var normal := -forward if b.y>a.y else forward
        _quad("escalator" if metal else "step",[finish-half,finish+half,top+half,top-half],uv,normal,false)
    var edge_height := lerpf(a.y,b.y,.5/steps)
    var bottom := Vector3(a.x,edge_height,a.z)
    _quad("escalator" if metal else "step",[a-half,a+half,bottom+half,bottom-half],
        uv,-forward if b.y>a.y else forward,false)


func _route(a: Vector3, b: Vector3, stubs: bool, explicit_run := -1.0) -> PackedVector3Array:
    var ab := Vector3(b.x - a.x, 0, b.z - a.z)
    var run := ab.length()
    var rise := absf(b.y - a.y)
    var heading := ab / run if run > .0001 else Vector3.FORWARD
    if run < .0001 and rise < .0001:
        b += heading * .12
        run = .12
    var need := rise / GRADE if explicit_run < 0 else explicit_run
    if (not stubs or run >= 4.3) and need <= maxf(run - 2 * LANDING - (2 * HALF_WIDTH if stubs else 0.0), .10):
        return PackedVector3Array([a, b])
    var side := Vector3.UP.cross(heading)
    var wing := maxf(4.8, (need + (7.0 if stubs else 4.0) * HALF_WIDTH + 2 * LANDING - run) * .5 + .25)
    if run >= 4.3:
        return PackedVector3Array([a, a + side * wing, Vector3(b.x, a.y, b.z) + side * wing, b])
    # The wider dogleg leaves walking space even when the anchors nearly coincide.
    var spur := 5.10
    var corner := a + side * wing
    var reach := Vector3(b.x, a.y, b.z) + heading * spur
    return PackedVector3Array([a, corner, corner + heading * (spur + run), reach, b])


func _grade_route(route: PackedVector3Array, first_stub: bool, last_stub: bool) -> void:
    if route.size() <= 2:
        return
    var lengths := PackedFloat32Array()
    var run := 0.0
    for i in range(route.size() - 1):
        var span := Vector2(route[i + 1].x - route[i].x, route[i + 1].z - route[i].z).length()
        span -= HALF_WIDTH if i > 0 else 0.0
        span -= HALF_WIDTH if i + 2 < route.size() else 0.0
        var ramp := span - minf(LANDING, span * .225) if i == 0 or i + 2 == route.size() else span
        if (i == 0 and first_stub) or (i + 2 == route.size() and last_stub):
            ramp = 0.0
        lengths.append(ramp)
        run += ramp
    var start := route[0].y
    var end := route[-1].y
    var travel := 0.0
    for i in range(1, route.size() - 1):
        travel += lengths[i - 1]
        route[i].y = lerpf(start, end, travel / run)


func _flat_heading(a: Vector3, b: Vector3) -> Vector3:
    var heading := b - a
    heading.y = 0
    return heading.normalized()


func _leg(a: Vector3, b: Vector3, first: bool, last: bool) -> void:
    var dir := _flat_heading(a, b)
    var length := Vector2(a.x - b.x, a.z - b.z).length()
    if length < .01:
        return
    var lead := minf(LANDING, length * .225) if first else 0.0
    var tail := minf(LANDING, length * .225) if last else 0.0
    var a1 := a + dir * lead
    var b1 := b - dir * tail
    var marks := PackedVector3Array([a, a1, b1, b])
    for i in range(3):
        var from := marks[i]
        var to := marks[i + 1]
        var span := Vector2(from.x - to.x, from.z - to.z).length()
        if span < .002:
            continue
        if _points.is_empty() or _points[-1].distance_to(from + _world_origin) > .001:
            _points.append(from + _world_origin)
        _points.append(to + _world_origin)
        _segment(from, to)
        _flight_lamps(from, to)


func _segment(a: Vector3, b: Vector3, flight: String = "") -> void:
    var direction := _flat_heading(a, b)
    var side := Vector3.UP.cross(direction)
    var width := side * HALF_WIDTH
    var al := a - width
    var ar := a + width
    var bl := b - width
    var br := b + width
    var roof := Vector3.UP * HEIGHT
    var run := Vector2(b.x - a.x, b.z - a.z).length()
    var deck_normal := (bl - al).cross(ar - al).normalized()
    _deck_polygon("soffit", [al + roof, bl + roof, br + roof, ar + roof], -deck_normal, true)
    var is_stepped := not flight.is_empty() and absf(a.y-b.y) >= .035
    if not is_stepped:
        _deck_polygon("floor", [al, ar, br, bl], deck_normal, true)
    else:
        _faces.append_array(PackedVector3Array([al,ar,br,al,br,bl]))
        _step_surfaces(a,b,flight)
    _wall_run(al,bl,side,0,is_stepped)
    _wall_run(ar,br,-side,1,is_stepped)
    for lateral in [-1, 1]:
        var rail: Vector3 = Vector3.UP * .91 + side * lateral * (HALF_WIDTH - .085)
        _beam("steel", a + rail, b + rail, .045, .044)
        var hand: Vector3 = Vector3.UP * .91 + side * lateral * (HALF_WIDTH - .041)
        for bracket in range(1, ceili(run / 2.55)):
            var point: Vector3 = a.lerp(b, float(bracket) / ceili(run / 2.55)) + hand
            _box("steel", point, Vector3(.104, .049, .045), direction)


func _wall_run(a: Vector3, b: Vector3, normal: Vector3, side: int, is_stepped := false) -> void:
    _wall(a,b,normal,_wall_travel[side],is_stepped)
    _wall_travel[side] += Vector2(b.x-a.x,b.z-a.z).length()


func _wall(a: Vector3, b: Vector3, normal: Vector3, travel: float, is_stepped := false) -> void:
    var run := Vector2(b.x-a.x,b.z-a.z).length()
    var roof := Vector3.UP*HEIGHT
    var toe := Vector3.DOWN*WALL_TOE
    # The toe backs the edge of each visual tread without changing the walk collider.
    var points := [a+toe,b+toe,b+roof,a+roof]
    var uv := [Vector2(travel,a.y-WALL_TOE),Vector2(travel+run,b.y-WALL_TOE),
        Vector2(travel+run,b.y+HEIGHT),Vector2(travel,a.y+HEIGHT)]
    _polygon("tile",points,uv,normal,false,[-WALL_TOE,-WALL_TOE,HEIGHT,HEIGHT])
    _faces.append_array(PackedVector3Array([a,b,b+roof,a,b+roof,a+roof]))
    var base := normal*.012+Vector3.UP*(.023 if is_stepped else .063)
    _beam("trim",a+base,b+base,.034,.222 if is_stepped else .116)


func _recess(anchor: Vector3, toward: Vector3) -> void:
    # The model is staged away from the stations. Close its ends beyond the walk markers.
    var direction := _flat_heading(anchor,toward)
    var side := Vector3.UP.cross(direction)*HALF_WIDTH
    var outer := anchor-direction*END_RECESS
    _deck_polygon("floor",[anchor-side,outer-side,outer+side,anchor+side],Vector3.UP,true)
    var roof := Vector3.UP*HEIGHT
    _deck_polygon("soffit",[anchor-side+roof,anchor+side+roof,outer+side+roof,outer-side+roof],
        Vector3.DOWN,true)
    _wall(anchor-side,outer-side,side.normalized(),-END_RECESS)
    _wall(anchor+side,outer+side,-side.normalized(),-END_RECESS)
    _wall(outer-side,outer+side,direction,0.0)


func _through_approach(anchor: Vector3, interior: Vector3) -> void:
    var out := _flat_heading(interior,anchor)
    if out.is_zero_approx(): return
    var across := Vector3.UP.cross(out)
    var bend := anchor+out*3.78
    var turn_from := bend-out*HALF_WIDTH
    var turn_to := bend+across*HALF_WIDTH
    var far := bend+across*2.85
    _segment(anchor,turn_from)
    _flight_lamps(anchor,turn_from)
    _corner(anchor,bend,far,false)
    _segment(turn_to,far)
    _flight_lamps(turn_to,far)
    _recess(far,turn_to)


func _corner(prev: Vector3, center: Vector3, next: Vector3, add_waypoint := true) -> void:
    var incoming := _flat_heading(prev, center)
    var onward := _flat_heading(center, next)
    var right_in := Vector3.UP.cross(incoming)
    var right_out := Vector3.UP.cross(onward)
    var enter := center - incoming * HALF_WIDTH
    var exit := center + onward * HALF_WIDTH
    var sides := []
    for turn: float in [-1.0, 1.0]:
        var wall_index := 0 if turn < 0.0 else 1
        var wall := PackedVector3Array([enter + right_in * HALF_WIDTH * turn])
        if incoming.cross(onward).y * turn < -.02:
            var bisect := (right_in + right_out).normalized()
            var extension := minf(3.30, HALF_WIDTH / maxf(.36, absf(bisect.dot(right_in))))
            wall.append(center + bisect * (extension * turn))
        wall.append(exit + right_out * HALF_WIDTH * turn)
        for i in range(wall.size() - 1):
            var start := wall[i]
            var finish := wall[i + 1]
            if start.distance_to(finish) > .002:
                var normal := _flat_heading(start, finish).cross(Vector3.UP)
                if normal.dot(center - (start + finish) * .5) < 0:
                    normal = -normal
                _wall_run(start,finish,normal,wall_index)
        sides.append(wall)
    var perimeter: PackedVector3Array = sides[0].duplicate()
    var right: PackedVector3Array = sides[1].duplicate()
    right.reverse()
    perimeter.append_array(right)
    for i in perimeter.size():
        var a := perimeter[i]
        var b := perimeter[(i + 1) % perimeter.size()]
        if a.distance_to(b) < .002:
            continue
        _pad_triangle(center,a,b)
    _lamp(center,incoming,1.36)
    if add_waypoint:
        _points.append(center + _world_origin)


func _pad_triangle(center: Vector3, a: Vector3, b: Vector3) -> void:
    _deck_polygon("floor",[center,a,b],Vector3.UP,true)
    var roof := Vector3.UP*HEIGHT
    _deck_polygon("soffit",[center+roof,a+roof,b+roof],Vector3.DOWN,true)


func _deck_polygon(key: String, points: Array, normal: Vector3, solid: bool) -> void:
    var across := Vector3.UP.cross(_deck_heading)
    var uv := []
    for point: Vector3 in points:
        var offset := point-_deck_origin
        uv.append(Vector2(offset.dot(across),offset.dot(_deck_heading)))
    _polygon(key,points,uv,normal,solid)


func _flight_lamps(a: Vector3, b: Vector3) -> void:
    var length := a.distance_to(b)
    if length < .68:
        return
    var count := maxi(1,ceili(length/4.8))
    var pitch := (b-a).normalized()
    for i in count:
        _lamp(a.lerp(b,(i+.5)/count),pitch,minf(1.66,length/count-.11))


func _lamp(at: Vector3, along: Vector3, length: float) -> void:
    var across := Vector3.UP.cross(along).normalized()
    var normal := along.cross(across).normalized()
    var ceiling := at+Vector3.UP*HEIGHT
    _box_faces("trim",ceiling-normal*.049,across*.115,normal*.047,along*length*.5)
    _box_faces("lamp",ceiling-normal*.105,across*.0695,normal*.017,along*(length-.09)*.5)
    _fixture_index += 1
    if _fixture_index%2 == 0:
        return
    var pool := SpotLight3D.new()
    pool.position = ceiling-Vector3.UP*.24
    pool.rotation.x = -PI/2.0
    pool.light_color = Color("#fff4e7")
    pool.light_energy = .64
    pool.light_specular = .10
    pool.spot_range = 5.9
    pool.spot_angle = 61.0
    pool.spot_angle_attenuation = .66
    pool.distance_fade_enabled = true
    pool.distance_fade_begin = 18.0
    pool.distance_fade_length = 11.0
    add_child(pool)


func _portal_frame(anchor: Vector3, interior: Vector3) -> void:
    var direction := _flat_heading(anchor,interior)
    if direction.is_zero_approx(): return
    var right := Vector3.UP.cross(direction)
    var at := anchor - direction*.19
    for side: int in [-1,1]:
        var jamb := at + right*(side*(HALF_WIDTH-.049))
        _box("portal",jamb + Vector3.UP*1.325,Vector3(.108,2.65,.152),direction)
        _box("portal_edge",jamb - right*(side*.059) + Vector3.UP*1.326,
            Vector3(.016,2.642,.094),direction)
    _box("portal",at + Vector3.UP*2.661,Vector3(HALF_WIDTH*2.0,.158,.15),direction)
    _box("portal_edge",at + Vector3.UP*2.591,Vector3(HALF_WIDTH*2.0-.17,.020,.132),direction)
    _box("threshold",anchor + direction*.068 + Vector3.UP*.004,
        Vector3(HALF_WIDTH*2.0-.23,.009,.202),direction)
    set_meta("decorative_portals",int(get_meta("decorative_portals",0))+1)


func _route_codes(value: String) -> Array[String]:
    var routes: Array[String] = []
    for token in value.replace("/"," ").replace(","," ").split(" ",false):
        var code := token.strip_edges().to_upper()
        if code in ["GS","FS","H"]: code = "S"
        if code in StationSigns.ROUTE_COLORS and code not in routes:
            routes.append(code)
            if routes.size() == 8: break
    return routes


func _wayfinding(from: Vector3, toward: Vector3, onward: String, reverse: String,
        onward_routes: Array[String], reverse_routes: Array[String]) -> void:
    var forward := _flat_heading(from,toward)
    if forward.is_zero_approx(): return
    var run := Vector2(toward.x-from.x,toward.z-from.z).length()
    var sign_at := minf(2.84,run*.72)
    var floor := _floor_below_sign(from.lerp(toward,sign_at/run))
    var center := floor + Vector3.UP*2.324
    var side := Vector3.UP.cross(forward)
    _box("wayfinding",center,Vector3(GUIDE_WIDTH,GUIDE_HEIGHT,.070),forward)
    _box("portal_edge",center+Vector3.UP*(GUIDE_HEIGHT*.5-.011),
        Vector3(GUIDE_WIDTH,.021,.075),forward)
    var bracket_base := center.y+GUIDE_HEIGHT*.5-.014
    var bracket_top := floor.y+HEIGHT+.020
    for x: float in [-.99,.99]:
        var hanger := center+side*x
        hanger.y = (bracket_base+bracket_top)*.5
        _box("portal",hanger,Vector3(.036,bracket_top-bracket_base,.038),forward)
    _guide_face(center-forward*.046,-forward,"↑   " + onward,onward_routes)
    _guide_face(center+forward*.046,forward,"↑   " + reverse,reverse_routes)


func _floor_below_sign(at: Vector3) -> Vector3:
    var floor := at
    var best := INF
    for i in range(1,_points.size()):
        var a := _points[i-1]-_world_origin
        var b := _points[i]-_world_origin
        var run := Vector2(b.x-a.x,b.z-a.z)
        if run.length_squared() < .00001: continue
        var offset := Vector2(at.x-a.x,at.z-a.z)
        var t := clampf(offset.dot(run)/run.length_squared(),0.0,1.0)
        var sample := a.lerp(b,t)
        var error := at.distance_squared_to(sample)
        if error < best:
            best = error
            floor.y = sample.y
    return floor


func _guide_face(center: Vector3, normal: Vector3, name: String, routes: Array[String]) -> void:
    var direction := Basis.looking_at(-normal,Vector3.UP)
    var title_height := .070 if not routes.is_empty() else .0
    var title := _text("PassageGuide",name,center+Vector3.UP*title_height,direction,.157,GUIDE_WIDTH-.17)
    title.set_meta("wayfinding",true)
    if routes.is_empty(): return
    for i in routes.size():
        var route := routes[i]
        var position := center+direction.x*((float(i)-(routes.size()-1)*.5)*.254)+Vector3.DOWN*.100
        var express := route in ["6X","7X","FX"]
        var slices := 4 if express else 16
        var ring: Array[Vector3] = [position]
        var uv: Array[Vector2] = [Vector2.ZERO]
        for j in slices + 1:
            var turn := TAU*j/float(slices)
            ring.append(position + (direction.x*cos(turn)+Vector3.UP*sin(turn))*.095)
            uv.append(Vector2.ONE)
        _polygon("route:" + str(StationSigns.ROUTE_COLORS[route]),ring,uv,normal,false)
        var code := route.left(1) if express else "SI" if route == "SI" else route
        var label := _text("PassageRoute",code,position+normal*.006,direction,.127,.146,
            Color("#161c1a") if route in DARK_GLYPHS else Color("#fffcf6"))
        label.set_meta("route_code",route)


func _text(prefix: String, copy: String, at: Vector3, basis: Basis, height: float,
        width: float, color := Color("#faf5eb")) -> Label3D:
    var label := Label3D.new()
    label.name = "%s%02d" % [prefix,_guide_count]
    _guide_count += 1
    label.text = copy
    label.transform = Transform3D(basis,at)
    var font := ThemeDB.get_fallback_font()
    label.font = font
    label.font_size = 60
    var pixels := font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1.0,label.font_size).x
    label.pixel_size = minf(height/label.font_size,width/maxf(pixels,1.0))
    label.modulate = color
    label.outline_size = 0
    label.double_sided = false
    label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    label.visibility_range_end = GUIDE_FAR
    label.visibility_range_end_margin = 4.0
    add_child(label)
    return label


func _box(key: String, at: Vector3, size: Vector3, forward: Vector3) -> void:
    var side := Vector3.UP.cross(forward)
    var basis := Basis(side, Vector3.UP, forward)
    var horizontal := basis.x * size.x * .5
    var vertical := basis.y * size.y * .5
    var depth := basis.z * size.z * .5
    _box_faces(key, at, horizontal, vertical, depth)


func _beam(key: String, from: Vector3, to: Vector3, width: float, height: float) -> void:
    var dir := (to - from).normalized()
    if dir.is_zero_approx():
        return
    var side := Vector3.UP.cross(dir).normalized()
    _box_faces(key, (from + to) * .5, side * width * .5,
        dir.cross(side) * height * .5, (to - from) * .5)


func _box_faces(key: String, at: Vector3, x: Vector3, y: Vector3, z: Vector3) -> void:
    var uv := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
    for side in [-1, 1]:
        var p: Vector3 = at + x * side
        _quad(key, [p-y-z, p-y+z, p+y+z, p+y-z] if side > 0
            else [p-y+z, p-y-z, p+y-z, p+y+z], uv, x.normalized() * side, false)
        p = at + y * side
        _quad(key, [p-x-z, p+x-z, p+x+z, p-x+z] if side > 0
            else [p-x+z, p+x+z, p+x-z, p-x-z], uv, y.normalized() * side, false)
        p = at + z * side
        _quad(key, [p+x-y, p-x-y, p-x+y, p+x+y] if side > 0
            else [p-x-y, p+x-y, p+x+y, p-x+y], uv, z.normalized() * side, false)


func _quad(key: String, quad: Array, uv: Array, normal: Vector3, solid: bool) -> void:
    _polygon(key, quad, uv, normal, solid)


func _polygon(key: String, polygon: Array, uv: Array, normal: Vector3, solid: bool,
        wall_height: Array = []) -> void:
    if not _surfaces.has(key):
        var mesh := SurfaceTool.new()
        mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
        _surfaces[key] = mesh
    var surface: SurfaceTool = _surfaces[key]
    var clockwise: bool = (polygon[1] - polygon[0]).cross(polygon[2] - polygon[0]).dot(normal) < 0
    for i in range(1, polygon.size() - 1):
        for index in ([0, i, i + 1] if clockwise else [0, i + 1, i]):
            surface.set_normal(normal)
            surface.set_uv(uv[index])
            if not wall_height.is_empty():
                surface.set_uv2(Vector2(wall_height[index],0.0))
            surface.add_vertex(polygon[index])
            if solid:
                _faces.append(polygon[index])


func _finish_meshes() -> void:
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true
    shape.set_faces(_faces)
    var body := StaticBody3D.new()
    body.name = "PassageCollision"
    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
    add_child(body)
    var mesh := ArrayMesh.new()
    for key in _surfaces:
        var surface: SurfaceTool = _surfaces[key]
        surface.set_material(_material(key))
        surface.commit(mesh)
    var instance := MeshInstance3D.new()
    instance.name = "PassageFinishes"
    instance.mesh = mesh
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)
    _surfaces.clear()
    _faces.clear()


func _material(key: String) -> Material:
    if _tiles == null:
        _tiles = Shader.new()
        _tiles.code = FINISH_SHADER
    var material := ShaderMaterial.new()
    material.shader = _tiles
    var is_route := key.begins_with("route:")
    var color: Color = Color(key.trim_prefix("route:")) if is_route else FINISH.get(key,Color("#a76b3d"))
    if key == "tile":
        material.set_shader_parameter("wall_finish",true)
        material.set_shader_parameter("tiled_bands",_tile_bands)
        material.set_shader_parameter("band_color",Color("#4c4256"))
        material.set_shader_parameter("teal",Color("#567570"))
        material.set_shader_parameter("ochre",Color("#9b7b54"))
        material.set_shader_parameter("blue",Color("#5c6c84"))
    material.set_shader_parameter("tint",color)
    if not _portal_out.is_zero_approx():
        material.set_shader_parameter("clip_street_shell",true)
        material.set_shader_parameter("portal_origin",_portal_origin)
        material.set_shader_parameter("portal_out",_portal_out)
        material.set_shader_parameter("portal_size",Vector2(HALF_WIDTH,HEIGHT))
    var module := Vector2(.42, .42) if key == "floor" else Vector2(.244, .244) if key == "tile" else Vector2.ZERO
    material.set_shader_parameter("module", module)
    material.set_shader_parameter("emission_strength",1.12 if key == "lamp" or is_route else .044)
    return material
