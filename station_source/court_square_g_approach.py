"""Plan-only Court Sq pilot regression; never binds a City Below turnout."""
import argparse
import json
from math import ceil, hypot
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import force_2d, from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge

US_FOOT = 1200 / 3937
TRACKS = {1119: "IND-E-1", 1125: "IND-E-2", 1129: "IND-E-5"}
# Existing conservative cap for NetworkService's source-preserving terminal fit.
END_FIT_M = 2.05
# Body-clearance screening margin for separate modeled roads, not a survey.
MIN_DISTINCT_M = 3.10


def archive_lanes(filegdb):
    _, ids, blobs, columns = read(filegdb, layer="DOS_Track_Network",
        fids=list(TRACKS), columns=["RouteId"], return_fids=True)
    lanes = {}
    for fid, name, feature in zip(ids, columns[0], blobs):
        fid = int(fid)
        if name != TRACKS[fid]:
            raise ValueError(f"Wrong release or track identity for {fid}.")
        shape = force_2d(from_wkb(feature))
        line = shape if shape.geom_type == "LineString" else linemerge(shape)
        if line.geom_type != "LineString":
            raise ValueError(f"Ambiguous source track {fid}.")
        lanes[fid] = line
    return lanes[1119], lanes[1125], lanes[1129]


def model_lanes(sweep, transform):
    # Limit the selected output to the approach, excluding any distant pass
    # beneath another part of the network. The sweep starts at the G22 berth.
    features = json.loads(sweep.read_text())["features"]
    return tuple(LineString([transform(*point) for point in f["geometry"]["coordinates"][:320]])
        for f in features if f["properties"]["layer"] == "Current City Below G running lane")


def assess(approach, reference, fit):
    endpoints = [Point(approach.coords[i]) for i in (0, -1)]

    def distances(point, lines):
        return [point.distance(line)*US_FOOT for line in lines]

    corrections = [distances(point, fit) for point in endpoints]
    ids = [row.index(min(row)) for row in corrections]
    shifts = [min(row) for row in corrections]
    if ids[0] == ids[1] or max(shifts) > END_FIT_M:
        return {"endpoint_shifts_m": shifts, "status": "blocked_junction_fit"}

    distinct = overlaps = 0
    worst = float("inf")
    samples = int(approach.length*US_FOOT/.50)
    for i in range(1, samples):
        p = approach.interpolate(i/samples, normalized=True)
        if min(distances(p, reference)) < MIN_DISTINCT_M:
            # At the two real merges the intended rails share a swept region.
            # Verify scheduling separately; do not score this as a second road.
            continue
        distinct += 1
        clearance = min(distances(p, fit))
        worst = min(worst, clearance)
        overlaps += clearance < MIN_DISTINCT_M
    if distinct < 1:
        raise ValueError("No independently separated running-rail samples.")
    return {"endpoint_shifts_m": shifts, "distinct_samples": distinct,
            "overlap_candidates": overlaps, "min_distinct_clearance_m": worst,
            "status": "blocked_interior_overlap" if overlaps else "plan_only_pass"}


def approach_archive(side_e1, side_e2, stops_path, forward, reverse):
    stops = {stop["id"]: stop for stop in json.loads(stops_path.read_text())["stations"]}
    points = [Point(forward(stops[id]["lon"], stops[id]["lat"])) for id in ("G22", "G24")]
    start, end = [side_e1.project(p) for p in points]
    sections = ceil(abs(start-end)*US_FOOT/3.5)
    coordinates = []
    for i in range(sections+1):
        a = side_e1.interpolate(start+(end-start)*i/sections)
        b = side_e2.interpolate(side_e2.project(a))
        lon, lat = reverse((a.x+b.x)*.5, (a.y+b.y)*.5)
        coordinates.append([round(lat, 9), round(lon, 9), round(a.distance(b)*US_FOOT*.5, 5)])
    return {"start":"G22", "end":"G24", "road_fids":[1119,1125],
            "scope":"Public XY and pair half-spacing only, with no modeled elevation or assignment.",
            "source":"https://data.ny.gov/d/dyuj-5if7", "coordinates":coordinates}


