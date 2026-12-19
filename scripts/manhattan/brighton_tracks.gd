extends RefCounted

const EXPRESS_STOPS := ["D28","D31","D35","D39","D40"]
const LOCAL_STOPS := ["D27","D29","D30","D32","D33","D34","D37","D38"]
const THROUGH_OFFSET := 1.905
const LOCAL_OFFSET := 5.55
const ISLAND_LOCAL_OFFSET := 8.05
const BRIGHTON_MIDLINE := "res://data/mta_brighton_running_midline.json"

var _prospect := Vector3.INF
var _brighton_beach := Vector3.INF
var _beyond_terminal := Vector3.ZERO

func configure(placements: Array[Transform3D], by_id: Dictionary) -> void:
    if not by_id.has("D26") or not by_id.has("D40") or not by_id.has("D39"): return
    _prospect = placements[by_id["D26"]].origin
    var terminal := placements[by_id["D40"]]
    _brighton_beach = terminal.origin
    _beyond_terminal = terminal.basis.z
    if _beyond_terminal.dot(placements[by_id["D39"]].origin-_brighton_beach)>0.0:
        _beyond_terminal = -_beyond_terminal

static func four_tracks(id: String) -> bool:
    return id in EXPRESS_STOPS or id in LOCAL_STOPS

static func platform_shift(id: String) -> float:
    return LOCAL_OFFSET-THROUGH_OFFSET if id in LOCAL_STOPS else 0.0

static func matched_height(point: Vector3, prospect: Vector3) -> float:
    # Brighton's local and express tracks run at the same modeled level south of Prospect Park.
    if absf(point.x-prospect.x)>1250.0 or point.z>13775.0: return 0.0
    return smoothstep(-210.0,-32.0,point.z-prospect.z)

func local_width(point: Vector3, stop: String, station_distance: float, platform_half: float) -> float:
    if not _brighton_beach.is_finite() or absf(point.x-_prospect.x)>1250.0: return THROUGH_OFFSET
    var to_south := point.z-_prospect.z
    if to_south<105.0: return THROUGH_OFFSET
    var departing_terminal := point.z>_brighton_beach.z-450.0
    var from_terminal := (point-_brighton_beach).dot(_beyond_terminal) if departing_terminal else -INF
    var mainline := smoothstep(105.0,290.0,to_south)*(1.0-smoothstep(119.0,360.0,from_terminal))
    if mainline<=0.0: return THROUGH_OFFSET
    var span := (1.0-smoothstep(platform_half+12.0,platform_half+79.0,station_distance)) if stop in EXPRESS_STOPS else 0.0
    return lerpf(THROUGH_OFFSET,lerpf(LOCAL_OFFSET,ISLAND_LOCAL_OFFSET,span),mainline)
