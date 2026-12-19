extends RefCounted

const StreetArt := preload("res://scripts/manhattan/street_entrance_art.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const WALK_GAP := .08


static func between(a: Node3D,b: Node3D) -> bool:
    var first := footprint(a)
    var second := footprint(b)
    var height: Vector2 = first.height
    var other_height: Vector2 = second.height
    if minf(height.y,other_height.y)-maxf(height.x,other_height.x)<.20: return false
    for axis: Vector2 in [first.forward,first.side,second.forward,second.side]:
        var x := _range(first.corners,axis)
        var y := _range(second.corners,axis)
        if minf(x.y,y.y)-maxf(x.x,y.x)<=WALK_GAP: return false
    return true


static func footprint(entrance: Node3D) -> Dictionary:
    var at: Vector3 = entrance.street_position()
    var out: Vector3 = entrance.street_out()
    var forward := Vector2(out.x,out.z).normalized()
    var side := Vector2(-forward.y,forward.x)
    var site := Vector2(at.x,at.z)
    var hole: Array = entrance.street_hole()
    var half := float(hole[2])+.10 if not hole.is_empty() else 1.61
    var depth := float(hole[3])+.035 if not hole.is_empty() else .38
    var front := .28 if not hole.is_empty() else .59
    var top := 2.72
    match String(entrance.get_meta("street_finish","")):
        "chambers_iron": half = maxf(half,1.66)
        "cortlandt_glass": half = maxf(half,1.88)
        "battery_control_house":
            half = maxf(half,2.19)
            front = .36
            top = 3.83
        "hudson_canopy":
            half = maxf(half,2.21)
            depth = maxf(depth,clampf(float(hole[3])+1.35,7.1,10.0)-.63) if not hole.is_empty() else 6.47
            front = .68
            top = 4.18
        "times_square_plaza":
            half = maxf(half,Passage.HALF_WIDTH+StreetArt.PLAZA_CANOPY_OVERHANG)
            var throat := float(hole[3]) if not hole.is_empty() else 0.0
            depth = maxf(maxf(2.2,throat)+.29,StreetArt.plaza_canopy_depth(throat))
            front = StreetArt.PLAZA_CANOPY_FRONT+.02
            top = StreetArt.PLAZA_CANOPY_TOP
    var corners := PackedVector2Array()
    for length: float in [-depth,front]:
        for width: float in [-half,half]:
            corners.append(site+forward*length+side*width)
    return {"forward":forward,"side":side,"corners":corners,"height":Vector2(at.y-.18,at.y+top)}


static func _range(corners: PackedVector2Array,axis: Vector2) -> Vector2:
    var low := INF
    var high := -INF
    for corner: Vector2 in corners:
        var v := corner.dot(axis)
        low = minf(low,v)
        high = maxf(high,v)
    return Vector2(low,high)
