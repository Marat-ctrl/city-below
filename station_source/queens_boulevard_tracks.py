"""Extract the Queens Boulevard passenger track axes around Elmhurst."""

import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

US_FOOT = 1200 / 3937
ROLES = {"local": ("IND-D-1", "IND-D-2"), "express": ("IND-D-3", "IND-D-4")}
STOPS = ("G14", "G13", "G12", "G11")
ANCHORS = {
    "local": ((40.749669, -73.898453), (40.731397, -73.865768)),
    "express": ((40.753074, -73.906558), (40.731187, -73.865257)),
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("overview", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    network = json.loads(args.overview.read_text())
    stations = {stop["id"]: stop for stop in network["stations"]}
    to_feet = Transformer.from_crs(4326, 2263, always_xy=True)
    to_geo = Transformer.from_crs(2263, 4326, always_xy=True)

    def xy(latlon):
        return Point(*to_feet.transform(latlon[1], latlon[0]))

    def ll(position):
        lon, lat = to_geo.transform(position.x, position.y)
        return [round(lat, 9), round(lon, 9)]

    def middle(left, right):
        return Point((left.x + right.x) * .5, (left.y + right.y) * .5)

    def near(road, point):
        return road.interpolate(road.project(point))

    track_ids = sum(ROLES.values(), ())
    _, fids, features, columns = read(args.filegdb, layer="DOS_Track_Network",
                                     columns=["RouteId"], return_fids=True)
    roads = {}
    raw = {}
    for fid, feature, route in zip(fids, features, columns[0]):
        if route not in track_ids:
            continue
        path = linemerge(from_wkb(feature))
        if not isinstance(path, LineString) or any(row[2] != 0.0 for row in path.coords):
            raise ValueError(f"{route} mainline geometry or elevation coverage changed")
        role = next(role for role, ids in ROLES.items() if route in ids)
        start, end = [path.project(xy(anchor)) for anchor in ANCHORS[role]]
        if start > end:
            path = path.reverse()
            start, end = path.length - start, path.length - end
        roads[route] = substring(path, start, end)
        raw[route] = {"fid": int(fid), "coordinates": [ll(Point(*v[:2])) for v in roads[route].coords]}

    pairs = {}
    for role, (westbound, eastbound) in ROLES.items():
        first, second = roads[westbound], roads[eastbound]
        counts = round(first.length * US_FOOT / 8.0)
        points = []
        for i in range(counts + 1):
            a = first.interpolate(first.length * i / counts)
            b = near(second, a)
            points.append(ll(middle(a, b)) + [round(a.distance(b) * US_FOOT * .5, 6)])
        pairs[role] = {"anchors": ANCHORS[role], "axis": points}

    public_stops = {}
    for name in STOPS:
        stop = stations[name]
        pin = xy((stop["lat"], stop["lon"]))
        a, b = [near(roads[k], pin) for k in ROLES["local"]]
        local_midpoint = middle(a, b)
        p, q = [near(roads[k], local_midpoint) for k in ROLES["express"]]
        exp_midpoint = middle(p, q)
        # Positive x means south of the west-to-east axis in game coordinates.
        toward_eastbound = (exp_midpoint.distance(a) - exp_midpoint.distance(b)) * US_FOOT * .5
        public_stops[name] = {
            "centre": ll(local_midpoint),
            "local_half_spacing_m": round(a.distance(b) * US_FOOT * .5, 6),
            "express_half_spacing_m": round(p.distance(q) * US_FOOT * .5, 6),
            "express_centre_x_m": round(toward_eastbound, 6),
        }
    archive = {
        "source": "https://data.ny.gov/d/dyuj-5if7",
        "scope": "Four active passenger centre lines, Jackson Heights through Woodhaven; EPSG:2263 projected to WGS84. Z is zero in all source rows.",
        "coordinates": "[latitude, longitude]; axis rows append half spacing in metres.",
        "tracks": raw, "pairs": pairs, "stations": public_stops,
    }
    args.output.write_text(json.dumps(archive, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
