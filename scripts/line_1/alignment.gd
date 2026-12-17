@tool
extends RefCounted
## World metres. X east, -Z north. The two track centrelines run from South Ferry
## to Rector, including the parts already present in the two Blender scenes.
const HALF_SF := 5.2133
const HALF_RECT := 1.905
const SF_END := 96.44
const RECT_END := 80.486
const CROSS_LENGTH := 44.0
const CROSS_HEADING := -26.3
const STEP := 0.62

var center := PackedVector3Array()
var offset := PackedFloat64Array()
var normals := PackedVector3Array()
var diamond_begin := 0
var diamond_end := 0
var south: Transform3D
var rector: Transform3D

# Same chainage convention and two arcs as station_source/build.py.
func sf_point(s: float, x: float) -> Vector3:
    var pivot := 44.0 if s > 0 else -32.0
    var radius := 224.0 if s > 0 else 455.0
    var run := maxf(s - pivot, 0) if s > 0 else minf(s - pivot, 0)
    if run == 0:
        return south * Vector3(x, 0, -s)
    var a := run / radius
    return south * Vector3(radius - (radius-x)*cos(a), 0, -pivot - (radius-x)*sin(a))

func _init(sf: Transform3D, rc: Transform3D) -> void:
    south = sf
    rector = rc
    var start := sf_point(SF_END, 0)
    var end := rector * Vector3(0, 0, RECT_END)
    var start_angle := -south.basis.get_euler().y + (SF_END-44.0)/224.0
    var end_angle := -rector.basis.get_euler().y
    # Reserve a tangent for the scissors crossing. Interior controls fit the
    # Battery Park bend and the Greenwich St straight to the MTA shape.
    var a := deg_to_rad(CROSS_HEADING)
    var x := start.x + (106.0 + start.z) * (tan(start_angle) + tan(a)) * 0.5
    # Each control is northing, easting, dx/dn and d²x/dn².
    var knots := [
        [-start.z, start.x, tan(start_angle), 1.0 / (224.0 * pow(cos(start_angle), 3))],
        [106.0, x, tan(a), 0.0],
        [106.0 + CROSS_LENGTH*cos(a), x + CROSS_LENGTH*sin(a), tan(a), 0.0],
        [192.0, -121.39, -0.1245, 0.002],
        [230.0, -123.55, -0.059, 0.005],
        [277.621, -117.30, 0.323, 0.004],
        [335.81, -98.538, 0.324, 0.0],
        [-end.z, end.x, tan(end_angle), 0.0]
    ]
    for j in range(knots.size()-1):
        if j == 1: diamond_begin = center.size()
        if j == 2: diamond_end = center.size()
        _span(knots[j], knots[j+1], j == 0)
    center.append(end)
    offset.append(HALF_RECT)
    normals = rights(center)
    normals[0] = Vector3(cos(start_angle), 0, sin(start_angle))
    normals[-1] = rector.basis.x

func _span(p: Array, q: Array, approach: bool) -> void:
    # Quintic Hermite interpolation in northing. Matching slopes and second
    # derivatives prevent direction or curvature jumps at segment boundaries.
    var h: float = q[0] - p[0]
    var dx: float = q[1] - p[1]
    var count := ceili(Vector2(h, dx).length() / STEP)
    var c0: float = 6*dx - h*(4*p[2] + 2*q[2])
    var c1: float = -6*dx + h*(2*p[2] + 4*q[2])
    for i in count:
        var t := float(i)/count
        var u := 1.0 - t
        var x: float = p[1] + dx*t*t*(3-2*t) + h*t*u*(u*p[2]-t*q[2])
        x += 0.5*h*h*t*t*u*u*((p[3]-c0/(h*h))*u + (q[3]-c1/(h*h))*t)
        center.append(Vector3(x, 0, -p[0]-h*t))
        var blend := t*t*t*(10 + t*(-15 + 6*t))
        offset.append(lerpf(HALF_SF, HALF_RECT, blend) if approach else HALF_RECT)

static func rights(points: PackedVector3Array) -> PackedVector3Array:
    var result := PackedVector3Array()
    for i in points.size():
        var v := points[mini(i+1, points.size()-1)] - points[maxi(i-1, 0)]
        result.append(v.cross(Vector3.UP).normalized())
    return result

func road(side: int) -> PackedVector3Array:
    var points := PackedVector3Array()
    for i in center.size():
        points.append(center[i] + normals[i] * side * offset[i])
    return points

func route(points: PackedVector3Array, side: int) -> Curve3D:
    var curve := Curve3D.new()
    curve.bake_interval = 0.35
    for s in range(-91, 97):
        curve.add_point(sf_point(s, side*HALF_SF))
    for p in points: curve.add_point(p)
    for s in range(-80, 79):
        curve.add_point(rector * Vector3(side*HALF_RECT, 0, -s))
    return curve
