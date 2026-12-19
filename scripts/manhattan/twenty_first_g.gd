extends RefCounted

const Archive := preload("res://data/mta_twenty_first_g_platform.json")
const LocalPlatform := preload("res://scripts/manhattan/culver_local_platforms.gd")
const STATION := "G24"
const MODEL_HALF_WIDTH := 1.905
const DOCK_HOLD := 105.0
const APPROACH_END := 158.0

class Deck extends LocalPlatform.Section:
    const EDGE_RETREAT_M := .046
    const EDGE_BAND_M := .80

    func _retreat(z: float) -> float:
        # Gameplay coping on the +X face only. The public track source does not survey the curb.
        return EDGE_RETREAT_M*smoothstep(34.0,37.5,z)*(1.0-smoothstep(42.5,46.0,z))

    func _scaled_x(flat: float, z: float) -> float:
        var base := super._scaled_x(flat,z)
        var band_start := coping(z)-EDGE_BAND_M
        return base-_retreat(z)*clampf((base-band_start)/EDGE_BAND_M,0.0,1.0)

    func unbend(point: Vector3) -> Vector3:
        var flat := super.unbend(point)
        if flat.x <= 0.0: return flat
        var retreat := _retreat(flat.z)
        if retreat <= 0.0: return flat
        var edge := coping(flat.z)
        var band_start := edge-EDGE_BAND_M
        var mapped := super._scaled_x(flat.x,flat.z)
        if mapped <= band_start: return flat
        var original := band_start+(mapped-band_start)/(1.0-retreat/EDGE_BAND_M) \
            if mapped < edge-retreat else mapped+retreat
        var nominal := flat_coping()
        flat.x = original*nominal/edge if original < edge else nominal+original-edge
        return flat


var deck: Deck


func configure(frame: Transform3D, project: Callable) -> void:
    var values: Array[Vector3] = []
    var inverse := frame.affine_inverse()
    for row: Array in Archive.data.coordinates:
        var local := inverse*(project.call(row[0],row[1]) as Vector3)
        values.append(Vector3(local.z,local.x,float(row[2])))
    if values[0].x>values[-1].x: values.reverse()
    if values[0].x > -150.0 or values[-1].x < 150.0: return
    var alignment := Deck.new()
    alignment.frame = frame
    alignment.is_island = true
    var registration := _at(values,0.0).y
    # Keep the existing modeled dock center and street paths. Reduce the XY
    # registration correction before reaching the published Court approach.
    for z in range(-150,151,10):
        var row := _at(values,float(z))
        row.y -= registration*(1.0-smoothstep(29.0,94.0,absf(float(z))))
        alignment.rows.append(row)
    deck = alignment


func align(point: Vector3, fitted: Vector3) -> Vector3:
    var weight := _weight(point)
    if weight==0.0: return fitted
    var local := deck.frame.affine_inverse()*point
    # The existing dock Y is modeled. The source defines horizontal shape only.
    var target := deck.frame*deck.railway_center(local.z)
    return fitted.lerp(target,weight)


func ensure_dock(points: PackedVector3Array) -> PackedVector3Array:
    var result := points.duplicate()
    for i in result.size():
        result[i] = align(result[i],result[i])
    return result


func spacing(point: Vector3) -> float:
    var weight := _weight(point)
    if weight==0.0: return NAN
    var local := deck.frame.affine_inverse()*point
    return lerpf(MODEL_HALF_WIDTH,deck.rail_offset(local.z),weight)


func _weight(point: Vector3) -> float:
    if deck==null: return 0.0
    var local := deck.frame.affine_inverse()*point
    if absf(local.z)>=APPROACH_END or absf(local.x)>18.0 or absf(local.y)>6.0:
        return 0.0
    return 1.0-smoothstep(DOCK_HOLD,APPROACH_END,absf(local.z))


static func _at(points: Array[Vector3], z: float) -> Vector3:
    for i in range(1,points.size()):
        if points[i].x<z: continue
        var fraction := clampf((z-points[i-1].x)/(points[i].x-points[i-1].x),0.0,1.0)
        var row := points[i-1].lerp(points[i],fraction)
        row.x = z
        return row
    return Vector3(z,points[-1].y,points[-1].z)