def station_archive(side_e1, side_e2, stops_path, forward, reverse):
    stop = next(stop for stop in json.loads(stops_path.read_text())["stations"]
                if stop["id"] == "G24")
    center = side_e1.project(Point(forward(stop["lon"], stop["lat"])))
    coords = []
    for distance in range(-170,171,2):
        a = side_e1.interpolate(center+distance/US_FOOT)
        b = side_e2.interpolate(side_e2.project(a))
        lon, lat = reverse((a.x+b.x)*.5, (a.y+b.y)*.5)
        coords.append([round(lat,9),round(lon,9),round(a.distance(b)*US_FOOT,5)])
    return {"station_id":"G24", "road_fids":[1119,1125],
            "scope":"Two public passenger roads, horizontal midpoint and separation; no surveyed platform or heights.",
            "source":"https://data.ny.gov/d/dyuj-5if7", "coordinates":coords}


def centre_width_roads(rows, transform):
    # Approximate the existing engine's centre-plus-local-width renderer in XY
    # without building a Godot project. This is not a switch/dispatch test.
    middle = [(*transform(lon,lat), half/US_FOOT) for lat,lon,half in rows]
    sides = [[], []]
    for i, (x, y, half) in enumerate(middle):
        a,b = middle[max(0,i-1)],middle[min(len(middle)-1,i+1)]
        dx,dy = b[0]-a[0],b[1]-a[1]
        norm = hypot(dx,dy)
        for side, sign in zip(sides, (-1,1)):
            side.append((x-sign*dy*half/norm,y+sign*dx*half/norm))
    return tuple(LineString(side) for side in sides)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("existing_g_sweep_geojson", type=Path)
    parser.add_argument("--out-archive", type=Path)
    parser.add_argument("--overview", type=Path)
    parser.add_argument("--out-approach", type=Path)
    parser.add_argument("--out-station", type=Path)
    parser.add_argument("--expect", choices=("blocked_interior_overlap", "plan_only_pass"),
                        default="blocked_interior_overlap")
    args = parser.parse_args()
    forward = Transformer.from_crs(4326, 2263, always_xy=True).transform
    reverse = Transformer.from_crs(2263, 4326, always_xy=True).transform
    side_e1, side_e2, movement = archive_lanes(args.filegdb)
    public = (side_e1, side_e2)
    raw = model_lanes(args.existing_g_sweep_geojson, forward)
    if len(raw) != 2:
        raise ValueError("Both existing game lanes are required.")
    reference_result = assess(movement, public, public)
    if reference_result["status"] != "plan_only_pass" or max(reference_result["endpoint_shifts_m"]) > .015:
        raise ValueError("Cannot establish a continuous source alignment.")
    original_result = assess(movement, public, raw)
    print("Published roads:", json.dumps(reference_result, sort_keys=True))
    print("Existing game roads:", json.dumps(original_result, sort_keys=True))
    if args.out_archive:
        coords = []
        for vertex in movement.coords:
            lon, lat = reverse(*vertex)
            coords.append([round(lat, 9), round(lon, 9)])
        data = {"station_id": "G22", "track_fid": 1129, "connecting_road_fids": [1119,1125],
                "source": "https://data.ny.gov/d/dyuj-5if7",
                "scope": "Public horizontal connection; no assignment or elevation.",
                "length_m": round(movement.length*US_FOOT, 3), "coordinates": coords}
        args.out_archive.write_text(json.dumps(data, indent=2)+"\n")
    if (args.out_approach or args.out_station) and not args.overview:
        parser.error("station and approach archives require --overview")
    if args.overview:
        payload = approach_archive(side_e1, side_e2, args.overview, forward, reverse)
        fitted = assess(movement, public, centre_width_roads(payload["coordinates"], forward))
        print("Source centre/width approximation:", json.dumps(fitted, sort_keys=True))
        if fitted["status"] != "plan_only_pass":
            raise ValueError("The chosen source resampling cannot represent a separate modeled road.")
        if args.out_approach:
            args.out_approach.write_text(json.dumps(payload, separators=(",", ":"))+"\n")
    if args.out_station:
        fresh = station_archive(side_e1, side_e2, args.overview, forward, reverse)
        args.out_station.write_text(json.dumps(fresh, separators=(",", ":"))+"\n")
    return 0 if original_result["status"] == args.expect else 1


if __name__ == "__main__":
    raise SystemExit(main())
