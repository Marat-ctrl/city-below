"""Resample the public Crosstown pair from 21 St to Greenpoint Av (XY only)."""

import argparse
import json
from math import ceil
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import force_2d, from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge

TRACKS = {"IND-E-1": 1119, "IND-E-2": 1125}
US_FOOT = 1200 / 3937
CUTS = ("G24", "G26")
MARGIN_M = 12.0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("subway_overview", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    stops = {stop["id"]: stop for stop in json.loads(args.subway_overview.read_text())["stations"]}
    forward = Transformer.from_crs(4326, 2263, always_xy=True)
    reverse = Transformer.from_crs(2263, 4326, always_xy=True)
    start, end = [Point(forward.transform(stops[key]["lon"], stops[key]["lat"])) for key in CUTS]
    _, ids, features, columns = read(args.filegdb, layer="DOS_Track_Network",
        where="RouteId IN ('IND-E-1','IND-E-2')", columns=["RouteId"], return_fids=True)
    tracks = {}
    for fid, feature, route in zip(ids, features, columns[0]):
        if TRACKS[route] != int(fid):
            raise ValueError(f"Recheck MTA source release for {route}/{fid}")
        shape = linemerge(force_2d(from_wkb(feature)))
        segments = (shape,) if isinstance(shape, LineString) else shape.geoms
        track = min(segments, key=lambda section: section.distance(start)+section.distance(end))
        tracks[route] = track if track.project(start) < track.project(end) else track.reverse()
    a, b = (tracks[route] for route in TRACKS)
    first = a.project(start)-MARGIN_M/US_FOOT
    last = a.project(end)+MARGIN_M/US_FOOT
    intervals = ceil((last-first)*US_FOOT/3.5)
    coordinates, widths = [], []
    for i in range(intervals+1):
        near = a.interpolate(first+(last-first)*i/intervals)
        far = b.interpolate(b.project(near))
        lon, lat = reverse.transform((near.x+far.x)*.5, (near.y+far.y)*.5)
        coordinates.append([round(lat, 9), round(lon, 9)])
        widths.append(near.distance(far)*US_FOOT)
    if not (3.0 < min(widths) <= max(widths) < 11.0):
        raise ValueError(f"Unexpected source running-pair separation: {min(widths):.2f}–{max(widths):.2f} m")
    data = {"schema": 1, "stops": CUTS, "tracks": TRACKS,
            "scope": "Public passenger-running midline XY. The game blends to existing dock frames and estimates elevation separately.",
            "sources": ["https://data.ny.gov/d/dyuj-5if7", "https://www.mta.info/schedules/subway/g-train",
                        "https://www.nyc.gov/assets/planning/download/pdf/plans/greenpoint-williamsburg/gw_feis_ch_16.pdf#page=10"],
            "source_pair_spacing_m": [round(min(widths), 2), round(max(widths), 2)], "coordinates": coordinates}
    args.output.write_text(json.dumps(data, separators=(",", ":"))+"\n")
    print(f"{len(coordinates)} public XY samples. Pair centre separation {min(widths):.2f}–{max(widths):.2f} m.")


if __name__ == "__main__":
    main()
