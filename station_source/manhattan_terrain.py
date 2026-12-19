"""Pack NYC's bare-earth DEM and official dry-land polygons for Godot."""
import argparse
import collections
import math
import struct
from pathlib import Path
import json

import mapbox_earcut
import numpy as np
import shapely
from shapely.geometry import Polygon, box, shape
from shapely.ops import transform, unary_union

CAPE_LAT = 40.70078
CAPE_LON = -74.01419
METRES_EAST = 111320 * math.cos(math.radians(CAPE_LAT))
METRES_NORTH = 111047
CELL_M = 24
CHUNK_CELLS = 40
CENTIMETRES = 100
WATER_TYPES = {2600, 2610}


def project(lon, lat, _alt=None):
    return ((np.asarray(lon) - CAPE_LON) * METRES_EAST,
            (CAPE_LAT - np.asarray(lat)) * METRES_NORTH)


def source_shapes(path):
    return json.loads(path.read_text())["features"]


def load_dem(path):
    raw = path.read_bytes()
    if raw[:4] != b"II*\0":
        raise ValueError("Expected a little-endian ArcGIS export of the NYC 2017 DEM.")
    offset, = struct.unpack_from("<I", raw, 4)
    count, = struct.unpack_from("<H", raw, offset)
    tags = {k: (n, v) for k, _, n, v in
            (struct.unpack_from("<HHII", raw, offset + 2 + i * 12) for i in range(count))}
    if (tags[258][1], tags[259][1], tags[339][1]) != (32, 1, 3):
        raise ValueError("DEM GeoTIFF must be uncompressed Float32, EPSG:4326 export.")
    width, height = tags[256][1], tags[257][1]
    tile_w, tile_h = tags[322][1], tags[323][1]
    tile_count, tile_offset = tags[324]
    tiles = struct.unpack_from(f"<{tile_count}I", raw, tile_offset)
    pixel_lon, pixel_lat, _ = struct.unpack_from("<ddd", raw, tags[33550][1])
    _, _, _, west, north, _ = struct.unpack_from("<dddddd", raw, tags[33922][1])
    cols = math.ceil(width / tile_w)
    raster = np.full((height, width), np.nan, dtype=np.float32)
    for i, tile in enumerate(tiles):
        if not tile:
            continue
        row, col = divmod(i, cols)
        y, x = row * tile_h, col * tile_w
        ny, nx = min(tile_h, height-y), min(tile_w, width-x)
        src = np.frombuffer(raw, dtype="<f4", count=tile_h*tile_w, offset=tile)
        raster[y:y+ny, x:x+nx] = src.reshape(tile_h, tile_w)[:ny, :nx]
    raster[(raster < -45) | (raster >= 120) | ~np.isfinite(raster)] = np.nan
    footprint = [west, north-height*pixel_lat, west+width*pixel_lon, north]
    return raster, west, north, pixel_lon, pixel_lat, footprint


def grid_heights(xs, zs, dem, land):
    raster, west, north, dx, dy, _ = dem
    row = ((north - (CAPE_LAT - zs / METRES_NORTH)) / dy).astype(int)
    col = (((CAPE_LON + xs / METRES_EAST) - west) / dx).astype(int)
    shapely.prepare(land)

    def dry_pixels(rows, cols):
        rows = np.clip(rows, 0, raster.shape[0] - 1)
        cols = np.clip(cols, 0, raster.shape[1] - 1)
        x, z = project(west + (cols + .5) * dx, north - (rows + .5) * dy)
        return np.where(shapely.contains_xy(land, x, z), raster[rows, cols], np.nan)

    values = np.stack([dry_pixels(row+dr, col+dc)
                       for dr in (-1, 0, 1) for dc in (-1, 0, 1)])
    valid = np.count_nonzero(np.isfinite(values), axis=0) > 0
    heights = np.nanmedian(np.where(valid, values, 0), axis=0)
    missing_rows, missing_cols = np.where(~valid)
    if missing_rows.size:
        rows, cols = row[missing_rows, missing_cols], col[missing_rows, missing_cols]
        coast = np.stack([dry_pixels(rows+dr, cols+dc) for dr in range(-2,3) for dc in range(-2,3)
                          if max(abs(dr), abs(dc)) == 2])
        found = np.count_nonzero(np.isfinite(coast), axis=0) > 0
        heights[missing_rows, missing_cols] = np.nanmedian(np.where(found, coast, 0), axis=0)
        valid[missing_rows, missing_cols] = found

    # A clipped cell can straddle the shore. Assign any unsampled corner
    # only from already-measured nearby dry vertex heights, never from water.
    pad_z = np.pad(np.where(valid, heights, np.nan), 1, constant_values=np.nan)
    adjacent = np.stack([pad_z[i:i+heights.shape[0], j:j+heights.shape[1]]
                         for i in range(3) for j in range(3) if (i,j) != (1,1)])
    found = np.count_nonzero(np.isfinite(adjacent), axis=0) > 0
    nearby = np.nanmedian(np.where(found, adjacent, 0), axis=0)
    heights[~valid] = nearby[~valid]
    return np.rint(heights * CENTIMETRES).astype(np.int16), valid


def polygons(geometry):
    if geometry.is_empty:
        return
    if geometry.geom_type == "Polygon":
        yield geometry
    elif hasattr(geometry, "geoms"):
        for member in geometry.geoms:
            yield from polygons(member)


