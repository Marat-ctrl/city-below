extends Node3D
## The original Line 1 demo between the station portals, fitted to the city.
## This is game geometry, not an engineering survey of the MTA alignment.

const Alignment := preload("res://scripts/line_1/alignment.gd")
const Railway := preload("res://scripts/line_1/railway.gd")
const Tunnel := preload("res://scripts/line_1/tunnel.gd")
const Station := preload("res://scripts/manhattan/authored_line_one.gd")
const FAMILY := "Broadway–7 Av"
const CELL := 18.0
const LIGHT_LIMIT := 8

var layout: Alignment
var _bins := {}
var _lights: Array[OmniLight3D] = []
var _lit: Array[OmniLight3D] = []
var _last_eye := Vector3.INF
var _built := false
var _rectangle := Rect2()


func configure(south: Transform3D, north: Transform3D) -> void:
    var original_south := Transform3D(Basis(Vector3.UP,deg_to_rad(48.25)),Vector3.ZERO)
    var original_north := Transform3D(Basis(Vector3.UP,deg_to_rad(-17.506)),Vector3(-10.056215,0,-604.657489))
    layout = Alignment.new(original_south,original_north)
    layout.fit_portals(south,north)
    _rectangle = Rect2(_plan(layout.center[0]),Vector2.ZERO)
    for i in range(1,layout.center.size()):
        var a := _cell(_plan(layout.center[i-1]))
        var b := _cell(_plan(layout.center[i]))
        for x in range(mini(a.x,b.x),maxi(a.x,b.x)+1):
            for z in range(mini(a.y,b.y),maxi(a.y,b.y)+1):
                var bin := Vector2i(x,z)
                if not _bins.has(bin): _bins[bin] = PackedInt32Array()
                _bins[bin].append(i)
        _rectangle = _rectangle.expand(_plan(layout.center[i]))
    _rectangle = _rectangle.grow(2.0)


func build_art() -> void:
    if _built or layout == null: return
    var south := (load(Station.STATIONS["142"]) as PackedScene).instantiate()
    var north := (load(Station.STATIONS["139"]) as PackedScene).instantiate()
    var railway := Railway.new()
    railway.name = "Railway"
    railway.build(layout,south.get_node("Model"),north.get_node("Model"))
    add_child(railway)
    south.free()
    north.free()
    var tunnel := Tunnel.new()
    tunnel.name = "Tunnel"
    tunnel.build(railway)
    add_child(tunnel)
    for light: OmniLight3D in tunnel.find_children("*","OmniLight3D",true,false):
        light.hide()
        light.shadow_enabled = false
        _lights.append(light)
    set_meta("source_scene","res://scenes/line_1_stations.tscn")
    set_meta("reference_alignment","authored demo fitted at both original station portals")
    _built = true


