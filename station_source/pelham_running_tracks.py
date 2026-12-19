"""Extract the Pelham passenger running axes from MTA Track LRS."""

import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

TRACKS = ("IRT-P-2", "IRT-P-3", "IRT-P-M")
STOPS = ("619", "618", "617", "616", "615", "614", "613", "612", "611", "610", "609", "608", "607")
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
        start = line.project(pin("619"))
        end = line.project(pin("607"))
        if start > end:
            line = line.reverse()
            start, end = line.length - start, line.length - end
        if any(vertex[2] != 0.0 for vertex in line.coords):
            raise ValueError(f"Track {route} has changed elevation coverage; recheck source")
        cut = substring(line, max(0, start - 242 / US_FOOT), min(line.length, end - 120 / US_FOOT))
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
    for stop in STOPS[:-1]:
        at = pin(stop)
        a = south.interpolate(south.project(at))
        b = north.interpolate(north.project(at))
        middle = centre.interpolate(centre.project(at))
        anchors[stop] = {"nominal": latlon(at), "middle": latlon(middle),
                         "width": round(a.distance(b) * US_FOOT * .5, 6)}
    payload = {
        "sources": ["https://data.ny.gov/d/dyuj-5if7", "https://data.ny.gov/d/g8es-h7gb"],
        "scope": "Selected public passenger mainlines, 3 Av-138 St through the Parkchester approach. MTA Track LRS XY only, not surveyed profiles or crossovers.",
        "coordinates": "EPSG:4326 [latitude, longitude]; local_axis rows add half-spacing in metres.",
        "tracks": raw,
        "local_axis": samples,
        "stops": anchors,
    }
    args.output.write_text(json.dumps(payload, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
