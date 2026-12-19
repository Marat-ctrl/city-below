extends RefCounted

const STATION := "G22"
const ARCHIVE := preload("res://data/mta_court_square_g_platform.json")
# Model clearance from each track center to its public coping, not a station survey.
const COPING_CLEARANCE_M := 1.604
const HOLD_M := 106.0
const BLEND_M := 172.0


static func track_offset() -> float:
    return float(ARCHIVE.data.sections[1].track_centers_m)*.5


static func station_frame(fallback: Transform3D, project: Callable) -> Transform3D:
    var sections: Array = ARCHIVE.data.sections
    var a: Vector3 = project.call(sections[0].midpoint[0],sections[0].midpoint[1])
    var middle: Vector3 = project.call(sections[1].midpoint[0],sections[1].midpoint[1])
    var b: Vector3 = project.call(sections[2].midpoint[0],sections[2].midpoint[1])
    middle.y = fallback.origin.y
    var longitudinal := (b-a).slide(Vector3.UP).normalized()
    if longitudinal.dot(fallback.basis.z) < 0.0: longitudinal = -longitudinal
    return Transform3D(Basis(Vector3.UP.cross(longitudinal),Vector3.UP,longitudinal),middle)


static func spacing(frame: Transform3D, point: Vector3) -> float:
    var local := frame.affine_inverse()*point
    if absf(local.x)>13.0 or absf(local.y)>3.8 or absf(local.z)>=BLEND_M: return NAN
    return lerpf(track_offset(),1.905,smoothstep(HOLD_M,BLEND_M,absf(local.z)))


static func align(frame: Transform3D, point: Vector3, fitted: Vector3) -> Vector3:
    var local := frame.affine_inverse()*point
    if absf(local.x)>13.0 or absf(local.y)>3.8 or absf(local.z)>=BLEND_M: return fitted
    var influence := (1.0-smoothstep(HOLD_M,BLEND_M,absf(local.z)))         *(1.0-smoothstep(7.0,13.0,absf(local.x)))
    return fitted.lerp(frame*Vector3(0,0,local.z),influence)
