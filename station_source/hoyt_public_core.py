"""Publish Hoyt's four public passenger centerlines as station-local XY sections."""
import argparse
import json
from pathlib import Path

import pyogrio
import shapely
from pyproj import Transformer
from shapely.geometry import LineString, Point

US_FOOT_M = .3048006096
ROADS = {610: "IND-A-3", 1125: "IND-E-2", 1119: "IND-E-1", 618: "IND-A-4"}


def sample(database, pin_lat, pin_lon):
    to_state = Transformer.from_crs(4326, 2263, always_xy=True)
    to_wgs = Transformer.from_crs(2263, 4326, always_xy=True)
    pin = Point(to_state.transform(pin_lon, pin_lat))
    _, ids, wkb, fields = pyogrio.raw.read(
        database, layer="DOS_Track_Network", columns=["RouteId"],
        fids=list(ROADS), return_fids=True,
    )
    lines = {}
    for fid, road, geometry in zip(ids, fields[0], shapely.from_wkb(wkb)):
        assert ROADS[int(fid)] == road
        lines[road] = min(shapely.get_parts(shapely.force_2d(geometry)),
                          key=lambda line: line.distance(pin))
    reference = lines["IND-E-1"]
    along = reference.project(pin)
    a = reference.interpolate(along - 30)
    b = reference.interpolate(along + 30)
    dx, dy = b.x - a.x, b.y - a.y
    norm = (dx * dx + dy * dy) ** .5
    ux, uy = dx / norm, dy / norm
    nx, ny = -uy, ux
    anchor = reference.interpolate(along)

    def xy(z, x):
        return anchor.x + (z * ux + x * nx) / US_FOOT_M, anchor.y + (z * uy + x * ny) / US_FOOT_M

    def offsets(z):
        tx, ty = xy(z, 0)
        transect = LineString((xy(z, -34), xy(z, 34)))
        result = []
        for road in ROADS.values():
            hits = [hit for hit in shapely.get_parts(lines[road].intersection(transect))
                    if hit.geom_type == "Point" and not hit.is_empty]
            if len(hits) != 1:
                raise ValueError(f"{road} at {z} m has {len(hits)} intersections")
            result.append(((hits[0].x - tx) * nx + (hits[0].y - ty) * ny) * US_FOOT_M)
        if sorted(result) != result:
            raise ValueError(f"Roads exchange sides at {z} m")
        return result

    zero = offsets(0)
    centre = (zero[1] + zero[2]) * .5

    def wgs(z):
        lon, lat = to_wgs.transform(*xy(z, centre))
        return [round(lat, 9), round(lon, 9)]

    return {"source": "https://data.ny.gov/d/dyuj-5if7",
            "scope": "A42 public stopping roads only; no surveyed platform edges, depth or turnout topology",
            "fids": list(ROADS), "roads": list(ROADS.values()), "origin": wgs(0), "along": wgs(60),
            "sections": [[z, *(round(x - centre, 4) for x in offsets(z))]
                         for z in range(-130, 131, 10)]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("database", type=Path)
    parser.add_argument("station_evidence", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    pin = json.loads(args.station_evidence.read_text())["stations"]["A42"]
    archive = sample(args.database, pin["lat"], pin["lon"])
    args.out.write_text(json.dumps(archive, separators=(",", ":"), ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
