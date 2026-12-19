"""Resample the public MTA Lenox running pair between the in-game station approaches."""

import argparse
import json
import math
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import force_2d, from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge

TRACKS = {"IRT-F-2": 1439, "IRT-F-3": 1443}
ENTRY = [40.793919, -73.972323]
EXIT = [40.799075, -73.951822]
DOCK_AXIS_M = 86.0
DOCK_BLEND_M = 230.0
METRE_PER_SURVEY_FOOT = 1200 / 3937


def normalized(dx, dy):
    length = math.hypot(dx, dy)
    return dx/length, dy/length


def tangent(a, b):
    return normalized(b.x-a.x,b.y-a.y)


def bridge(a, heading_a, b, heading_b):
    length = a.distance(b)
    count = max(3, math.ceil(length*METRE_PER_SURVEY_FOOT/4))
    points = []
    for i in range(count+1):
        t = i/count
        wa, wb = 2*t**3-3*t**2+1, 3*t**2-2*t**3
        ta, tb = (t**3-2*t*t+t)*length, (t**3-t*t)*length
        points.append(Point(wa*a.x + wb*b.x + ta*heading_a[0] + tb*heading_b[0],
                            wa*a.y + wb*b.y + ta*heading_a[1] + tb*heading_b[1]))
    return points


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("overview", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    overview = json.loads(args.overview.read_text())
    line = next(row for row in overview["lines"] if row["id"]=="2")
    path = line["paths"][0]
    entry_index = path.index(ENTRY)
    exit_index = path.index(EXIT)
    to_state = Transformer.from_crs(4326,2263,always_xy=True)
    to_world = Transformer.from_crs(2263,4326,always_xy=True)

    def xy(latlon):
        return Point(to_state.transform(latlon[1],latlon[0]))

    def latlon(point):
        lon, lat = to_world.transform(point.x,point.y)
        return [round(lat,9),round(lon,9)]

    entry, exit = xy(ENTRY), xy(EXIT)
    where = "RouteId IN ('IRT-F-2','IRT-F-3')"
    _, fids, blobs, columns = read(args.filegdb, layer="DOS_Track_Network",
        where=where, columns=["RouteId"], return_fids=True)
    routes = {}
    for fid, blob, route in zip(fids,blobs,columns[0]):
        assert int(fid)==TRACKS[route], (fid,route)
        tracks = linemerge(force_2d(from_wkb(blob)))
        parts = (tracks,) if isinstance(tracks,LineString) else tracks.geoms
        segment = min(parts,key=lambda part:part.distance(entry)+part.distance(exit))
        if segment.project(entry)>segment.project(exit):
            segment = segment.reverse()
        routes[route]=segment
    a,b = (routes[route] for route in TRACKS)
    start = a.project(entry)+6/METRE_PER_SURVEY_FOOT
    end = a.project(exit)-4/METRE_PER_SURVEY_FOOT
    count = math.ceil((end-start)*METRE_PER_SURVEY_FOOT/4)
    centers, widths = [], []
    for step in range(count+1):
        p = a.interpolate(start+(end-start)*step/count)
        q = b.interpolate(b.project(p))
        centers.append(Point((p.x+q.x)/2,(p.y+q.y)/2))
        widths.append(p.distance(q)*METRE_PER_SURVEY_FOOT)
    assert 2.8<min(widths)<=max(widths)<10.5, (min(widths),max(widths))
    south = bridge(entry,tangent(xy(path[entry_index-1]), entry),
        centers[0],tangent(centers[0],centers[1]))
    # Keep the existing 110 St platform and its northbound axis. Remove only
    # the lateral offset on approach to that modeled straight dock.
    heading = tangent(exit, xy(path[exit_index+1]))
    dock_axis = []
    for point in centers:
        along = (point.x-exit.x)*heading[0]+(point.y-exit.y)*heading[1]
        distance = -along*METRE_PER_SURVEY_FOOT
        t = min(1.0,max(0.0,(DOCK_BLEND_M-distance)/(DOCK_BLEND_M-DOCK_AXIS_M)))
        blend = t*t*t*(10+t*(-15+6*t))
        on_axis = Point(exit.x+along*heading[0],exit.y+along*heading[1])
        dock_axis.append(Point(point.x+(on_axis.x-point.x)*blend,point.y+(on_axis.y-point.y)*blend))
    axis = south[:-1]+dock_axis+[exit]
    result = {
        "schema":1,
        "sources": {
            "plan": "https://data.ny.gov/d/dyuj-5if7",
            "broadway_level_order": "https://www.gutenberg.org/cache/epub/60043/pg60043-images.html",
            "ind_level_order": "https://www.nytransitmuseum.org/wp-content/uploads/2023/09/Deep-Dive-IND-Tour-Backgrounder.pdf#page=6",
        },
        "scope":"NYCT public running-track XY midpoints; model blends to existing stop axes. No LRS elevations.",
        "fids":TRACKS,
        "start":ENTRY,
        "end":EXIT,
        "coordinates":[latlon(point) for point in axis],
        "source_pair_spacing_m":[round(min(widths),3),round(max(widths),3)],
    }
    args.output.write_text(json.dumps(result,separators=(",",":"))+"\n")
    print(f"{len(axis)} samples; {LineString(axis).length*METRE_PER_SURVEY_FOOT:.2f} m; "
          f"source pair spacing {min(widths):.2f}–{max(widths):.2f} m")


if __name__=="__main__":
    main()
