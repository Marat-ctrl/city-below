"""Extract public-facing railroad geometry for the Bergen Street corridor."""
import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

IDS = ("IRT-E-1", "IRT-E-2", "IRT-E-3", "IRT-E-4", "BMT-A-3", "BMT-A-4")
METRE_PER_SURVEY_FOOT = 1200 / 3937


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("gtfs_overview", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()

    stops = {
        row["id"]: row
        for row in json.loads(args.gtfs_overview.read_text())["stations"]
    }
    to_state = Transformer.from_crs(4326, 2263, always_xy=True)
    to_world = Transformer.from_crs(2263, 4326, always_xy=True)

    def station(stop):
        return Point(*to_state.transform(stops[stop]["lon"], stops[stop]["lat"]))

    def latlon(point):
        lon, lat = to_world.transform(point.x, point.y)
        return [round(lat, 9), round(lon, 9)]

    _, fids, geometry, columns = read(
        args.filegdb,
        layer="DOS_Track_Network",
        columns=["RouteId"],
        return_fids=True,
    )
    rows = {
        route: (int(fid), linemerge(from_wkb(raw)))
        for fid, route, raw in zip(fids, columns[0], geometry)
        if route in IDS
    }

    def clip(track, start_stop, end_stop, start_pad, end_pad):
        if track.geom_type == "MultiLineString":
            a,b = station(start_stop),station(end_stop)
            track = min(track.geoms,key=lambda part: part.distance(a)+part.distance(b))
        start, end = [track.project(station(stop)) for stop in (start_stop, end_stop)]
        direction = 1 if end > start else -1
        p = max(0, min(track.length, start - start_pad / METRE_PER_SURVEY_FOOT * direction))
        q = max(0, min(track.length, end + end_pad / METRE_PER_SURVEY_FOOT * direction))
        return substring(track, p, q)

    output = {
        "schema": 1,
        "source": {
            "geometry": "https://data.ny.gov/d/dyuj-5if7",
            "layer": "DOS_Track_Network",
            "epsg": 2263,
            "coordinates": "[latitude,longitude] in WGS84; Z is zero, not a rail height",
            "service": [
                "https://data.ny.gov/d/g8es-h7gb",
                "https://www.mta.info/schedules/subway/4-train",
                "https://www.mta.info/schedules/subway/5-train",
                "https://future.mta.info/next-twenty-years/bottleneck-report",
            ],
            "context": [
                "https://nycsubway.org/wiki/IRT_Brooklyn_Line#Bergen_Street",
                "https://www.nyc.gov/assets/planning/download/pdf/plans/transportation/epx_part1.pdf#page=22",
            ],
        },
        "scope": "Selected mainline tracks only; Atlantic Av approach through Eastern Pkwy. No switch or elevation inference.",
        "track": {},
        "pairs": {},
        "stations": {},
        "variants": {
            "2:0": "local",
            "3:0": "local",
            "4:0": "express",
            "4:1": "local",
            "5:0": "express",
            "5:1": "express",
        },
    }
    clipped = {}
    for route, (fid, track) in rows.items():
        part = clip(track, "235", "238", 265, 400) if route.startswith("IRT") else clip(track, "D24", "D26", 250, -135)
        assert isinstance(part, LineString)
        clipped[route] = part
        output["track"][route] = {
            "fid": fid,
            "path": [latlon(Point(*vertex[:2])) for vertex in part.coords],
        }
    pair_ids = {
        "local": ("IRT-E-1", "IRT-E-4"),
        "express": ("IRT-E-2", "IRT-E-3"),
        "brighton": ("BMT-A-3", "BMT-A-4"),
    }
    pair_axes = {}
    for pair, ids in pair_ids.items():
        a, b = [clipped[route] for route in ids]
        # Each raw track remains exact; the shared centre axis has navigational use only.
        count = 1 + int(a.length * METRE_PER_SURVEY_FOOT / 5)
        centers = []
        for i in range(count + 1):
            p = a.interpolate(i / count, normalized=True)
            q = b.interpolate(b.project(p))
            centers.append(Point((p.x + q.x) * .5, (p.y + q.y) * .5))
        axis = LineString(centers)
        pair_axes[pair] = axis
        output["pairs"][pair] = {
            "tracks": list(ids),
            "derived_midline": [latlon(p) for p in centers],
        }
    for stop in ("235","236","237","238","D24","D25"):
        location = station(stop)
        output["stations"][stop] = {"nominal": latlon(location)}
        for pair, axis in pair_axes.items():
            distance = axis.project(location)
            at = axis.interpolate(distance)
            under_tracks = [clipped[k] for k in pair_ids[pair]]
            p1,p2 = [r.interpolate(r.project(at)) for r in under_tracks]
            output["stations"][stop][pair] = {
                "midline": latlon(at),
                "distance_from_pin_m": round(at.distance(location) * METRE_PER_SURVEY_FOOT, 3),
                "track_spacing_m": round(p1.distance(p2) * METRE_PER_SURVEY_FOOT, 3),
            }
    args.out.write_text(json.dumps(output,separators=(",",":"))+"\n")
    for stop, readings in output["stations"].items():
        print(stop, json.dumps(readings))


if __name__ == "__main__":
    main()
