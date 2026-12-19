extends RefCounted

const LEGACY := "R62A"
const UNIT := ["A","B","B","B","A"]
const ROUTES := {
    "R142":["2","4","5"],
    "R160B":["E","F","FX","R"],
    "R211A":["A","B","C","D","H"],
    "R211T":["G"],
    "R179":["J","Z"],
    "R188":["7","7X"],
}

# Geometry of the assets in this project, in metres above railhead. Door arrays
# are native model Z, ordered cab to rear; left is negative native X.
const GEOMETRY := {
    "R62A":{
        "asset_prefix":"res://assets/trains/r62a","car_pitch":15.6464,"consist_count":10,
        "half_truck_span":5.35,"half_width":1.35,"half_length":7.49,"car_height":3.42,
        "floor_y":1.11125,"door_half_width":.634,"door_height":1.905,"door_travel":.636,
        "threshold_x":1.35,"aisle_half_width":.72,"cab_partition_z":-6.32,
        "cab_left":[-4.8006,0.0,4.8006],"cab_right":[-4.8006,0.0,4.8006],
        "body_left":[-4.8006,0.0,4.8006],"body_right":[-4.8006,0.0,4.8006],
    },
    "R142":{
        "asset_prefix":"res://assets/trains/r142/r142","car_pitch":15.6464,"consist_count":10,
        "half_truck_span":5.4864,"bogie_wheelbase":2.0828,"half_width":1.34,"half_length":7.635,"car_height":3.622675,
        "floor_y":1.13665,"door_half_width":.6858,"door_height":1.905,"door_travel":.699,
        "threshold_x":1.33985,"aisle_half_width":.66,"cab_partition_z":-6.28,
        "cab_left":[-4.55,.42,5.37],"cab_right":[-4.55,.42,5.37],
        "body_left":[-5.37,-.42,4.55],"body_right":[-4.55,.42,5.37],
    },
    "R160B":{
        "asset_prefix":"res://assets/trains/r160/r160","car_pitch":18.352,"consist_count":10,
        "half_truck_span":6.7945,"bogie_wheelbase":2.0828,"half_width":1.48945,"half_length":9.02,"car_height":3.665,
        "floor_y":1.1557,"door_half_width":.635,"door_height":1.905,"door_travel":.648,
        "threshold_x":1.524,"aisle_half_width":.72,"cab_partition_z":-7.22,
        "cab_left":[-6.00,-1.70,2.59,6.88],"cab_right":[-6.00,-1.70,2.59,6.88],
        "body_left":[-6.74,-2.25,2.25,6.74],"body_right":[-6.74,-2.25,2.25,6.74],
    },
    "R211A":{
        "asset_prefix":"res://assets/trains/r211/r211a","car_pitch":18.4404,"consist_count":10,
        "half_truck_span":6.7945,"bogie_wheelbase":2.0828,"half_width":1.49225,"half_length":8.97,"car_height":3.6652,
        "floor_y":1.1557,"door_half_width":.7366,"door_height":1.905,"door_travel":.744,
        "threshold_x":1.524,"aisle_half_width":.72,"cab_partition_z":-7.20,
        "cab_left":[-6.0902,-1.7722,2.5458,6.8638],"cab_right":[-6.0902,-1.7722,2.5458,6.8638],
        "body_left":[-6.7678,-2.2560,2.2558,6.7677],"body_right":[-6.7678,-2.2560,2.2558,6.7677],
    },
    "R211T":{
        "asset_prefix":"res://assets/trains/r211t/r211t","car_pitch":18.4404,"consist_count":5,
        "half_truck_span":6.7945,"bogie_wheelbase":2.0828,"half_width":1.49225,"half_length":8.97,"car_height":3.6652,
        "floor_y":1.1557,"door_half_width":.7366,"door_height":1.905,"door_travel":.744,
        "threshold_x":1.524,"aisle_half_width":.72,"cab_partition_z":-7.20,
        "cab_left":[-6.0902,-1.7722,2.5458,6.8638],"cab_right":[-6.0902,-1.7722,2.5458,6.8638],
        "body_left":[-6.7678,-2.2560,2.2558,6.7677],"body_right":[-6.7678,-2.2560,2.2558,6.7677],
    },
    "R179":{
        "asset_prefix":"res://assets/trains/r179/r179","car_pitch":18.4404,"consist_count":8,
        "half_truck_span":6.7945,"bogie_wheelbase":2.0828,"half_width":1.481,"half_length":9.02,"car_height":3.6576,
        "floor_y":1.138,"door_half_width":.635,"door_height":1.905,"door_travel":.650,
        "threshold_x":1.506,"aisle_half_width":.72,"cab_partition_z":-7.24,
        "cab_left":[-6.11,-1.78,2.56,6.90],"cab_right":[-6.11,-1.78,2.56,6.90],
        "body_left":[-6.78,-2.26,2.26,6.78],"body_right":[-6.78,-2.26,2.26,6.78],
        "consist_types":["A","B","B","A","A","B","B","A"],"rear_cabs":[3,7],
        "serials":[3050,3051,3052,3053,3054,3055,3056,3057],
    },
    "R188":{
        "asset_prefix":"res://assets/trains/r188/r188","car_pitch":15.6464,"consist_count":11,
        "half_truck_span":5.4864,"bogie_wheelbase":2.0828,"half_width":1.3105,"half_length":7.635,"car_height":3.622675,
        "floor_y":1.13665,"door_half_width":.6858,"door_height":1.905,"door_travel":.699,
        "threshold_x":1.33985,"aisle_half_width":.66,"cab_partition_z":-6.28,
        "cab_left":[-4.55,.42,5.37],"cab_right":[-4.55,.42,5.37],
        "body_left":[-5.37,-.42,4.55],"body_right":[-4.55,.42,5.37],
        "consist_types":["A","C","B","B","A","A","B","B","B","C","A"],"rear_cabs":[4,10],
        "serials":[7811,7812,7813,7814,7815,7816,7817,7818,7819,7820,7821],
    },
}