func update_observer(eye: Vector3) -> void:
    if _lights.is_empty() or _last_eye.distance_squared_to(eye)<4.0: return
    _last_eye = eye
    for light in _lit: light.hide()
    _lit.clear()
    var near: Array[OmniLight3D] = []
    for light in _lights:
        if light.global_position.distance_squared_to(eye) < 655.36:
            near.append(light)
    near.sort_custom(func(a: OmniLight3D,b: OmniLight3D) -> bool:
        return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
    for j in mini(near.size(),LIGHT_LIMIT):
        near[j].show()
        _lit.append(near[j])


func splice(route: String, original: PackedVector3Array) -> PackedVector3Array:
    if route!="1" or layout == null or original.size()<2: return original
    var travel := original.duplicate()
    var reversed := travel[0].distance_squared_to(layout.south.origin)>travel[-1].distance_squared_to(layout.south.origin)
    if reversed: travel.reverse()
    if travel[0].distance_to(layout.south.origin)>150.0: return original
    var ref := layout.rector.affine_inverse()
    var index := -1
    for i in range(1,travel.size()):
        var at := ref*travel[i]
        if at.z < -Alignment.RECT_END-56.0 and absf(at.x)<22.0:
            index = i
            break
    if index < 0: return original
    var result := PackedVector3Array()
    for chain: int in range(-91,ceili(Alignment.SF_END)):
        result.append(layout.sf_point(chain,0.0))
    result.append_array(layout.center)
    var at := float(Alignment.RECT_END)
    while at > -Alignment.RECT_END:
        at = maxf(at-Alignment.STEP,-Alignment.RECT_END)
        result.append(layout.rector*Vector3(0,0,at))
    var start := ref*result[-1]
    var end := ref*travel[index]
    var next := ref*travel[mini(index+1,travel.size()-1)]
    var exit_slope := (next-end)/maxf(0.1,end.z-next.z)
    exit_slope.z = 0.0
    var length := start.z-end.z
    var steps := ceili(length)
    for i in range(1,steps):
        var t := float(i)/steps
        var fade := smoothstep(0.0,1.0,t)
        var point := Vector3(lerpf(start.x,end.x,fade),lerpf(start.y,end.y,fade),lerpf(start.z,end.z,t))
        result.append(layout.rector*(point+exit_slope*length*t*t*(t-1.0)))
    for i in range(index,travel.size()):
        result.append(travel[i])
    if reversed: result.reverse()
    return result


func spacing(point: Vector3, family: String) -> float:
    if family != FAMILY: return NAN
    var hit := _near(point)
    if hit.is_finite():
        return lerpf(layout.offset[int(hit.x)-1],layout.offset[int(hit.x)],hit.y)
    return Alignment.HALF_SF if is_finite(_south_arc(point)) else NAN


func right_at(point: Vector3, fallback: Vector3) -> Vector3:
    var hit := _near(point)
    var right: Vector3
    if hit.is_finite():
        var i := int(hit.x)
        right = layout.normals[i-1].lerp(layout.normals[i],hit.y).normalized()
    else:
        var chain := _south_arc(point)
        if not is_finite(chain): return fallback
        right = (layout.sf_point(chain,1.0)-layout.sf_point(chain,0.0)).normalized()
    return right if right.dot(fallback)>0.0 else -right


func _south_arc(point: Vector3) -> float:
    if layout==null: return NAN
    var local := layout.south.affine_inverse()*point
    var chain := -local.z
    if chain>44.0:
        chain=44.0+224.0*atan2(chain-44.0,224.0-local.x)
    elif chain< -32.0:
        chain=-32.0+455.0*atan2(chain+32.0,455.0-local.x)
    if chain< -91.04 or chain>Alignment.SF_END+.025: return NAN
    return chain if layout.sf_point(chain,0.0).distance_squared_to(point)<.0081 else NAN


func terminal_crossover(route: String) -> Dictionary:
    if route!="1" or layout==null: return {}
    var first := layout.center[layout.diamond_begin]
    var last := layout.center[layout.diamond_end]
    # Match Railway._crossing's drawn diagonals without changing the authored mesh.
    return {"station_id":"142","begin":first,"end":last,"right":(last-first).normalized().cross(Vector3.UP),
        "half_width":Alignment.HALF_RECT}


func replaces(a: Vector3,b: Vector3,family: String) -> bool:
    return family == FAMILY and _near(a).is_finite() and _near(b).is_finite()


func _near(point: Vector3) -> Vector2:
    var at := _plan(point)
    if not _rectangle.has_point(at): return Vector2.INF
    var bin := _cell(at)
    var nearest := .045
    var result := Vector2.INF
    for dx in range(-1,2):
        for dz in range(-1,2):
            for i: int in _bins.get(bin+Vector2i(dx,dz),[]):
                var a: Vector3 = layout.center[i-1]
                var b: Vector3 = layout.center[i]
                var ab := b-a
                var t := clampf((point-a).dot(ab)/ab.length_squared(),0.0,1.0)
                var d := a.lerp(b,t).distance_squared_to(point)
                if d>=nearest: continue
                nearest = d
                result = Vector2(i,t)
    return result


func _cell(at: Vector2) -> Vector2i: return Vector2i(floori(at.x/CELL),floori(at.y/CELL))
func _plan(at: Vector3) -> Vector2: return Vector2(at.x,at.z)
