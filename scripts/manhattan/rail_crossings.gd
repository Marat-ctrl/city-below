extends RefCounted
## Separate documented levels without changing the horizontal route or deleting either track.

# MTA/City transfer documents establish which tracks cross above. Offsets and
# taper distances are game dimensions, not measured rail elevations.
const JAY := Vector2(2265.12,948.85)
const LEXINGTON := Vector2(3644.24,-6396.28)
const LIVONIA := Vector2(9594.29,4106.06)
const FULTON := Vector2(432.70,-1120.0)
const DELANCEY := Vector2(2195.31,-1971.53)
const SIXTH_AV := Vector2(1464.34,-4066.23)
const BOTANIC := Vector2(4654.805,3323.163)
const BOWLING := Vector2(47.51,-514.49)
const LORIMER := Vector2(5279.90,-1482.02)
const VERNON := Vector2(5183.28,-4627.07)
const ATLANTIC_FOURTH := Vector2(3051.0,1766.0)
const CANAL_BRIDGE := Vector2(1197.0,-1920.0)
const WEST_FOURTH := Vector2(1155.8,-3504.4)
const HERALD_SQUARE := Vector2(2225.2,-5434.5)


static func offset(point: Vector3, route: String) -> float:
    var at := Vector2(point.x,point.z)
    var correction := 0.0
    if route in ["N","R","W"]:
        correction -= 6.0 * _near(at,JAY,164.0,414.0)
        correction -= 6.2 * _near(at,BOWLING,37.0,198.0)
    if route in ["E","F","FX","M"]:
        correction -= 6.0 * _near(at,LEXINGTON,293.0,630.0)
    if route in ["3","4"]:
        correction += 5.75 * _near(at,LIVONIA,228.0,530.0)
    if route in ["A","C"]:
        correction -= 5.9 * _near(at,FULTON,190.0,430.0)
    if route in ["F","FX"]:
        correction -= 5.7 * _near(at,DELANCEY,133.0,380.0)
    if route == "L":
        correction -= 5.3 * _near(at,SIXTH_AV,118.0,375.0)
    if route in ["2","3","4","5"]:
        correction -= 5.7 * _near(at,BOTANIC,183.0,450.0)
    if route == "G":
        correction -= 5.8 * _near(at,LORIMER,197.0,500.0)
        correction -= 6.0 * _near(at,VERNON,139.0,422.0)
    if route in ["D","N","R"]:
        correction -= 5.5 * _near(at,ATLANTIC_FOURTH,191.0,466.0)
    if route in ["B","D"]:
        correction -= 12.2 * _sixth_avenue_express(at)
    return correction


static func canal_bridge_offset(point: Vector3) -> float:
    return -3.5 * _near(Vector2(point.x,point.z),CANAL_BRIDGE,119.0,312.0)


static func _sixth_avenue_express(point: Vector2) -> float:
    var axis := HERALD_SQUARE-WEST_FOURTH
    var length := axis.length()
    var heading := axis/length
    var offset := point-WEST_FOURTH
    if absf(offset.cross(heading))>115.0: return 0.0
    var chainage := offset.dot(heading)
    return smoothstep(135.0,632.0,chainage)*(1.0-smoothstep(1475.0,length-130.0,chainage))


static func _near(a: Vector2,b: Vector2,plateau: float,tail: float) -> float:
    var squared := a.distance_squared_to(b)
    if squared>=tail*tail: return 0.0
    if squared<=plateau*plateau: return 1.0
    return 1.0-smoothstep(plateau,tail,sqrt(squared))
