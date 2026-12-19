"""Extract the four public Culver running roads through Church Av, in plan only."""

import argparse
import json
from pathlib import Path

import pyogrio
import shapely
from pyproj import Transformer
from shapely.geometry import LineString, Point
from shapely.ops import linemerge

ROADS = ((802, "IND-B-1"), (839, "IND-B-3"), (853, "IND-B-4"), (829, "IND-B-2"))
US_FOOT_M = 1200 / 3937


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("database", type=Path)
    parser.add_argument("station_evidence", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    evidence = json.loads(args.station_evidence.read_text())["stations"]
    to_feet = Transformer.from_crs(4326, 2263, always_xy=True)
    to_wgs84 = Transformer.from_crs(2263, 4326, always_xy=True)

    def pin(station):
        row = evidence[station]
        return Point(*to_feet.transform(row["lon"], row["lat"]))

    origin = pin("F27")
    north = pin("F26")
    query = "RouteId IN (" + ",".join(repr(name) for _, name in ROADS) + ")"
    _, fids, blobs, (names,) = pyogrio.raw.read(
        args.database, layer="DOS_Track_Network", columns=["RouteId"],
        where=query, return_fids=True,
    )
    lines = {}
    for fid, name, blob in zip(fids, names, blobs):
        if (fid, name) in ROADS:
            geometry = linemerge(shapely.force_2d(shapely.from_wkb(blob)))
            lines[fid] = min(shapely.get_parts(geometry), key=origin.distance)
    west = lines[ROADS[0][0]]
    chain = west.project(origin)
    a, b = west.interpolate(chain - 100), west.interpolate(chain + 100)
    forward = ((b.x - a.x) / a.distance(b), (b.y - a.y) / a.distance(b))
    if (north.x - origin.x) * forward[0] + (north.y - origin.y) * forward[1] > 0:
        forward = (-forward[0], -forward[1])
    right = (forward[1], -forward[0])
    rows = []
    for z in range(-250, 251, 5):
        cx = origin.x + forward[0] * z / US_FOOT_M
        cy = origin.y + forward[1] * z / US_FOOT_M
        transect = LineString(((cx - 100 * right[0], cy - 100 * right[1]),
                               (cx + 100 * right[0], cy + 100 * right[1])))
        row = []
        for fid, _ in ROADS:
            hits = shapely.get_parts(lines[fid].intersection(transect))
            if len(hits) != 1 or hits[0].geom_type != "Point":
                row = []
                break
            lon, lat = to_wgs84.transform(hits[0].x, hits[0].y)
            row.append([round(lat, 9), round(lon, 9)])
        if row:
            rows.append([z, row])
    if not any(z == 0 for z, row in rows):
        raise ValueError("The four public passenger roads do not cross the station section")
    args.output.write_text(json.dumps({
        "source": "https://data.ny.gov/d/dyuj-5if7",
        "scope": "Public centerlines in plan. No surveyed platform edge, elevations, or relay.",
        "fids": [fid for fid, _ in ROADS],
        "rows": [row for _, row in rows],
        "first_z_m": rows[0][0], "last_z_m": rows[-1][0],
    }, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