def triangles(geometry):
    for polygon in polygons(geometry):
        if polygon.area < .0001:
            continue
        coords = []
        ends = []
        for ring in [polygon.exterior, *polygon.interiors]:
            coords.extend(ring.coords[:-1])
            ends.append(len(coords))
        indices = mapbox_earcut.triangulate_float64(np.array(coords), np.array(ends, dtype=np.uint32))
        for i in range(0, indices.size, 3):
            yield [coords[indices[j]] for j in range(i, i + 3)]


def clipped_land(shore_path, hydro_path, footprint):
    shore = unary_union([shape(feature["geometry"]) for feature in source_shapes(shore_path)])
    shore = transform(project, shore.intersection(box(*footprint))).buffer(0)
    if hydro_path:
        hydro = [shape(feature["geometry"]) for feature in source_shapes(hydro_path)
                 if feature["geometry"] and feature["properties"].get("FEATURE_CODE") in WATER_TYPES]
        if hydro:
            shore = shore.difference(transform(project, unary_union(hydro))).buffer(0)
    return shore.simplify(1.0, preserve_topology=True)


def build_mesh(heights, known, shore, xs, zs, target):
    cx, cz = len(xs) - 1, len(zs) - 1
    shape_x, shape_z = np.meshgrid(xs[:-1], zs[:-1])
    cells = shapely.box(shape_x, shape_z, shape_x + CELL_M, shape_z + CELL_M)
    shapely.prepare(shore)
    touches = shapely.intersects(shore, cells)
    full = shapely.covers(shore, cells)
    mask = np.zeros((cz, cx), dtype=np.uint8)
    borders = {}
    chunks = collections.defaultdict(lambda: ({}, [], []))
    for iz, ix in zip(*np.nonzero(touches)):
        if not known[iz:iz+2, ix:ix+2].any():
            continue
        x, z = xs[ix], zs[iz]
        a, b = (x, z), (x + CELL_M, z)
        c, d = (x, z + CELL_M), (x + CELL_M, z + CELL_M)
        if full[iz, ix]:
            mask[iz, ix] = 1
            faces = [(a, b, c), (d, c, b)]
        else:
            faces = [t for mesh_face in [(a, b, c), (d, c, b)]
                     for t in triangles(Polygon(mesh_face).intersection(shore))]
            if not faces:
                continue
            mask[iz, ix] = 2
            borders[int(iz*cx+ix)] = [round((coord-axis)*CENTIMETRES)
                                      for tri in faces for pt in tri
                                      for coord, axis in zip(pt, (x, z))]
        ya, yb, yc, yd = map(int, [heights[iz,ix], heights[iz,ix+1],
                                  heights[iz+1,ix], heights[iz+1,ix+1]])
        bx, bz = int(ix)//CHUNK_CELLS, int(iz)//CHUNK_CELLS
        chunk_x, chunk_z = xs[bx*CHUNK_CELLS], zs[bz*CHUNK_CELLS]
        by_coord, vertices, indices = chunks[bx,bz]
        for face in faces:
            ax, az = face[0]
            bx_, bz_ = face[1]
            cx_, cz_ = face[2]
            if (bx_-ax)*(cz_-az) < (bz_-az)*(cx_-ax):
                face = [face[0], face[2], face[1]]
            point_ids = []
            for px, pz in face:
                u, v = (px-x)/CELL_M, (pz-z)/CELL_M
                h = ya + u*(yb-ya) + v*(yc-ya) if u+v <= 1 else yd + (1-v)*(yb-yd) + (1-u)*(yc-yd)
                pt = (round((px-chunk_x)*10), round((pz-chunk_z)*10), round(h))
                if pt not in by_coord:
                    by_coord[pt] = len(vertices)
                    vertices.append(pt)
                point_ids.append(by_coord[pt])
            if len(set(point_ids)) == 3:
                indices.extend(point_ids)

    with target.open("wb") as stream:
        stream.write(struct.pack("<4sfffII", b"MBT1", xs[0], zs[0], CELL_M, cx+1, cz+1))
        stream.write(heights.astype("<i2").tobytes())
        stream.write(mask.tobytes())
        stream.write(struct.pack("<I", len(borders)))
        for key, pts in borders.items():
            stream.write(struct.pack("<IH", key, len(pts)))
            stream.write(np.asarray(pts, dtype="<u2").tobytes())
        stream.write(struct.pack("<I", len(chunks)))
        for (bx, bz), (_, verts, ids) in sorted(chunks.items()):
            stream.write(struct.pack("<ffII", xs[bx*CHUNK_CELLS], zs[bz*CHUNK_CELLS], len(verts), len(ids)))
            stream.write(np.asarray(verts, dtype=np.int16).astype("<i2").tobytes())
            stream.write(np.asarray(ids, dtype="<u2").tobytes())
    print(f"{shore.area/1e6:.2f} km² of dry ground, {len(chunks)} chunks; "
          f"{sum(len(ids)//3 for _,_,ids in chunks.values())} triangles; {len(borders)} clipped cells.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dem", type=Path)
    parser.add_argument("shoreline", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--hydrography", type=Path)
    args = parser.parse_args()
    dem = load_dem(args.dem)
    shore = clipped_land(args.shoreline, args.hydrography, dem[-1])
    x0,z0,x1,z1 = shore.bounds
    xs = np.arange(math.floor(x0/CELL_M)*CELL_M, math.ceil(x1/CELL_M)*CELL_M+1, CELL_M)
    zs = np.arange(math.floor(z0/CELL_M)*CELL_M, math.ceil(z1/CELL_M)*CELL_M+1, CELL_M)
    grid_x, grid_z = np.meshgrid(xs, zs)
    heights, known = grid_heights(grid_x, grid_z, dem, shore)
    build_mesh(heights, known, shore, xs, zs, args.output)


if __name__ == "__main__":
    main()
