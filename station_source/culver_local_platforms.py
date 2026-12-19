"""Sample the public local rail centerlines at Bergen, 15 St and Fort Hamilton Pkwy."""
import argparse
import json
from pathlib import Path

import pyogrio
import shapely
from pyproj import Transformer
from shapely.geometry import LineString, Point

US_FOOT_M = .3048006096
TRACKS = ("IND-B-1", "IND-B-2")
CROSSTOWN = ("IND-E-1", "IND-E-2")


def station_section(rails, pin, to_wgs84, bergen=False):
    first, second = [min(rails[route], key=lambda line: line.distance(pin)) for route in TRACKS]
    chain = first.project(pin)
    a = first.interpolate(chain - 18 / US_FOOT_M)
    b = first.interpolate(chain + 18 / US_FOOT_M)
    dx, dy = b.x - a.x, b.y - a.y
    magnitude = (dx * dx + dy * dy) ** .5
    ux, uy = dx / magnitude, dy / magnitude
    nx, ny = -uy, ux
    origin = first.interpolate(chain)

    def coordinates(road, qx, qy):
        across = LineString(((qx - 90 * nx, qy - 90 * ny), (qx + 90 * nx, qy + 90 * ny)))
        hits = [hit for hit in shapely.get_parts(road.intersection(across))
                if hit.geom_type == "Point" and not hit.is_empty]
        if len(hits) != 1:
            raise ValueError(f"Expected one centerline intersection; got {len(hits)}")
        return (hits[0].x - qx) * nx + (hits[0].y - qy) * ny

    def parallel_anchor(z, transverse):
        lon, lat = to_wgs84.transform(origin.x + z / US_FOOT_M * ux + transverse * nx,
                                      origin.y + z / US_FOOT_M * uy + transverse * ny)
        return [round(lat, 8), round(lon, 8)]

    middle = (coordinates(first, origin.x, origin.y) + coordinates(second, origin.x, origin.y)) / 2
    sections = []
    for z in range(-120, 121, 10):
        qx = origin.x + z / US_FOOT_M * ux
        qy = origin.y + z / US_FOOT_M * uy
        left, right = sorted([coordinates(first, qx, qy), coordinates(second, qx, qy)])
        sections.append([z, round(((left + right) / 2 - middle) * US_FOOT_M, 3),
                         round((right - left) * US_FOOT_M, 3)])
    section = {"origin": parallel_anchor(0, middle), "along": parallel_anchor(50, middle),
               "sections": sections}
    if bergen:
        joins = []
        for local, road in zip((first, second), CROSSTOWN):
            endpoints = [Point(end) for line in rails[road] for end in (line.coords[0], line.coords[-1])]
            join = min(endpoints, key=pin.distance)
            residual = join.distance(local) * US_FOOT_M
            along = ((join.x - origin.x) * ux + (join.y - origin.y) * uy) * US_FOOT_M
            if residual > .10 or not 112 < abs(along) < 126:
                raise ValueError(f"{road} does not meet its Culver road on the public Bergen approach: {residual:.3f}m, {along:.3f}m")
            joins.append(round(along, 3))
        if joins[0] * joins[1] <= 0:
            raise ValueError("Both Crosstown roads must join on the same side of Bergen St")
        section["joined_m"] = joins
        nearest_join = min(joins, key=abs)
        section["sections"] = [row for row in sections
                               if row[0] * nearest_join <= 0 or abs(row[0]) < abs(nearest_join)]
    return section


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("database", type=Path)
    parser.add_argument("station_evidence", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    _, _, wkb, fields = pyogrio.raw.read(
        args.database, layer="DOS_Track_Network", columns=["RouteId"],
        where="RouteId IN ('IND-B-1','IND-B-2','IND-E-1','IND-E-2')", return_fids=True,
    )
    rails = {route: [] for route in TRACKS + CROSSTOWN}
    for route, geometry in zip(fields[0], shapely.from_wkb(wkb)):
        if geometry is None:
            continue
        for line in shapely.get_parts(geometry):
            rails[route].append(LineString([(p[0], p[1]) for p in line.coords]))
    to_feet = Transformer.from_crs(4326, 2263, always_xy=True)
    to_wgs84 = Transformer.from_crs(2263, 4326, always_xy=True)
    evidence = json.loads(args.station_evidence.read_text())["stations"]
    stations = {}
    for station in ("F20", "F25", "F26"):
        mark = evidence[station]
        pin = Point(*to_feet.transform(mark["lon"], mark["lat"]))
        stations[station] = station_section(rails, pin, to_wgs84, station == "F20")
    archive = {"source": "https://data.ny.gov/d/dyuj-5if7",
               "scope": "Public F/G local centerlines only. No express, yard, edge or grade survey.",
               "tracks": list(TRACKS), "bergen_connecting_roads": list(CROSSTOWN), "columns": ["along_m", "midpoint_offset_m", "track_centers_m"],
               "stations": stations}
    args.output.write_text(json.dumps(archive, separators=(",", ":"), ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
