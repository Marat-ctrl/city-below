extends RefCounted

const STATION := "247"
const ARCHIVE := "res://data/mta_flatbush_terminal_crossovers.json"


static func crossovers(project: Callable) -> Dictionary:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary or String(archive.get("station_id","")) != STATION: return {}
    var diagonals: Array[PackedVector3Array] = []
    for link: Dictionary in archive.get("links",[]):
        var centreline := PackedVector3Array()
        for sample: Array in link.get("coordinates",[]):
            centreline.append(project.call(float(sample[0]),float(sample[1])))
        if centreline.size() < 2: return {}
        diagonals.append(centreline)
    if diagonals.size() != 2: return {}
    return {"station_id":STATION,"berth_key":"flatbush:247",
        "orient_away_from_berth":true,"diagonals":diagonals}
