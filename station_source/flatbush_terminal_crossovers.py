"""Publish the two passenger crossover centre lines north of Flatbush Avenue."""
import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.ops import linemerge

FIDS = (1374, 1375)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    transform = Transformer.from_crs(2263,4326,always_xy=True).transform
    _, fids, rows, columns = read(args.filegdb, layer="DOS_Track_Network", fids=FIDS,
        columns=["RouteId"], return_fids=True)
    links = []
    for fid, raw, route in zip(fids,rows,columns[0]):
        line = linemerge(from_wkb(raw))
        if line.geom_type != "LineString":
            raise ValueError(f"{route} is not a continuous centre line.")
        points = []
        for vertex in line.coords:
            lon,lat = transform(*vertex[:2])
            points.append([round(lat,9),round(lon,9)])
        links.append({"fid":int(fid),"route":route,"coordinates":points})
    if sorted(row["fid"] for row in links) != list(FIDS):
        raise ValueError("Both source diagonals are required.")
    args.out.write_text(json.dumps({
        "source":"https://data.ny.gov/d/dyuj-5if7",
        "scope":"DOS_Track_Network public horizontal geometry. No surveyed elevation.",
        "station_id":"247","links":links,
    },indent=2)+"\n")


if __name__ == "__main__":
    main()
