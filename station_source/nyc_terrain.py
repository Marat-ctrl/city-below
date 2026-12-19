"""Pack the outer-borough DEM; the existing Manhattan archive fills its own area."""
import argparse
import math
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import box, shape
from shapely.ops import transform, unary_union

import manhattan_terrain as grid

CITY_CELL_M = 84
CITY_CHUNK_CELLS = 28
DETAIL_LON_LAT = (-74.033, 40.695, -73.897, 40.888)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dem", type=Path)
    parser.add_argument("shoreline", type=Path)
    parser.add_argument("hydrography", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    dem = grid.load_dem(args.dem, max_elevation=165)
    shoreline = grid.source_shapes(args.shoreline)
    def metres(geometry):
        return shapely.set_precision(transform(grid.project, geometry).buffer(0), .1)

    boroughs = {int(f["properties"]["BoroCode"]): metres(shape(f["geometry"])) for f in shoreline}
    if set(boroughs) != {1, 2, 3, 4, 5}:
        raise ValueError(f"Expected all five official borough polygons, got {sorted(boroughs)}.")
    already_modeled = boroughs[1].intersection(metres(box(*DETAIL_LON_LAT)), grid_size=.1)
    requested = unary_union(list(boroughs.values())).difference(already_modeled, grid_size=.1)
    reservoirs = unary_union([metres(shape(f["geometry"])) for f in grid.source_shapes(args.hydrography)
                              if f["geometry"] and f["properties"].get("FEATURE_CODE") in grid.WATER_TYPES])
    footprint = metres(box(*dem[-1]))
    land = requested.difference(reservoirs, grid_size=.1).intersection(footprint, grid_size=.1)
    land = land.buffer(0).simplify(1.0, preserve_topology=True)
    lo_x, lo_z, hi_x, hi_z = land.bounds
    grid.CELL_M = CITY_CELL_M
    grid.CHUNK_CELLS = CITY_CHUNK_CELLS
    xs = np.arange(math.floor(lo_x/CITY_CELL_M)*CITY_CELL_M,
                   math.ceil(hi_x/CITY_CELL_M)*CITY_CELL_M+1, CITY_CELL_M)
    zs = np.arange(math.floor(lo_z/CITY_CELL_M)*CITY_CELL_M,
                   math.ceil(hi_z/CITY_CELL_M)*CITY_CELL_M+1, CITY_CELL_M)
    ground_x, ground_z = np.meshgrid(xs, zs)
    heights, known = grid.grid_heights(ground_x, ground_z, dem, land)
    grid.build_mesh(heights, known, land, xs, zs, args.output)
    for code in sorted(boroughs):
        patch = boroughs[code].difference(reservoirs, grid_size=.1).intersection(footprint, grid_size=.1)
        print(f"Borough {code}: {patch.area/1e6:.2f} km² in the official dry DEM footprint.")

if __name__ == "__main__":
    main()
