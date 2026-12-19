"""Extract public Crosstown running-pair geometry for Greenpoint–Bedford."""

import argparse
import json
from math import ceil
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import force_2d, from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge

from crosstown_north import TRACKS, US_FOOT

STOPS = ("G26", "G28", "G29", "G30", "G31", "G32", "G33")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("overview", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    stops = {stop["id"]: stop for stop in json.loads(args.overview.read_text())["stations"]}
    forward = Transformer.from_crs(4326, 2263, always_xy=True)
    reverse = Transformer.from_crs(2263, 4326, always_xy=True)
    targets = [Point(forward.transform(stops[key]["lon"], stops[key]["lat"])) for key in STOPS]
    _, ids, features, columns = read(args.filegdb, layer="DOS_Track_Network",
        where="RouteId IN ('IND-E-1','IND-E-2')", columns=["RouteId"], return_fids=True)
    tracks = {}
    for fid, feature, route in zip(ids, features, columns[0]):
        if TRACKS[route] != int(fid):
            raise ValueError(f"Recheck MTA source release for {route}/{fid}")
        shape = linemerge(force_2d(from_wkb(feature)))
        parts = (shape,) if isinstance(shape, LineString) else shape.geoms
        track = min(parts, key=lambda section: section.distance(targets[0])+section.distance(targets[-1]))
        tracks[route] = track if track.project(targets[0])<track.project(targets[-1]) else track.reverse()
    a,b = (tracks[route] for route in TRACKS)
    sections = []
    for i, (start,end) in enumerate(zip(targets,targets[1:])):
        left = a.project(start)-12/US_FOOT
        right = a.project(end)+12/US_FOOT
        cuts = ceil((right-left)*US_FOOT/3.5)
        coordinates = []
        for step in range(cuts+1):
            one = a.interpolate(left+(right-left)*step/cuts)
            two = b.interpolate(b.project(one))
            lon,lat = reverse.transform((one.x+two.x)*.5,(one.y+two.y)*.5)
            coordinates.append([round(lat,9),round(lon,9),round(one.distance(two)*US_FOOT*.5,4)])
        widths = [point[2] for point in coordinates]
        if not (1.7<min(widths)<=max(widths)<9.0):
            raise ValueError((STOPS[i],min(widths),max(widths)))
        sections.append({"start":STOPS[i],"end":STOPS[i+1],"coordinates":coordinates})
        print(f"{STOPS[i]}–{STOPS[i+1]}: {len(coordinates)} samples, {min(widths):.2f}–{max(widths):.2f} m half spacing")
    result = {"schema":1,"tracks":TRACKS,"source":"https://data.ny.gov/d/dyuj-5if7","sections":sections,
              "scope":"Public passenger pair only. Samples are [lat, lon, half spacing in m]; no railhead levels or branch-track geometry."}
    args.output.write_text(json.dumps(result,separators=(",",":"))+"\n")


if __name__ == "__main__":
    main()