static var _profiles: Dictionary = {}


static func get_profile(model_id: String) -> Dictionary:
    if not GEOMETRY.has(model_id): return {}
    if not _profiles.has(model_id):
        var profile: Dictionary = GEOMETRY[model_id].duplicate(true)
        var formation: Array = profile.get("consist_types",[])
        if formation.is_empty():
            for i in int(profile.consist_count):
                formation.append(UNIT[i % UNIT.size()])
        var rear_cabs: Array = profile.get("rear_cabs",[])
        if not profile.has("rear_cabs"):
            for i in range(UNIT.size()-1,formation.size(),UNIT.size()):
                rear_cabs.append(i)
        formation.make_read_only()
        rear_cabs.make_read_only()
        profile["id"] = model_id
        profile["consist_types"] = formation
        profile["rear_cabs"] = rear_cabs
        if profile.has("serials"):
            profile.serials.make_read_only()
        for key: String in ["cab_left","cab_right","body_left","body_right","body_c_left","body_c_right"]:
            if profile.has(key):
                profile[key].make_read_only()
        profile.make_read_only()
        _profiles[model_id] = profile
    return _profiles[model_id]


static func is_candidate(route: String, model_id: String) -> bool:
    return route in ROUTES.get(model_id,[])


static func consist_count(model_id: String, route := "") -> int:
    if model_id == LEGACY and route == "GS": return 6
    if model_id == "R211A" and route == "H": return UNIT.size()
    return int(get_profile(model_id).get("consist_count",0))


static func car_kind(model_id: String, car_index: int) -> String:
    if car_index < 0 or car_index >= consist_count(model_id): return ""
    return String(get_profile(model_id).consist_types[car_index])


static func cab_reversed(model_id: String, car_index: int) -> bool:
    return car_kind(model_id,car_index) == "A" and car_index in get_profile(model_id).rear_cabs


static func serial_at(model_id: String, physical_car: int) -> int:
    var serials: Array = get_profile(model_id).get("serials",[])
    return int(serials[physical_car]) if physical_car >= 0 and physical_car < serials.size() else 0


static func door_slots(model_id: String, kind: String, reversed: bool, side: int) -> Array[float]:
    var slots: Array[float] = []
    var profile := get_profile(model_id)
    if profile.is_empty() or kind not in ["A","B","C"] or absi(side) != 1: return slots
    var native_side := -side if reversed else side
    var flank := "left" if native_side < 0 else "right"
    var field := ("cab_" if kind == "A" else "body_")+flank
    if kind == "C" and profile.has("body_c_"+flank): field = "body_c_"+flank
    for offset: float in profile[field]:
        slots.append(-offset if reversed else offset)
    if reversed: slots.reverse()
    return slots


static func door_offsets(model_id: String, kind: String, side: int) -> PackedFloat32Array:
    return PackedFloat32Array(door_slots(model_id,kind,false,side))
