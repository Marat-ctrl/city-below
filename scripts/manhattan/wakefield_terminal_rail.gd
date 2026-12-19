extends RefCounted

const STATION := "201"
const ARCHIVE := "res://data/mta_wakefield_inbound_crossover.json"


static func movement(project: Callable) -> Dictionary:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary or String(archive.get("station_id","")) != STATION: return {}
    var path := PackedVector3Array()
    for sample: Array in archive.get("coordinates",[]):
        path.append(project.call(float(sample[0]),float(sample[1])))
    if path.size() < 3: return {}
    # Use the archived route in reverse: W3 is the simulator's normal
    # arriving track. After reversal, move through M to the outbound W2.
    return {"station_id":STATION,"berth_key":"wakefield:201","orient_away_from_berth":true,
        "movement_path":path}
