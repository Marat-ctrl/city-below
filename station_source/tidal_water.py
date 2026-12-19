#!/usr/bin/env python3
"""Build the visual tidal surface from NYC's waterbody polygons."""
import argparse
import json
import math
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import urlopen

from shapely import constrained_delaunay_triangles, make_valid, orient_polygons, transform, union_all
from shapely.geometry import box, shape

CAPE_LAT = 40.70078
CAPE_LON = -74.01419
EAST_SCALE = 111320 * math.cos(math.radians(CAPE_LAT))
SOUTH_SCALE = 111047
TILE_M = 2400
SOURCE = "https://data.cityofnewyork.us/resource/pjs3-c3z5.geojson"
DATASET = "https://data.cityofnewyork.us/Environment/NYC-Planimetric-Database-Hydrography/pjs3-c3z5"
QUERY = {"$where": "feat_code in ('2620','2660')", "$limit": "500", "$order": "source_id"}


def project(x, y):
    return (x - CAPE_LON) * EAST_SCALE, (CAPE_LAT - y) * SOUTH_SCALE


def polygons(geometry):
    if geometry.geom_type == "Polygon":
        yield geometry
    elif geometry.geom_type in ("MultiPolygon", "GeometryCollection"):
        for part in geometry.geoms:
            yield from polygons(part)


def load_features(local):
    if local:
        return json.loads(local.read_text())["features"]
    with urlopen(SOURCE + "?" + urlencode(QUERY), timeout=45) as stream:
        return json.load(stream)["features"]


def tile_polygons(water, bounds):
    x0, z0, x1, z1 = bounds.bounds
    for i in range(math.floor(x0 / TILE_M), math.ceil(x1 / TILE_M)):
        for j in range(math.floor(z0 / TILE_M), math.ceil(z1 / TILE_M)):
            tile = box(i * TILE_M, j * TILE_M, (i + 1) * TILE_M, (j + 1) * TILE_M)
            yield i, j, water.intersection(tile)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--geojson", type=Path, help="Use a saved NYC Open Data response")
    parser.add_argument("--output", type=Path, default=Path("data/nyc_tidal_water.json"))
    args = parser.parse_args()
    features = load_features(args.geojson)
    mapped = box(*project(-74.315, 40.916), *project(-73.755, 40.485))
    originals = []
    for feature in features:
        geometry = feature.get("geometry")
        if not geometry:
            continue
        projected = transform(make_valid(shape(geometry)), project, interleaved=False)
        originals.extend(polygons(projected))
    water = make_valid(union_all(originals).intersection(mapped).simplify(3, preserve_topology=True))
    tiles = []
    count = 0
    for i, j, clipped in tile_polygons(water, mapped):
        vertices = []
        for polygon in polygons(clipped):
            if polygon.area < 5:
                continue
            for triangle in constrained_delaunay_triangles(polygon).geoms:
                if triangle.area < 0.08:
                    continue
                ring = orient_polygons(triangle).exterior.coords[:3]
                vertices.extend(round(n, 2) for x, z in ring for n in (x - i * TILE_M, z - j * TILE_M))
                count += 1
        if vertices:
            tiles.append([i, j, vertices])
    args.output.write_text(json.dumps({
        "schema": 1, "source": DATASET, "tile_m": TILE_M, "triangles": count,
        "water_y_m": 0.0, "tiles": tiles,
    }, separators=(",", ":")) + "\n")
    print(f"{len(features)} records, {len(tiles)} tiles, {count} triangles")


if __name__ == "__main__":
    main()
