"""Fit the shared 6/6 express approach to the public Pelham outer rail axes."""

import argparse
import json
from pathlib import Path

import numpy as np
from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import Point
from shapely.ops import linemerge

FEET_TO_METRES = 1200 / 3937
OUTER = {"IRT-P-2", "IRT-P-3"}
MANHATTAN_JOIN = [40.808351, -73.934501]
PELHAM_JOIN = [40.812079, -73.928587]
MANHATTAN_TANGENT = [40.804138, -73.937594]


def unit(vector):
    return vector / np.linalg.norm(vector)


def taper(distance, length, shift, heading):
    t = min(1.0, distance / length)
    hold = (1 - t) ** 2
    return hold * ((1 + 2 * t) * shift + length * t * heading)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("pelham_archive", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    project = Transformer.from_crs(4326, 2263, always_xy=True).transform
    reverse = Transformer.from_crs(2263, 4326, always_xy=True).transform

    def metres(lat_lon):
        lat, lon = lat_lon[:2]
        return np.array(project(lon, lat)) * FEET_TO_METRES

    def latlon(at):
        lon, lat = reverse(*(at / FEET_TO_METRES))
        return [round(lat, 9), round(lon, 9)]

    _, fids, features, columns = read(args.filegdb, layer="DOS_Track_Network",
                                     columns=["RouteId"], return_fids=True)
    rails = {}
    feature_ids = {}
    for fid, feature, route in zip(fids, features, columns[0]):
        if route not in OUTER:
            continue
        axis = linemerge(from_wkb(feature))
        if axis.geom_type != "LineString" or any(vertex[2] != 0.0 for vertex in axis.coords):
            raise ValueError(f"Recheck the planar coverage for {route}")
        rails[route] = axis
        feature_ids[route] = int(fid)
    outer, opposite = rails["IRT-P-2"], rails["IRT-P-3"]
    start = metres(MANHATTAN_JOIN)
    end = metres(PELHAM_JOIN)
    offsets = [outer.project(Point(*(point / FEET_TO_METRES))) for point in (start, end)]
    length = abs(offsets[1] - offsets[0]) * FEET_TO_METRES
    samples = np.linspace(*offsets, 1 + round(length / 4))
    midpoints = []
    for along in samples:
        left = outer.interpolate(along)
        right = opposite.interpolate(opposite.project(left))
        if not 3.0 <= left.distance(right) * FEET_TO_METRES <= 8.0:
            raise ValueError("The two public running axes are not an ordinary left/right pair here")
        midpoints.append(np.array([left.x + right.x, left.y + right.y]) * (.5 * FEET_TO_METRES))
    existing = json.loads(args.pelham_archive.read_text())
    north = metres(existing["local_axis"][0])
    south = metres(MANHATTAN_TANGENT)
    # The public axes fix the central bend. The end tapers retain the join points and
    # tangents of the existing playable tunnel, rather than inventing a crossover.
    step = length / (len(midpoints) - 1)
    start_heading = unit(start - south) - (midpoints[1] - midpoints[0]) / step
    end_heading = unit(end - north) - (midpoints[-2] - midpoints[-1]) / step
    start_shift = start - midpoints[0]
    end_shift = end - midpoints[-1]
    path = []
    for i, point in enumerate(midpoints):
        distance = length * i / (len(midpoints) - 1)
        at = point + taper(distance, 94.0, start_shift, start_heading)
        at += taper(length - distance, 54.0, end_shift, end_heading)
        path.append(latlon(at))
    lines = ["{", '  "source": "https://data.ny.gov/d/dyuj-5if7",',
             f'  "features": {json.dumps(feature_ids, sort_keys=True)},',
             '  "scope": "Horizontal midpoint of IRT-P-2 and IRT-P-3 between modeled join points. Not an elevation or crossover survey.",',
             '  "path": [']
    lines += ["    " + json.dumps(row) + ("," if i < len(path) - 1 else "")
              for i, row in enumerate(path)]
    lines += ["  ]", "}", ""]
    args.output.write_text("\n".join(lines))


if __name__ == "__main__":
    main()
