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
const MYRTLE_PAIR := "L17|M08"
const MYRTLE_RISE := 26.0*.3048
const MYRTLE_SOURCE := "https://data.ny.gov/resource/94fv-bak7.json?station_complex_mrn=630"
const PEEK_TAIL := 5.40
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
    "132|D19": ["132","cross_town","stairs"],
    "G06|G06-JZ": ["G06","archer_flight","escalator"],
    "629|629-45": ["629","lexington_flight","escalator"],
    "629|R11": ["629","split","escalator"],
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
uniform bool myrtle_tile = false;
uniform bool connector_stripes = false;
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
        if (myrtle_tile) {
            glaze = mix(glaze, band_color.rgb, stripe(height, 0.18, 0.283));
            glaze = mix(glaze, band_color.rgb, stripe(height, 1.18, 1.283));
        }
        if (tiled_bands) {
            glaze = mix(glaze, teal.rgb, stripe(height, 1.957, 2.043));
            glaze = mix(glaze, ochre.rgb, stripe(height, 1.789, 1.875));
            glaze = mix(glaze, blue.rgb, stripe(height, 1.621, 1.707));
        }
    }
    if (connector_stripes) {
        float along = mod(UV.x, 6.40);
        glaze = mix(glaze, blue.rgb, stripe(along, 0.24, 0.30));
        glaze = mix(glaze, teal.rgb, stripe(along, 0.66, 0.70));
        glaze = mix(glaze, ochre.rgb, stripe(along, 2.93, 2.97));
        glaze = mix(glaze, vec3(0.60, 0.13, 0.04), stripe(along, 3.04, 3.08));
        glaze = mix(glaze, blue.rgb, stripe(along, 4.77, 4.82));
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
var _east_connector := false
var _connector_stripe_side := 0
var _profile: Array[Vector3] = []
var _flight_material := ""
var _model_run := 0.0
var _fixture_index := 0
var _deck_origin := Vector3.ZERO
var _deck_heading := Vector3.FORWARD
var _wall_travel := Vector2.ZERO
var _myrtle_tile := false
var _myrtle_glazing := false
var _portal_origin := Vector3.ZERO
var _portal_out := Vector3.ZERO


func build(a: Vector3, b: Vector3, title: String, kind: String = "schematic",
        a_out: Vector3 = Vector3.ZERO, b_out: Vector3 = Vector3.ZERO,
        recipe: Dictionary = {}, from_id: String = "", to_id: String = "") -> void:
    _world_origin = global_position
    _tile_bands = kind in ["tile_bands","tiled_bands"]
    _east_connector = (from_id == "902" and to_id == "D16") or (from_id == "D16" and to_id == "902")
    _connector_stripe_side = 1 if from_id == "902" else 0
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
    var placement: PackedVector3Array = recipe.get("continuous_route",PackedVector3Array())
    var continuous := placement.size() >= 4
    var first_stub := continuous or not a_direction.is_zero_approx()
    var last_stub := continuous or not b_direction.is_zero_approx()
    var route := PackedVector3Array()
    if continuous:
        for point in placement: route.append(point-_world_origin)
    else:
        var core := _route(first_anchor+a_direction*APPROACH,last_anchor+b_direction*APPROACH,
            first_stub or last_stub,_required_run() if not _profile.is_empty() else -1.0)
        if first_stub: route.append(first_anchor)
        route.append_array(core)
        if last_stub: route.append(last_anchor)
    set_meta("continuous_world",continuous)
    var spans := PackedFloat32Array()
    var jamaica_mezzanine := continuous and bool(recipe.get("jamaica_mezzanine",false))
    var myrtle_mezzanines := continuous and _has_myrtle_flight(route,recipe)
    _myrtle_tile = myrtle_mezzanines
    if myrtle_mezzanines:
        set_meta("level_order","documented_order")
        set_meta("level_variant","myrtle_wyckoff_mezzanine")
        set_meta("level_source",MYRTLE_SOURCE)
        set_meta("approximate_geometry",true)
    elif jamaica_mezzanine:
        set_meta("level_order","documented_order")
        set_meta("level_variant","jamaica_mezzanine")
        set_meta("level_source",recipe.get("source",""))
        set_meta("approximate_geometry",true)
    elif continuous and recipe.has("bryant_passage"):
        _profile.clear()
        set_meta("level_order","documented_order")
        set_meta("level_variant",recipe.bryant_passage)
        set_meta("level_source",recipe.get("source",""))
        set_meta("approximate_geometry",true)
    elif continuous and recipe.get("west_fourth_mezzanine",false):
        set_meta("level_order","documented_order")
        set_meta("level_source",recipe.get("source",""))
        set_meta("level_variant","west_fourth_mezzanine")
        set_meta("approximate_geometry",true)
        _grade_route(route,true,true)
    elif continuous and recipe.has("times_square_passage"):
        _profile.clear()
        set_meta("level_order",recipe.get("alignment","public_reference"))
        set_meta("level_variant",recipe.times_square_passage)
        set_meta("level_source",recipe.get("source",""))
        set_meta("approximate_geometry",true)
    elif continuous and route.size()==6 and route[2].y < minf(first_anchor.y,last_anchor.y)-.5 and route[2].y == route[3].y:
        _profile.clear()
        set_meta("level_order","modeled underpass")
    elif _profile.is_empty():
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
            var measured_flight := myrtle_mezzanines and absf(absf(exit.y-entry.y)-MYRTLE_RISE)<.012
            var upper_level := maxf(first_anchor.y,last_anchor.y)
            _myrtle_glazing = myrtle_mezzanines and absf(entry.y-upper_level)<.012 and absf(exit.y-upper_level)<.012
            var flushing_flight: bool = recipe.get("times_guides",false) and "725" in [from_id,to_id] and absf(entry.y-exit.y)>6.
            _leg(entry, exit, i == 0, i == route.size() - 2,
                "escalator" if jamaica_mezzanine or measured_flight or flushing_flight else "stairs")
            _myrtle_glazing = false
            if measured_flight:
                var lower := exit.y<entry.y
                var ahead := "Lower mezzanine" if lower else "Upper mezzanine"
                var behind := "Upper mezzanine" if lower else "Lower mezzanine"
                var ahead_route := _route_codes("L" if lower else "M")
                var behind_route := _route_codes("M" if lower else "L")
                _wayfinding(entry,exit,ahead,behind,ahead_route,behind_route)
                _wayfinding(exit,entry,behind,ahead,behind_route,ahead_route)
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
    if _east_connector or recipe.get("times_guides",false):
        _connector_guides(route,first_name,last_name,from_routes,to_routes)
    var walk_through := bool(recipe.get("walk_through",false)) and not is_public_exit
    _portal_frame(first,route[1])
    if not continuous:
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
        if not continuous:
            if walk_through:
                _through_approach(last,route[-2])
            else:
                _recess(last,route[-2])
    if continuous:
        _seal_floor_joint(first,route[1])
        _seal_floor_joint(last,route[-2])
    var has_documented_levels := myrtle_mezzanines or recipe.has("bryant_passage") or not _profile.is_empty()
    set_meta("route_note","Documented levels / schematic layout" if has_documented_levels else display_kind)
    _finish_meshes()


func _seal_floor_joint(at: Vector3, interior: Vector3, follow_grade := false) -> void:
    # Thin collision overlap at the join; no overlapping coplanar finish meshes.
    var ahead := _flat_heading(at,interior)*.09
    var across := Vector3.UP.cross(ahead.normalized())*1.17
    if follow_grade:
        var run := Vector2(interior.x-at.x,interior.z-at.z).length()
        if run>.001: ahead.y = .09*(interior.y-at.y)/run
    var floor := at-Vector3.UP*.008
    var a := floor-ahead-across
    var b := floor+ahead-across
    var c := floor+ahead+across
    var d := floor-ahead+across
    _faces.append_array([a,b,c,a,c,d])


func plan_continuous(a: Vector3, b: Vector3, a_out: Vector3, b_out: Vector3, keepouts: Array,
        recipe: Dictionary = {}, from_id: String = "", to_id: String = "",
        rail_blocked: Callable = Callable()) -> PackedVector3Array:
    var reverse := from_id > to_id if not from_id.is_empty() and not to_id.is_empty() \
        else Vector3(a.x,a.z,a.y) > Vector3(b.x,b.z,b.y)
    if reverse:
        var path := plan_continuous(b,a,b_out,a_out,keepouts,recipe,to_id,from_id,rail_blocked)
        path.reverse()
        return path
    var heading := _flat_heading(a,b)
    var source := _flat_heading(Vector3.ZERO,a_out)
    var dest := _flat_heading(Vector3.ZERO,b_out)
    if heading.is_zero_approx() or source.is_zero_approx() or dest.is_zero_approx():
        return PackedVector3Array()
    _choose_profile(a.y,b.y,recipe,from_id,to_id)
    var required := absf(b.y-a.y)/GRADE if _profile.is_empty() else _required_run()
    var side := Vector3.UP.cross(heading)
    var boxes: Array[Dictionary] = []
    for item: Dictionary in keepouts:
        var frame: Transform3D = item.frame
        var volume := item.duplicate()
        volume["inverse"] = frame.affine_inverse()
        boxes.append(volume)
    var candidates: Array[Dictionary] = []
    for lead: float in [5.4,8.0,12.0,19.0,29.0,43.0]:
        var start := a+source*lead
        var finish := b+dest*lead
        for offset: float in [0.0,12.0,-12.0,24.0,-24.0,39.0,-39.0,61.0,-61.0,92.0,-92.0]:
            var path := PackedVector3Array([a,start])
            if not is_zero_approx(offset):
                path.append(start+side*offset)
                path.append(finish+side*offset)
            path.append_array([finish,b])
            var length := _usable_route_length(path)
            if length >= maxf(required + .06,4.0):
                candidates.append({"path":path,"length":length+lead*2.0})
    candidates.sort_custom(func(x: Dictionary,y: Dictionary) -> bool: return x.length<y.length)
    for candidate: Dictionary in candidates:
        var path: PackedVector3Array = candidate.path
        if _screen_route(path,boxes,rail_blocked): return path
    return PackedVector3Array()


func plan_archer_flight(upper: Vector3, lower: Vector3, from_id: String, to_id: String,
        recipe: Dictionary, rail_blocked: Callable) -> PackedVector3Array:
    var direction := _flat_heading(upper,lower)
    var route := PackedVector3Array([upper,upper+direction*4.1,lower-direction*4.1,lower])
    var room := _usable_route_length(route)
    _choose_profile(upper.y,lower.y,recipe,from_id,to_id)
    if _profile.is_empty() or room < _required_run() or not _screen_route(route,[],rail_blocked):
        return PackedVector3Array()
    return route


func plan_jamaica_mezzanine(frame: Transform3D, upper: Vector3, lower: Vector3,
        rail_blocked: Callable) -> PackedVector3Array:
    var at := frame.affine_inverse() * upper
    var foot := frame.affine_inverse() * lower
    var facing := StationSigns.jamaica_z_sign(frame.basis)
    var top_z := StationSigns.JAMAICA_SHAFT_TOP_Z*facing
    var route := PackedVector3Array([upper,frame*Vector3(at.x,at.y,top_z),
        frame*Vector3(0,at.y,top_z),frame*Vector3(0,foot.y,foot.z+4.1*facing),lower])
    if _usable_route_length(route)<0.0: return PackedVector3Array()
    for i in range(1,route.size()):
        var from := route[i-1]
        var to := route[i]
        var run := Vector2(from.x-to.x,from.z-to.z).length() - 2.0*HALF_WIDTH
        if absf(from.y-to.y)>MAX_FLIGHT_GRADE*run: return PackedVector3Array()
        if not rail_blocked.is_valid(): continue
        var samples := maxi(1,ceili(from.distance_to(to)/.75))
        for cut in range(1,samples+1):
            if rail_blocked.call(from.lerp(to,float(cut)/samples)): return PackedVector3Array()
    return route


# ES332 and ES333 connect the mezzanines, not the two platform floors.
func plan_myrtle_mezzanines(lower: Vector3, upper: Vector3, lower_out: Vector3, upper_out: Vector3,
        keepouts: Array[Dictionary], rail_blocked: Callable) -> PackedVector3Array:
    var mezz_low := upper.y-MYRTLE_RISE
    if mezz_low<lower.y+.65: return PackedVector3Array()
    var boxes: Array[Dictionary] = []
    for item in keepouts:
        var frame: Transform3D = item.frame
        var volume := item.duplicate()
        volume["inverse"] = frame.affine_inverse()
        boxes.append(volume)
    var shortest := INF
    var best := PackedVector3Array()
    for entry_lead: float in [5.4,8.0,12.0,19.0]:
        var start := lower+lower_out*entry_lead
        for exit_lead: float in [5.4,8.0,12.0,19.0]:
            var finish := upper+upper_out*exit_lead
            var forward := _flat_heading(start,finish)
            var across := Vector3.UP.cross(forward)
            var span := Vector2(finish.x-start.x,finish.z-start.z).length()
            var low_flight := (mezz_low-lower.y)/.385+2.0*HALF_WIDTH
            var main_flight := MYRTLE_RISE/.398+2.0*HALF_WIDTH
            for offset: float in [0.0,5.0,-5.0,10.0,-10.0,17.0,-17.0]:
                for walk_up: float in [0.0,4.0,8.0]:
                    var low_a := start+forward*walk_up
                    var low_b := low_a+forward*low_flight+across*offset
                    low_b.y = mezz_low
                    var main_a := low_b+forward*6.2
                    var main_b := main_a+forward*main_flight
                    main_b.y = upper.y
                    if walk_up+low_flight+6.2+main_flight+4.0>span: continue
                    var route := PackedVector3Array([lower,start])
                    if walk_up>0.0: route.append(low_a)
                    route.append_array([low_b,main_a,main_b,finish,upper])
                    if _usable_route_length(route)<0.0: continue
                    var length := 0.0
                    for i in range(1,route.size()): length += route[i-1].distance_to(route[i])
                    if length>=shortest or not _screen_fixed_flights(route,boxes,rail_blocked): continue
                    best = route
                    shortest = length
    return best


# Bryant Park has distinct north and south paid approaches. Use modeled
# clearances to set the gallery above the IND rails, not a surveyed elevation.
func plan_bryant_passage(source: Vector3, bryant: Vector3, source_out: Vector3, bryant_out: Vector3,
        roof_y: float, is_shuttle: bool, keepouts: Array[Dictionary], rail_blocked: Callable) -> PackedVector3Array:
    if not source.is_finite() or not bryant.is_finite(): return PackedVector3Array()
    var bryant_north := bryant_out.cross(Vector3.UP).normalized()
    if bryant_north.z>0.0: bryant_north = -bryant_north
    var bryant_flight := bryant_north if is_shuttle else -bryant_north
    var source_cross := source_out.cross(Vector3.UP).normalized()
    var heading := _flat_heading(source,bryant)
    var across := Vector3.UP.cross(heading)
    var bounds: Array[Dictionary] = []
    for keepout in keepouts:
        var volume := keepout.duplicate()
        volume["inverse"] = (volume.frame as Transform3D).affine_inverse()
        bounds.append(volume)
    var best := INF
    var best_route := PackedVector3Array()
    for roof_gap: float in [.26,.36,.58,.80,1.12,1.70,2.60]:
        var gallery_y := roof_y+roof_gap
        var bryant_run := (gallery_y-bryant.y)/.421+2.0*HALF_WIDTH
        var source_rise := absf(gallery_y-source.y)
        var source_run := maxf(4.5,source_rise/.421+2.0*HALF_WIDTH)
        var source_flights := _bryant_flights(source,source_out,source_cross,gallery_y,source_run,
            [-PI,-PI-.4,-PI+.4,-PI-.68,-PI+.68,0.0,-.4,.4,-.68,.68],[0.0],bounds,rail_blocked)
        var bryant_flights := _bryant_flights(bryant,bryant_out,bryant_flight,gallery_y,bryant_run,
            [0.0,.23,.44,.63,.82,-.23,-.44,-.63,-.82],[0.0,12.0,25.0],bounds,rail_blocked)
        for start: PackedVector3Array in source_flights:
            for finish: PackedVector3Array in bryant_flights:
                var source_top := start[-1]
                var bryant_top := finish[-1]
                for elbow: float in [0.0,8.0,-8.0,17.0,-17.0,30.0,-30.0,50.0,-50.0]:
                    var path := start.duplicate()
                    if not is_zero_approx(elbow):
                        path.append(source_top.lerp(bryant_top,.5)+across*elbow)
                    path.append_array([bryant_top,finish[1],bryant])
                    var length := _usable_route_length(path)
                    var run := length+2.0*HALF_WIDTH*(path.size()-3)+start[0].distance_to(start[1])+finish[0].distance_to(finish[1])
                    if length<0.0 or run>=best:
                        continue
                    if not _screen_fixed_flights(path,bounds,rail_blocked): continue
                    best = run
                    best_route = path
    return best_route


func plan_bryant_gallery(source: Vector3, gallery: Vector3, source_out: Vector3, gallery_out: Vector3,
        keepouts: Array[Dictionary], rail_blocked: Callable) -> PackedVector3Array:
    var bounds: Array[Dictionary] = []
    for keepout in keepouts:
        var volume := keepout.duplicate()
        volume["inverse"] = (volume.frame as Transform3D).affine_inverse()
        bounds.append(volume)
    var source_cross := source_out.cross(Vector3.UP).normalized()
    var lateral := Vector3.UP.cross(_flat_heading(source,gallery))
    var run := maxf(4.5,absf(gallery.y-source.y)/.413+2.0*HALF_WIDTH)
    var flights := _bryant_flights(source,source_out,source_cross,gallery.y,run,
        [0.0,-.4,.4,-.68,.68,PI,PI-.4,PI+.4,PI-.68,PI+.68],[0.0,12.0,27.0],bounds,rail_blocked)
    var best := INF
    var best_route := PackedVector3Array()
    for flight: PackedVector3Array in flights:
        var top := flight[-1]
        for lead: float in [4.25,5.4,8.0,12.0,18.0,26.0,38.0]:
            var landing := gallery+gallery_out*lead
            for elbow: float in [0.0,8.0,-8.0,17.0,-17.0,30.0,-30.0,50.0,-50.0]:
                var path := flight.duplicate()
                if not is_zero_approx(elbow):
                    path.append(top.lerp(landing,.5)+lateral*elbow)
                path.append_array([landing,gallery])
                var length := _usable_route_length(path)
                var distance := length+2.0*HALF_WIDTH*(path.size()-3)+flight[0].distance_to(flight[1])+lead
                if length<0.0 or distance>=best: continue
                if not _screen_fixed_flights(path,bounds,rail_blocked): continue
                best = distance
                best_route = path
    return best_route


func _bryant_flights(portal: Vector3, outward: Vector3, flight: Vector3, gallery_y: float, run: float,
        angles: Array[float], extra_runs: Array[float], bounds: Array[Dictionary], rail_blocked: Callable) -> Array[PackedVector3Array]:
    var flights: Array[PackedVector3Array] = []
    for lead: float in [4.25,5.4,8.0,12.0,18.0,26.0]:
        var landing := portal+outward*lead
        for angle: float in angles:
            var direction := flight.rotated(Vector3.UP,angle)
            for extra: float in extra_runs:
                var top := landing+direction*(run+extra)
                top.y = gallery_y
                var path := PackedVector3Array([portal,landing,top])
                if _screen_fixed_flights(path,bounds,rail_blocked): flights.append(path)
    return flights


func _screen_fixed_flights(route: PackedVector3Array, keepouts: Array[Dictionary],
        rail_blocked: Callable, grade_limit := MAX_FLIGHT_GRADE) -> bool:
    for i in range(1,route.size()):
        var a := route[i-1]
        var b := route[i]
        var walk := _flat_heading(a,b)
        if _hits_building(a,keepouts) or _hits_building(b,keepouts): return false
        if rail_blocked.is_valid() and (rail_blocked.call(a) or rail_blocked.call(b)): return false
        if i>1: a += walk*HALF_WIDTH
        if i+1<route.size(): b -= walk*HALF_WIDTH
        var run := Vector2(a.x-b.x,a.z-b.z).length()
        if absf(a.y-b.y)>grade_limit*run: return false
        var steps := maxi(1,ceili(a.distance_to(b)/.75))
        for probe in range(steps+1):
            var point := a.lerp(b,float(probe)/steps)
            if _hits_building(point,keepouts) or (rail_blocked.is_valid() and rail_blocked.call(point)):
                return false
    return true


func _has_myrtle_flight(route: PackedVector3Array, recipe: Dictionary) -> bool:
    if not recipe.get("myrtle_wyckoff_mezzanine",false): return false
    for i in range(1,route.size()):
        if absf(absf(route[i].y-route[i-1].y)-MYRTLE_RISE)<.012: return true
    return false


func plan_times_square_passage(a: Vector3, b: Vector3, a_out: Vector3, b_out: Vector3,
        keepouts: Array, variant: String, rail_blocked: Callable) -> PackedVector3Array:
    if not a.is_finite() or not b.is_finite(): return PackedVector3Array()
    if rail_blocked.call(a) or rail_blocked.call(b): return PackedVector3Array()
    var boxes: Array[Dictionary] = []
    for box: Dictionary in keepouts:
        var frame: Transform3D = box.frame
        var volume := box.duplicate()
        volume["inverse"] = frame.affine_inverse()
        boxes.append(volume)
    # Approach controls in world metres. Keep the Broadway connections in the
    # concourse instead of diving under the Flushing tracks.
    if variant=="flushing_west":
        var west := PackedVector3Array([a,a+a_out*5.4,Vector3(2226,-5.0578,-6132.16),
            Vector3(2089.118,-5.0578,-6247.942),b+b_out*5.4,b])
        if _screen_fixed_flights(west,boxes,rail_blocked): return west
        return PackedVector3Array()
    if variant.begins_with("broadway_"):
        var start := a+a_out*5.4
        var end := b+b_out*5.4
        var junction := Vector3(2282.58,-3.2,-6057.573)
        var south := Vector3(2286.707,-4.52,-5987.755)
        var route := PackedVector3Array([a,start])
        match variant:
            "broadway_flushing":
                route.append_array([Vector3(2237.061,a.y,-6109.892),Vector3(2289.458,-3.2,-6067.406),junction,south])
            "broadway_seventh":
                route.append_array([Vector3(2285.0,-3.2,-6058.0),south])
            "broadway_shuttle":
                route.append_array([Vector3(2371.048,-8.45,-6136.46),Vector3(2327.363,-8.45,-6077.637),
                    Vector3(2298.479,-8.45,-6012.734)])
        route.append_array([end,b])
        if _screen_fixed_flights(route,boxes,rail_blocked): return route
        return PackedVector3Array()
    var is_west := variant=="west_mezzanine"
    var grade := .087 if is_west else .397
    # Recheck the fitted gallery first; only search when the live mouths or rails have moved.
    var preferred_floor := minf(a.y,b.y)-(1.32 if is_west else 4.25)
    var preferred := _times_square_approach(a,a_out,preferred_floor,grade,5.4,1.95 if is_west else 1.19,
        0.0 if is_west else 24.0)
    var far_end := _times_square_approach(b,b_out,preferred_floor,grade,5.4,-.84 if is_west else -2.10,0.0)
    preferred.append_array([far_end[2],far_end[1],b])
    if _usable_route_length(preferred)>0.0 and _screen_fixed_flights(preferred,boxes,rail_blocked,grade+.002):
        return preferred
    var offsets := [1.32,1.76,2.4,3.15,4.0,4.75,5.75,6.65] if is_west else [1.32,2.15,3.15,4.0,4.25,4.75,5.75,6.65]
    var across := Vector3.UP.cross(_flat_heading(a,b))
    for drop: float in offsets:
        var best := INF
        var shortest := PackedVector3Array()
        var floor_y := minf(a.y,b.y)-drop
        var starts := _times_square_approaches(a,b,a_out,floor_y,grade,boxes,rail_blocked)
        if starts.is_empty(): continue
        var finishes := _times_square_approaches(b,a,b_out,floor_y,grade,boxes,rail_blocked)
        for start: PackedVector3Array in starts:
            var entrance_run := start[0].distance_to(start[1])+start[1].distance_to(start[2])
            for finish: PackedVector3Array in finishes:
                var exit_run := finish[0].distance_to(finish[1])+finish[1].distance_to(finish[2])
                var center_run := start[2].distance_to(finish[2])
                if entrance_run+exit_run+center_run>=best: continue
                for elbow: float in [0.0,8.0,-8.0,16.0,-16.0,27.0,-27.0]:
                    var route := start.duplicate()
                    if not is_zero_approx(elbow): route.append(start[2].lerp(finish[2],.5)+across*elbow)
                    route.append_array([finish[2],finish[1],b])
                    var score := entrance_run+exit_run
                    for i in range(2,route.size()-3): score += route[i].distance_to(route[i+1])
                    if score>=best or _usable_route_length(route)<0.0: continue
                    if not _screen_fixed_flights(route,boxes,rail_blocked,grade+.002): continue
                    best = score
                    shortest = route
        if not shortest.is_empty(): return shortest
    return PackedVector3Array()


func _times_square_approaches(portal: Vector3, opposite: Vector3, outward: Vector3, floor_y: float,
        grade: float, boxes: Array[Dictionary], rail_blocked: Callable) -> Array[PackedVector3Array]:
    var approaches: Array[PackedVector3Array] = []
    var is_ramp := grade<GRADE
    var leads := [5.4,8.0,13.0,21.0] if is_ramp else [5.4,8.0,13.0,21.0,31.0,43.0]
    var turns := [-1.95,-1.57,-1.19,-.84,.84,1.19,1.57,1.95] if is_ramp \
        else [-2.10,-1.85,-1.57,-1.19,-.84,-.44,0.0,.44,.84,1.19,1.57,1.85,2.10]
    var extensions := [0.0,7.0,15.0] if is_ramp else [0.0,4.0,8.0,15.0,24.0]
    for lead: float in leads:
        for turn: float in turns:
            for extra: float in extensions:
                var approach := _times_square_approach(portal,outward,floor_y,grade,lead,turn,extra)
                if _screen_fixed_flights(approach,boxes,rail_blocked,grade): approaches.append(approach)
    approaches.sort_custom(func(a: PackedVector3Array,b: PackedVector3Array) -> bool:
        return _approach_bound(a,opposite)<_approach_bound(b,opposite))
    if approaches.size()>36: approaches.resize(36)
    return approaches


static func _times_square_approach(portal: Vector3, outward: Vector3, floor_y: float, grade: float,
        lead: float, turn: float, extra: float) -> PackedVector3Array:
    var run := absf(portal.y-floor_y)/grade+2.0*HALF_WIDTH+.12
    var landing := portal+outward*lead
    var foot := landing+outward.rotated(Vector3.UP,turn)*(run+extra)
    foot.y = floor_y
    return PackedVector3Array([portal,landing,foot])


static func _approach_bound(approach: PackedVector3Array, opposite: Vector3) -> float:
    return approach[0].distance_to(approach[1])+approach[1].distance_to(approach[2])+approach[2].distance_to(opposite)


# The paid network includes crossing platforms and parallel, stacked halls.
# Approach each landing in its own frame, with flights parallel to its tracks.
func plan_network(a: Vector3, b: Vector3, ao: Vector3, bo: Vector3, keepouts: Array,
        recipe: Dictionary, from_id: String, to_id: String, rail_blocked: Callable) -> PackedVector3Array:
    if not a.is_finite() or not b.is_finite(): return PackedVector3Array()
    var fit := plan_continuous(a,b,ao,bo,keepouts,recipe,from_id,to_id,rail_blocked)
    if not fit.is_empty(): return fit
    _choose_profile(a.y,b.y,recipe,from_id,to_id)
    var required := _required_run() if not _profile.is_empty() else absf(a.y-b.y)/MAX_FLIGHT_GRADE
    var lower := minf(a.y,b.y)-5.8
    for volume: Dictionary in keepouts:
        var base: Transform3D = volume.frame
        lower = minf(lower,base.origin.y-7.5)
    var best := INF
    var best_under := INF
    var under := PackedVector3Array()
    var solution := PackedVector3Array()
    for approach: float in [5.4,10.0,17.0]:
        var start := a + ao*approach
        var end := b + bo*approach
        for sign_a: float in [-1,1]:
            for sign_b: float in [-1,1]:
                var da := Vector3.UP.cross(ao)*sign_a
                var db := Vector3.UP.cross(bo)*sign_b
                for run: float in [9.,19.,32.,51.,81.,125.,185.]:
                    for scale: float in [1.,.52,1.52]:
                        var left := start+da*run
                        var right := end+db*run*scale
                        var path := PackedVector3Array([a,start,left,right,end,b])
                        var length := _usable_route_length(path)
                        if length<0.0: continue
                        var stair_a := (a.y-lower)/(run-2.0*HALF_WIDTH)
                        var stair_b := (b.y-lower)/(run*scale-2.0*HALF_WIDTH)
                        if maxf(stair_a,stair_b) < MAX_FLIGHT_GRADE and length+2*approach < best_under:
                            best_under = length+2*approach
                            under = path.duplicate()
                            left.y = lower
                            right.y = lower
                            under[2] = left
                            under[3] = right
                        if length < required+.1 or length+2*approach >= best: continue
                        best = length+2*approach
                        solution = path
    return solution if under.is_empty() else under


func _usable_route_length(path: PackedVector3Array) -> float:
    var room := 0.0
    var prior := Vector3.ZERO
    for i in range(path.size()-1):
        var a := path[i]
        var b := path[i+1]
        var distance := Vector2(a.x-b.x,a.z-b.z).length()
        if distance < 2.0*HALF_WIDTH+.85: return -1.0
        var heading := _flat_heading(a,b)
        if prior.dot(heading) < -.63: return -1.0
        prior = heading
        if i > 0 and i+2 < path.size():
            room += distance-2.0*HALF_WIDTH
    # A distant dogleg that doubles back onto an earlier leg is not a continuous fit.
    for i in range(path.size()-3):
        for j in range(i+2,path.size()-1):
            var a := Vector2(path[i].x,path[i].z)
            var b := Vector2(path[i+1].x,path[i+1].z)
            var c := Vector2(path[j].x,path[j].z)
            var d := Vector2(path[j+1].x,path[j+1].z)
            var nearest := Geometry2D.get_closest_points_between_segments(a,b,c,d)
            if nearest[0].distance_to(nearest[1]) < 2.0*HALF_WIDTH+.28:
                return -1.0
    return room


func _screen_route(candidate: PackedVector3Array, keepouts: Array[Dictionary], rail_blocked: Callable) -> bool:
    var graded := candidate.duplicate()
    var spans := PackedFloat32Array()
    if _profile.is_empty():
        _grade_route(graded,true,true)
    else:
        spans = _grade_profile(graded,true,true)
    var covered := 0.0
    for i in range(graded.size()-1):
        var first := graded[i]
        var last := graded[i+1]
        var heading := _flat_heading(first,last)
        var steps := maxi(1,ceili(first.distance_to(last)/1.20))
        if not spans.is_empty() and spans[i] > 0.0:
            first += heading*HALF_WIDTH
            last -= heading*HALF_WIDTH
        for cut in range(steps+1):
            var t := float(cut)/steps
            var point := first.lerp(last,t)
            if not spans.is_empty() and spans[i] > 0.0:
                point.y = _profile_height((covered+spans[i]*t)/_model_run)
            if _hits_building(point,keepouts): return false
            if rail_blocked.is_valid() and bool(rail_blocked.call(point)): return false
        if not spans.is_empty(): covered += spans[i]
    return true


func _hits_building(point: Vector3, keepouts: Array[Dictionary]) -> bool:
    for volume: Dictionary in keepouts:
        var frame: Transform3D = volume.inverse
        var local := frame*point
        var margin := HALF_WIDTH + .47
        if absf(local.x) > float(volume.get("half_width",7.5))+margin: continue
        if absf(local.z) > float(volume.get("half_length",88.0))+margin: continue
        if local.y > float(volume.get("top",6.7))+.22: continue
        if local.y+HEIGHT < float(volume.get("bottom",-1.3))-.22: continue
        return true
    return false


static func blocked_by_rails(point: Vector3, tracks: Node3D) -> bool:
    if tracks == null: return false
    var p := Vector2(point.x,point.z)
    var cell := Vector2i(floori(p.x/tracks.MESH_CELL),floori(p.y/tracks.MESH_CELL))
    var margin := HALF_WIDTH+1.82
    for x in range(-1,2):
        for z in range(-1,2):
            for span in tracks._render_grid.get(cell+Vector2i(x,z),[]):
                var reach: float = maxf(span.spacing.x,span.spacing.y)+float(span.length_xy)*.5+margin
                if p.distance_squared_to(span.middle())>reach*reach: continue
                if point.y>maxf(span.begin.y,span.end.y)+4.27 or point.y+HEIGHT<minf(span.begin.y,span.end.y)-.54:
                    continue
                for lane in tracks._lane_sources(span):
                    var a := Vector2(lane.begin.x,lane.begin.z)
                    var b := Vector2(lane.end.x,lane.end.z)
                    var closest := Geometry2D.get_closest_point_to_segment(p,a,b)
                    if closest.distance_squared_to(p)<margin*margin: return true
    return false


func build_public_walk(station: Vector3, station_out: Vector3, street: Vector3,
        street_out: Vector3, flight: String, station_name: String, keepouts: Array = [],
        rail_blocked: Callable = Callable()) -> float:
    _world_origin = global_position
    _portal_out = Vector3.ZERO
    _wall_travel = Vector2.ZERO
    _fixture_index = 0
    var a := station-_world_origin
    var b := street-_world_origin
    var gap := a.y-b.y
    var street_grade := GRADE if flight.is_empty() else .476
    var closest_height := clampf(gap,-3.04,3.04)
    var open_run := maxf(2.2,absf(closest_height)/street_grade+.88)
    if flight == "lift":
        open_run = 3.45
        closest_height = gap if not get_meta("plaza_lift",false) else maxf(gap,-9.0)
    var throat := b-street_out*open_run+Vector3.UP*closest_height
    var sill := b-street_out*.85
    var street_bounds: Array[Dictionary] = []
    for boundary: Dictionary in keepouts:
        var volume := boundary.duplicate()
        var frame: Transform3D = volume["frame"]
        volume["inverse"] = frame.affine_inverse()
        street_bounds.append(volume)
    if not _street_flight_clear(throat,sill,street_bounds,rail_blocked) \
            or not _street_flight_clear(sill,b,street_bounds,rail_blocked):
        return 0.0
    var path_world := plan_continuous(station,throat+_world_origin,
        station_out,-street_out,keepouts,{}, "", "",rail_blocked)
    if path_world.size() < 4: return 0.0
    var route := PackedVector3Array()
    for point in path_world:
        route.append(point-_world_origin)
    _grade_route(route,true,true)
    _deck_origin = a
    _deck_heading = station_out
    var peek_leg := _street_peek_leg(route)
    for i in range(1,route.size()):
        var from := route[i-1]
        var to := route[i]
        var heading := _flat_heading(from,to)
        if i > 1: from += heading*HALF_WIDTH
        if i < route.size()-1: to -= heading*HALF_WIDTH
        if _points.is_empty() or _points[-1].distance_squared_to(from+_world_origin) > .000001:
            _points.append(from+_world_origin)
        _points.append(to+_world_origin)
        var stepped := flight if absf(from.y-to.y) > .18 else ""
        if flight=="lift" and get_meta("plaza_lift",false) and stepped!="": stepped="stairs"
        if i==peek_leg:
            var length := Vector2(from.x-to.x,from.z-to.z).length()
            if length>PEEK_TAIL+.85:
                var joint := from.lerp(to,1.0-PEEK_TAIL/length)
                _segment(from,joint,stepped)
                _flight_lamps(from,joint)
                # A level patch here would stick up at the downhill side of the flight.
                _seal_floor_joint(joint,to,true)
                from = joint
            _wayfinding(a,route[1],"Exit",station_name,[],[])
            _finish_meshes()
            _capture_enclosed()
        _segment(from,to,stepped)
        _flight_lamps(from,to)
        if i < route.size()-1:
            _corner(route[i-1],route[i],route[i+1])
    if peek_leg<0: _wayfinding(a,route[1],"Exit",station_name,[],[])
    _wayfinding(throat,route[-2],station_name,"Exit",[],[])
    if flight == "lift":
        _points[-1] = throat+_world_origin
    else:
        _street_flight(throat,sill,b.y,flight)
    _street_flight(sill,b,b.y,"")
    _points.append(sill+_world_origin)
    _points.append(street)
    set_meta("layout","Schematic public street connection")
    _finish_meshes()
    return open_run if gap < -.35 or flight == "lift" else 0.0


# Do not leave a straight sightline from the sidewalk to an unrendered void.
# Keep the physical liner to the second pronounced bend where there is one.
func _street_peek_leg(route: PackedVector3Array) -> int:
    var junction := -1
    var bends := 0
    for i in range(route.size()-2,1,-1):
        var incoming := _flat_heading(route[i-1],route[i])
        var onward := _flat_heading(route[i],route[i+1])
        if incoming.dot(onward)>.70: continue
        junction = i
        bends += 1
        if bends==2: break
    return junction


func _capture_enclosed() -> void:
    pass


func _street_flight_clear(a: Vector3, b: Vector3,
        keepouts: Array[Dictionary], rail_blocked: Callable) -> bool:
    var steps := maxi(1,ceili(a.distance_to(b)/.42))
    for step in range(steps+1):
        var world := _world_origin+a.lerp(b,float(step)/steps)
        if _hits_building(world,keepouts): return false
        if rail_blocked.is_valid() and bool(rail_blocked.call(world)): return false
    return true


func _street_flight(a: Vector3, b: Vector3, sidewalk_y: float, flight: String) -> void:
    var direction := _flat_heading(a,b)
    var side := Vector3.UP.cross(direction)
    var width := side*HALF_WIDTH
    var al := a-width
    var ar := a+width
    var bl := b-width
    var br := b+width
    var normal := (bl-al).cross(ar-al).normalized()
    if flight.is_empty() or absf(a.y-b.y) < .035:
        _deck_polygon("floor",[al,ar,br,bl],normal,true)
    else:
        _faces.append_array(PackedVector3Array([al,ar,br,al,br,bl]))
        _step_surfaces(a,b,flight)
    for left: float in [-1.0,1.0]:
        var edge := width*left
        var lower := a+edge-Vector3.UP*.13
        var upper := b+edge-Vector3.UP*.13
        var from_top := a+edge+Vector3.UP*1.14
        var to_top := b+edge+Vector3.UP*1.14
        # The curb stays above the outside grade of a below-ground sidewalk opening.
        from_top.y = maxf(from_top.y,sidewalk_y+.46)
        to_top.y = maxf(to_top.y,sidewalk_y+.46)
        _deck_polygon("portal",[lower,upper,to_top,from_top],-side*left,true)
        _beam("portal_edge",from_top,to_top,.164,.071)
        _beam("steel",a+edge-side*left*.062+Vector3.UP*.93,
            b+edge-side*left*.062+Vector3.UP*.93,.048,.045)


func walk_points() -> PackedVector3Array:
    return _points.duplicate()


func _choose_profile(from_y: float, to_y: float, recipe: Dictionary,
        from_id: String, to_id: String) -> void:
    _profile.clear()
    set_meta("level_order","schematic")
    var key := "%s|%s" % [from_id,to_id] if from_id < to_id else "%s|%s" % [to_id,from_id]
    if key == "630|F11" and recipe.get("east_53_mezzanine",false):
        # The IRT underpass rises to the E 53 St mezzanine before the separate IND flight.
        _flight_material = "escalator"
        if from_id == "630":
            _profile = [Vector3(0,from_y,0),Vector3(.09,from_y,0),Vector3(.53,to_y,2),Vector3(1,to_y,0)]
        else:
            _profile = [Vector3(0,from_y,0),Vector3(.47,from_y,0),Vector3(.91,to_y,2),Vector3(1,to_y,0)]
        set_meta("level_order","documented_order")
        set_meta("level_source",recipe.get("source",""))
        set_meta("level_variant","east_53_mezzanine")
        set_meta("approximate_geometry",true)
        return
    var depth := float(recipe.get("underpass_depth",0.0))
    if key == "235|R31" and depth > 0.0 and not String(recipe.get("source","")).is_empty():
        # ESD documents the distribution corridor below the IRT platform access.
        # The flight lengths, bends and depth are a collision-checked game layout.
        var lower := minf(from_y,to_y)-clampf(depth,4.0,18.0)
        var flight_at := clampf(float(recipe.get("underpass_flight_end",.29)),.16,.41)
        _flight_material = "stairs"
        _profile = [Vector3(0,from_y,0),Vector3(.034,from_y,0),Vector3(flight_at,lower,2),
            Vector3(1.0-flight_at,lower,0),Vector3(.966,to_y,2),Vector3(1,to_y,0)]
        set_meta("level_order","documented_order")
        set_meta("level_source",recipe["source"])
        set_meta("approximate_geometry",true)
        set_meta("level_variant","public distribution underpass")
        return
    if recipe.get("alignment","") != "documented_order" or recipe.get("source","").is_empty():
        return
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
        "archer_flight","lexington_flight":
            markers = [Vector3(0,upper,0),Vector3(1,lower,2)]
        "cross_town":
            # The Seventh Avenue concourse leads across to Sixth Avenue before
            # the lower F/M approach. The MTA record does not give a stair run.
            markers = [Vector3(0,upper,0),Vector3(.66,upper,0),Vector3(.86,lower,2),Vector3(1,lower,0)]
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
        var rising := b.y>a.y
        var lip := start if rising else finish
        var mark := minf(.039,tread*.24)
        var middle := lip+forward*(mark if rising else -mark)
        var tread_key := "escalator" if metal else "step"
        var paint_key := "step_edge" if metal or i==0 or i==steps-1 else "trim"
        if _myrtle_tile:
            var bare_from := middle if rising else start
            var bare_to := finish if rising else middle
            _quad(tread_key,[bare_from-half,bare_from+half,bare_to+half,bare_to-half],uv,Vector3.UP,false)
            _quad(paint_key,[lip-half,lip+half,middle+half,middle-half],uv,Vector3.UP,false)
        else:
            _quad(tread_key,[start-half,start+half,finish+half,finish-half],uv,Vector3.UP,false)
            var edge := Vector3.UP*.004
            _quad(paint_key,[lip-half+edge,lip+half+edge,middle+half+edge,middle-half+edge],uv,Vector3.UP,false)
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


func _leg(a: Vector3, b: Vector3, first: bool, last: bool, flight := "stairs") -> void:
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
        _segment(from, to,flight if absf(from.y-to.y)>span*GRADE else "")
        _flight_lamps(from, to)


func _segment(a: Vector3, b: Vector3, flight: String = "") -> void:
    # Very long, narrow triangles can push the capsule sideways at their
    # diagonal. Keep each planar panel short even on a 400 m passage.
    var panels := ceili(a.distance_to(b)/64.0)
    if panels>1 and flight.is_empty():
        var previous := a
        for i in range(1,panels+1):
            var joint := b if i==panels else a.lerp(b,float(i)/panels)
            _segment(previous,joint,flight)
            if i<panels: _seal_floor_joint(joint,b)
            previous = joint
        return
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
    if _east_connector:
        var channel := Vector3.UP*(HEIGHT-.075)
        for offset: float in [-.63,.63]:
            var edge := channel+side*offset
            _beam("connector_ceiling_steel",a+edge,b+edge,.124,.092)
        for crossbeam in range(1,ceili(run/2.5)):
            var at := a.lerp(b,float(crossbeam)/ceili(run/2.5))+Vector3.UP*(HEIGHT-.042)
            _beam("connector_ceiling_steel",at-width,at+width,.118,.074)
    for lateral in [-1, 1]:
        var rail: Vector3 = Vector3.UP * .91 + side * lateral * (HALF_WIDTH - .085)
        _beam("steel", a + rail, b + rail, .045, .044)
        var hand: Vector3 = Vector3.UP * .91 + side * lateral * (HALF_WIDTH - .041)
        for bracket in range(1, ceili(run / 2.55)):
            var point: Vector3 = a.lerp(b, float(bracket) / ceili(run / 2.55)) + hand
            _box("steel", point, Vector3(.104, .049, .045), direction)


func _wall_run(a: Vector3, b: Vector3, normal: Vector3, side: int, is_stepped := false) -> void:
    if _myrtle_glazing and side==1 and a.distance_to(b)>5.6:
        _myrtle_windows(a,b,normal,_wall_travel[side])
    else:
        var striped := _east_connector and side == _connector_stripe_side
        _wall(a,b,normal,_wall_travel[side],is_stepped,striped)
    _wall_travel[side] += Vector2(b.x-a.x,b.z-a.z).length()


func _wall(a: Vector3, b: Vector3, normal: Vector3, travel: float,
        is_stepped := false, striped := false) -> void:
    var run := Vector2(b.x-a.x,b.z-a.z).length()
    var roof := Vector3.UP*HEIGHT
    var toe := Vector3.DOWN*WALL_TOE
    # The toe backs the edge of each visual tread without changing the walk collider.
    var points := [a+toe,b+toe,b+roof,a+roof]
    var uv := [Vector2(travel,a.y-WALL_TOE),Vector2(travel+run,b.y-WALL_TOE),
        Vector2(travel+run,b.y+HEIGHT),Vector2(travel,a.y+HEIGHT)]
    var kind := "connector_striped_tile" if striped else "tile"
    _polygon(kind,points,uv,normal,false,[-WALL_TOE,-WALL_TOE,HEIGHT,HEIGHT])
    _faces.append_array(PackedVector3Array([a,b,b+roof,a,b+roof,a+roof]))
    var base := normal*.012+Vector3.UP*(.023 if is_stepped else .063)
    _beam("trim",a+base,b+base,.034,.222 if is_stepped else .116)


func _myrtle_windows(a: Vector3, b: Vector3, normal: Vector3, travel: float) -> void:
    var direction := _flat_heading(a,b)
    var length := a.distance_to(b)
    var count := clampi(floori((length-1.42)/2.12),2,8)
    var module := (length-1.42)/count
    var first := .71
    const SILL := 1.31
    const HEADER := 2.37
    for i in count:
        var begin := first+module*i
        var left := a+direction*begin
        var right := left+direction*(module-.23)
        if i==0: _wall(a,left,normal,travel)
        if i<count-1: _wall(right,right+direction*.23,normal,travel+begin+module-.23)
        _myrtle_wall_panel(left,right,normal,travel+begin,-WALL_TOE,SILL)
        _myrtle_wall_panel(left,right,normal,travel+begin,HEADER,HEIGHT)
        var width := left.distance_to(right)
        var center := (left+right)*.5
        _box("myrtle_window",center-normal*.018+Vector3.UP*(SILL+HEADER)*.5,
            Vector3(width,HEADER-SILL,.016),normal)
        for h: float in [SILL,(SILL+HEADER)*.5,HEADER]:
            _box("steel",center+normal*.026+Vector3.UP*h,Vector3(width+.06,.051,.082),normal)
        for side: float in [-.5,0,.5]:
            _box("steel",center+direction*width*side+normal*.024+Vector3.UP*(SILL+HEADER)*.5,
                Vector3(.054,HEADER-SILL,.082),normal)
        var lintel := center+Vector3.UP*(HEIGHT-.047)
        _box("soffit",lintel+normal*HALF_WIDTH,Vector3(.229,.094,HALF_WIDTH*2+.041),direction)
    var end := a+direction*(first+module*count-.23)
    _wall(end,b,normal,travel+first+module*count-.23)
    _faces.append_array(PackedVector3Array([a,b,b+Vector3.UP*HEIGHT,a,b+Vector3.UP*HEIGHT,a+Vector3.UP*HEIGHT]))


func _myrtle_wall_panel(a: Vector3, b: Vector3, normal: Vector3, travel: float, bottom: float, top: float) -> void:
    var end := travel+a.distance_to(b)
    var uv := [Vector2(travel,a.y+bottom),Vector2(end,b.y+bottom),Vector2(end,b.y+top),Vector2(travel,a.y+top)]
    _polygon("tile",[a+Vector3.UP*bottom,b+Vector3.UP*bottom,b+Vector3.UP*top,a+Vector3.UP*top],
        uv,normal,false,[bottom,bottom,top,top])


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
    # Bridge float precision cracks at the fan centre in distant boroughs.
    _seal_floor_joint(center,center+incoming)
    # Back the two boundary seams below even the steepest stair surface.
    _seal_floor_joint(enter-Vector3.UP*.05,center)
    _seal_floor_joint(exit-Vector3.UP*.05,center)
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
        var axis := Vector3.UP.cross(pitch).normalized() if _east_connector else pitch
        _lamp(a.lerp(b,(i+.5)/count),axis,minf(1.66,length/count-.11))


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
    pool.light_color = Color("#edf4fb") if _east_connector else Color("#fff4e7")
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


func _connector_guides(route: PackedVector3Array, first_name: String, last_name: String,
        from_routes: Array[String], to_routes: Array[String]) -> void:
    for i in range(1,route.size()):
        var a := route[i-1]
        var b := route[i]
        var heading := _flat_heading(a,b)
        var length := Vector2(a.x-b.x,a.z-b.z).length()
        if length < 29.0 or absf(a.y-b.y) > 1.0: continue
        var gaps := maxi(2,ceili(length/36.0))
        for marker in range(1,gaps):
            var at := a.lerp(b,float(marker)/gaps)
            _wayfinding(at-heading*2.84,at+heading*3.0,last_name,first_name,to_routes,from_routes)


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
    if key == "myrtle_window": color = Color("#98acb5")
    if key == "tile":
        material.set_shader_parameter("wall_finish",true)
        material.set_shader_parameter("myrtle_tile",_myrtle_tile)
        if _myrtle_tile: color = Color("#ddd4c4")
        material.set_shader_parameter("tiled_bands",_tile_bands)
        material.set_shader_parameter("band_color",Color("#29343d") if _myrtle_tile else Color("#4c4256"))
        material.set_shader_parameter("teal",Color("#567570"))
        material.set_shader_parameter("ochre",Color("#9b7b54"))
        material.set_shader_parameter("blue",Color("#5c6c84"))
    if _east_connector:
        match key:
            "tile":
                material.resource_name = "connector_white_tile"
                material.set_shader_parameter("wall_finish",false)
                color = Color("#dfe3e5")
            "connector_striped_tile":
                material.resource_name = key
                material.set_shader_parameter("connector_stripes",true)
                material.set_shader_parameter("blue",Color("#283f66"))
                material.set_shader_parameter("teal",Color("#3a6e78"))
                material.set_shader_parameter("ochre",Color("#d49c36"))
                color = Color("#e6e5df")
            "floor":
                material.resource_name = "connector_floor"
                color = Color("#343a42")
            "soffit":
                color = Color("#53585e")
            "connector_ceiling_steel":
                material.resource_name = key
                color = Color("#444c59")
            "lamp":
                color = Color("#e6f4ff")
    material.set_shader_parameter("tint",color)
    if not _portal_out.is_zero_approx():
        material.set_shader_parameter("clip_street_shell",true)
        material.set_shader_parameter("portal_origin",_portal_origin)
        material.set_shader_parameter("portal_out",_portal_out)
        material.set_shader_parameter("portal_size",Vector2(HALF_WIDTH,HEIGHT))
    var module := Vector2(.42,.42) if key == "floor" else Vector2(.244,.244) if key == "tile" else Vector2.ZERO
    if _east_connector and key in ["tile","connector_striped_tile"]: module = Vector2(.152,.152)
    material.set_shader_parameter("module", module)
    material.set_shader_parameter("emission_strength",1.12 if key == "lamp" or is_route else .35 if key == "myrtle_window" else .044)
    return material
