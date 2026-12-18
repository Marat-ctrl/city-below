import json
import math
import sys
from pathlib import Path

def simplify(points, tolerance=0.8):
    if len(points) < 3:
        return points
    ax, ay = points[0]
    bx, by = points[-1]
    dx, dy = (bx - ax) * 84_440, (by - ay) * 111_047
    length_sq = dx * dx + dy * dy
    farthest = 0.0
    farthest_index = 0
    for i, (x, y) in enumerate(points[1:-1], 1):
        px, py = (x - ax) * 84_440, (y - ay) * 111_047
        fraction = min(1.0, max(0.0, (px * dx + py * dy) / length_sq)) if length_sq else 0
        distance_sq = (px - fraction * dx) ** 2 + (py - fraction * dy) ** 2
        if distance_sq > farthest:
            farthest = distance_sq
            farthest_index = i
    if farthest <= tolerance * tolerance:
        return [points[0], points[-1]]
    return simplify(points[:farthest_index + 1], tolerance)[:-1] + simplify(points[farthest_index:], tolerance)

def pavement_dm(record):
    try:
        metres = float(record.get("streetwidth", 0)) * 0.3048
    except (ValueError, TypeError):
        metres = 0.0
    if not math.isfinite(metres):
        metres = 0
    if not 1.5 <= metres <= 39.0:
        return 0
    return round(metres * 10)

directory = Path(sys.argv[1])
raw_streets = json.loads((directory / "official_cscl.json").read_bytes())
types = {"1": 1, "2": 2, "6": 3, "10": 1}
compact = []
source_ids = set()
for record in raw_streets:
    road_type = types.get(record.get("rw_type"))
    if record.get("status") != "2" or road_type is None:
        continue
    if (record.get("from_level_code"), record.get("to_level_code")) != ("13", "13"):
        continue
    if not record.get("the_geom"):
        continue
    source_ids.add(record["physicalid"])
    width = pavement_dm(record)
    for line in record["the_geom"]["coordinates"]:
        coords = []
        last = None
        for lon, lat in simplify(line):
            point = (round(lat * 100_000), round(lon * 100_000))
            if point != last:
                coords.extend(point)
                last = point
        if len(coords) >= 4:
            compact.append([road_type, width, coords])
assert len(compact) > 10_000
metadata = {
    "format": 1,
    "source": "NYC Open Data NYC Street Centerline (CSCL), Office of Technology and Innovation",
    "source_url": "https://data.cityofnewyork.us/dataset/Centerline/inkn-q76z",
    "metadata_url": "https://github.com/CityOfNewYork/nyc-geo-metadata/blob/main/Metadata/Metadata_StreetCenterline.md",
    "retrieved_utc": "2026-12-18",
    "filter": "Manhattan borough, constructed, both endpoints coded at grade; street/highway/path/alley. No bridge, tunnel or ramp geometry.",
    "encoding": "Rows are [style, paved_width_decimetres_or_0, [latitude_e5,longitude_e5,...]]; styles 1 street/alley, 2 highway, 3 path. Coordinates simplified to 0.8 m before quantizing. Zero widths use schematic defaults in game.",
    "source_segments": len(source_ids),
    "streets": compact,
}
p = directory / "manhattan_street_centerlines.json"
p.write_text(json.dumps(metadata, ensure_ascii=False, separators=(",", ":")) + "\n")
print(p, p.stat().st_size, "bytes", len(compact), "strokes", len(source_ids), "official segments")
