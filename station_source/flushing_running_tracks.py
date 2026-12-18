"""Extract the Flushing passenger running axes from MTA Track LRS."""

import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

TRACKS = ("IRT-C-1", "IRT-C-2", "IRT-C-M")
STOPS = ("716", "715", "714", "713", "712", "711", "710", "709", "708", "707", "706", "705", "702")
WEST = (40.74922, -73.93772)
EAST = (40.755802, -73.841687)
US_FOOT = 1200 / 3937


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("subway_overview", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    stations = {stop["id"]: stop for stop in json.loads(args.subway_overview.read_text())["stations"]}
    forward = Transformer.from_crs(4326, 2263, always_xy=True)
    reverse = Transformer.from_crs(2263, 4326, always_xy=True)

    def pin(stop):
        station = stations[stop]
        return Point(*forward.transform(station["lon"], station["lat"]))

    def geo_pin(latlon):
        return Point(*forward.transform(latlon[1], latlon[0]))

    def latlon(point):
        lon, lat = reverse.transform(point.x, point.y)
        return [round(lat, 9), round(lon, 9)]

    _, fids, features, columns = read(args.filegdb, layer="DOS_Track_Network",
                                     columns=["RouteId"], return_fids=True)
    tracks = {}
    raw = {}
    for fid, feature, route in zip(fids, features, columns[0]):
        if route not in TRACKS:
            continue
        line = linemerge(from_wkb(feature))
        if not isinstance(line, LineString):
            raise ValueError(f"{route} must be a continuous mainline feature")
        start = line.project(geo_pin(WEST))
        end = line.project(geo_pin(EAST))
        if start > end:
            line = line.reverse()
            start, end = line.length - start, line.length - end
        if any(vertex[2] != 0.0 for vertex in line.coords):
            raise ValueError(f"Track {route} has changed elevation coverage; recheck source")
        cut = substring(line, start, end)
        tracks[route] = cut
        raw[route] = {"fid": int(fid), "vertices": [latlon(Point(*v[:2])) for v in cut.coords]}
    south, north, centre = (tracks[track] for track in TRACKS)
    step = south.length / max(1, round(south.length * US_FOOT / 8))
    samples = []
    for j in range(1 + round(south.length / step)):
        a = south.interpolate(j * step)
        b = north.interpolate(north.project(a))
        at = Point((a.x + b.x) * .5, (a.y + b.y) * .5)
        samples.append(latlon(at) + [round(a.distance(b) * US_FOOT * .5, 6)])
    anchors = {}
    for stop in STOPS:
        at = pin(stop)
        a = south.interpolate(south.project(at))
        b = north.interpolate(north.project(at))
        middle = centre.interpolate(centre.project(at))
        centre_shift = (middle.distance(a) - middle.distance(b)) * US_FOOT * .5
        anchors[stop] = {
            "local_midpoint": latlon(Point((a.x + b.x) * .5, (a.y + b.y) * .5)),
            "outer_manhattan": latlon(a), "outer_flushing": latlon(b),
            "middle": latlon(middle), "middle_toward_flushing_m": round(centre_shift, 6),
            "width": round(a.distance(b) * US_FOOT * .5, 6),
        }
    payload = {
        "sources": ["https://data.ny.gov/d/dyuj-5if7", "https://data.ny.gov/d/g8es-h7gb",
                    "https://www.nyc.gov/assets/planning/download/pdf/plans/transportation/td_partonenorthcorona.pdf#page=65",
                    "https://www.nytransitmuseum.org/wp-content/uploads/2024/04/Worlds-Fair-Tour-Guide.pdf#page=8"],
        "scope": "Selected public passenger mainlines, east of Queensboro Plaza through Mets-Willets Point. MTA Track LRS XY only, not surveyed profiles or crossovers.",
        "coordinates": "EPSG:4326 [latitude, longitude]; local_axis rows add half-spacing in metres.",
        "tracks": raw,
        "local_axis": samples,
        "stops": anchors,
    }
    args.output.write_text(json.dumps(payload, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
