"""Generate the three public Court Sq G rail sections from NYCT's May 2026 LRS."""
import argparse
import json
from pathlib import Path

import pyogrio
import shapely
from pyproj import Transformer
from shapely.geometry import LineString, Point

US_FOOT_M = .3048006096
TRACKS = ("IND-E-1", "IND-E-2")


def sample_sections(database: Path, station: dict) -> list:
    _, _, wkb, fields = pyogrio.raw.read(
        database, layer="DOS_Track_Network", columns=["RouteId"],
        where="RouteId IN ('IND-E-1','IND-E-2')", return_fids=True,
    )
    rails = {route: [] for route in TRACKS}
    for route, geometry in zip(fields[0], shapely.from_wkb(wkb)):
        if geometry is None:
            continue
        for line in shapely.get_parts(geometry):
            rails[route].append(LineString([(p[0], p[1]) for p in line.coords]))
    to_feet = Transformer.from_crs(4326, 2263, always_xy=True)
    to_wgs84 = Transformer.from_crs(2263, 4326, always_xy=True)
    pin = Point(*to_feet.transform(station["lon"], station["lat"]))
    first, second = [min(rails[route], key=lambda line: line.distance(pin)) for route in TRACKS]
    chain = first.project(pin)
    lower = first.interpolate(chain - 18 / US_FOOT_M)
    upper = first.interpolate(chain + 18 / US_FOOT_M)
    dx, dy = upper.x - lower.x, upper.y - lower.y
    magnitude = (dx * dx + dy * dy) ** .5
    ux, uy = dx / magnitude, dy / magnitude
    nx, ny = -uy, ux
    origin = first.interpolate(chain)
    sections = []
    for along in (-35, 0, 35):
        qx = origin.x + along / US_FOOT_M * ux
        qy = origin.y + along / US_FOOT_M * uy
        perpendicular = LineString(((qx - 50 * nx, qy - 50 * ny), (qx + 50 * nx, qy + 50 * ny)))
        points = []
        for road in (first, second):
            hits = [hit for hit in shapely.get_parts(road.intersection(perpendicular))
                    if hit.geom_type == "Point" and not hit.is_empty]
            if len(hits) != 1:
                raise ValueError(f"{along:+} m: expected one passenger centerline per rail")
            points.append(hits[0])
        midpoint = ((points[0].x + points[1].x) / 2, (points[0].y + points[1].y) / 2)
        lon, lat = to_wgs84.transform(*midpoint)
        spacing = points[0].distance(points[1]) * US_FOOT_M
        sections.append({"relative_m": along, "midpoint": [round(lat, 8), round(lon, 8)],
                         "track_centers_m": round(spacing, 3)})
    return sections


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("database", type=Path)
    cli.add_argument("station_evidence", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    station = json.loads(args.station_evidence.read_text())["stations"]["G22"]
    output = {"source": "https://data.ny.gov/d/dyuj-5if7",
              "description": "Court Sq G public platform only. Horizontal sections through the two passenger track centerlines, 35 m apart in New York State Plane (EPSG:2263). No surveyed platform edge, depth or turnaround geometry.",
              "station": "G22", "tracks": list(TRACKS), "sections": sample_sections(args.database, station)}
    args.output.write_text(json.dumps(output, indent=2) + "\n")


if __name__ == "__main__":
    main()
