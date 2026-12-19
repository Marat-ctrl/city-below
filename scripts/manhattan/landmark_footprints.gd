extends RefCounted

const CONTACT_GAP := .004
const MAX_CONTACTS := 3

class Outline:
    var points: PackedVector2Array
    var bounds: Rect2
    var normals := PackedVector2Array()

    func _init(ring: PackedVector2Array) -> void:
        points = ring
        bounds = Rect2(ring[0],Vector2.ZERO)
        var clockwise := Geometry2D.is_polygon_clockwise(ring)
        for i in ring.size():
            bounds = bounds.expand(ring[i])
            var tangent := (ring[(i+1)%ring.size()]-ring[i]).normalized()
            var outward := Vector2(tangent.y,-tangent.x)
            normals.append(-outward if clockwise else outward)

    func depth(point: Vector2) -> float:
        var nearest := INF
        for i in points.size():
            var foot := Geometry2D.get_closest_point_to_segment(point,points[i],points[(i+1)%points.size()])
            nearest = minf(nearest,point.distance_to(foot))
        return nearest


var _outlines: Array[Outline] = []


func add_outline(ring: PackedVector2Array, radius := .26) -> bool:
    if ring.size()<3 or not is_finite(radius) or radius<0.0: return false
    for point in ring:
        if not point.is_finite(): return false
    if Geometry2D.triangulate_polygon(ring).is_empty(): return false
    var grown: Array[PackedVector2Array] = [ring]
    if radius>0.0:
        grown = Geometry2D.offset_polygon(ring,radius,Geometry2D.JOIN_ROUND)
    # Do not silently fill holes or disconnected parcels after buffering.
    if grown.size()!=1 or grown[0].size()<3: return false
    _outlines.append(Outline.new(grown[0]))
    return true


func contains(point: Vector2) -> bool:
    if not point.is_finite(): return false
    for outline: Outline in _outlines:
        if outline.bounds.has_point(point) and Geometry2D.is_point_in_polygon(point,outline.points):
            return true
    return false


func constrain(from: Vector2, to: Vector2) -> Vector2:
    if not from.is_finite() or not to.is_finite(): return from
    if _outlines.is_empty() or from.distance_squared_to(to)<.0000000001: return to
    var scope := Vector2.ONE*(from.distance_to(to)+CONTACT_GAP*MAX_CONTACTS)
    var path_bounds := Rect2(from-scope,scope*2.0)
    var nearby: Array[Outline] = []
    for outline in _outlines:
        if not outline.bounds.intersects(path_bounds,true): continue
        if Geometry2D.is_point_in_polygon(from,outline.points) and Geometry2D.is_point_in_polygon(to,outline.points) \
                and outline.depth(to)>outline.depth(from)+.0001:
            return from
        nearby.append(outline)
    if nearby.is_empty(): return to

    var position := from
    var motion := to-from
    for _i in range(MAX_CONTACTS):
        if motion.length_squared()<.0000001: return position
        var hit := _first_contact(position,motion,nearby)
        if hit.y==INF: return position+motion
        var normal := Vector2(hit.x,hit.z)
        position += motion*hit.y+normal*CONTACT_GAP
        motion *= 1.0-hit.y
        motion -= normal*minf(0.0,motion.dot(normal))
    return position


func _first_contact(from: Vector2, motion: Vector2, nearby: Array[Outline]) -> Vector3:
    var best_time := INF
    var best_normal := Vector2.ZERO
    var length := motion.length_squared()
    for outline in nearby:
        for i in outline.points.size():
            var normal := outline.normals[i]
            if normal.dot(motion)>=0.0: continue
            var a := outline.points[i]
            var b := outline.points[(i+1)%outline.points.size()]
            var point: Variant = Geometry2D.segment_intersects_segment(from,from+motion,a,b)
            if point == null: continue
            var contact: Vector2 = point
            var time := clampf((contact-from).dot(motion)/length,0.0,1.0)
            if time<best_time:
                best_time = time
                best_normal = normal
    return Vector3(best_normal.x,best_time,best_normal.y)
