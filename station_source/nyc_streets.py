"""Pack NYC CSCL at-grade streets with the existing StreetSurface format."""
import argparse
import json
from pathlib import Path

from shapely.geometry import LineString

TYPES = {"1": 1, "2": 2, "6": 3, "10": 1}


def pack_road(record):
    style = TYPES.get(str(record.get("rw_type", "")))
    if style is None or str(record.get("status", "")) != "2":
        return
    if tuple(str(record.get(field, "")) for field in ("from_level_code", "to_level_code")) != ("13", "13"):
        return
    geometry = record.get("the_geom")
    if not geometry:
        return
    try:
        metres = float(record.get("streetwidth", 0)) * .3048
    except (ValueError, TypeError):
        metres = 0.0
    width = round(metres * 10) if 1.5 <= metres <= 39.0 else 0
    lines = geometry["coordinates"] if geometry["type"] == "MultiLineString" else [geometry["coordinates"]]
    for line in lines:
        if len(line) < 2:
            continue
        projected = LineString([(lon * 84440.0, lat * 111047.0) for lon, lat in line])
        same = None
        packed = []
        for x, y in projected.simplify(.8, preserve_topology=False).coords:
            point = (round(y / 111047.0 * 100_000), round(x / 84440.0 * 100_000))
            if point != same:
                packed.extend(point)
                same = point
        if len(packed) >= 4:
            yield [style, width, packed]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manhattan_archive", type=Path)
    parser.add_argument("source_directory", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    city = json.loads(args.manhattan_archive.read_bytes())
    city["filter"] = ("All five boroughs; constructed streets, highways, alleys and paths "
                      "with both ends coded at grade. No bridge, tunnel or ramp geometry.")
    rows = city["streets"]
    borough_strokes = {"Manhattan": len(rows)}
    borough_segments = {"Manhattan": city["source_segments"]}
    for code, name in [(2,"Bronx"), (3,"Brooklyn"), (4,"Queens"), (5,"Staten Island")]:
        raw = json.loads((args.source_directory / f"cscl-{code}.json").read_bytes())
        if len(raw) >= 50_000 or len(raw) < 1_000:
            raise ValueError(f"Check the {name} query pagination: {len(raw)} records")
        old_count = len(rows)
        official_ids = set()
        for record in raw:
            strokes = list(pack_road(record))
            if strokes:
                official_ids.add(record["physicalid"])
                rows.extend(strokes)
        borough_strokes[name] = len(rows) - old_count
        borough_segments[name] = len(official_ids)
    city["borough_strokes"] = borough_strokes
    city["source_segments"] = sum(borough_segments.values())
    city["borough_source_segments"] = borough_segments
    args.output.write_text(json.dumps(city, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"{len(rows)} street strokes / {city['source_segments']} source segments:", borough_strokes)

if __name__ == "__main__":
    main()
