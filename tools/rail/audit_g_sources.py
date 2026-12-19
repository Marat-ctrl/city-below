"""Compare a City Below G sweep with the public MTA passenger mainline XY."""

import argparse
import csv
import json
from math import cos, radians
from pathlib import Path
from statistics import median, quantiles

from pyogrio.raw import read
from pyproj import Transformer
from shapely import force_2d, from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

TRACKS = {"IND-E-1": 1119, "IND-E-2": 1125, "IND-B-1": 802, "IND-B-2": 829}
US_FOOT = 1200 / 3937
ORIGIN = (40.70078, -74.01419)
TRACK_LRS = "https://data.ny.gov/d/dyuj-5if7"
ROUTE = "https://www.mta.info/schedules/subway/g-train"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("overview", type=Path)
    parser.add_argument("sweep", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    stations = {station["id"]: station for station in json.loads(args.overview.read_text())["stations"]}
    audit = json.loads(args.sweep.read_text())
    forward = Transformer.from_crs(4326, 2263, always_xy=True)
    reverse = Transformer.from_crs(2263, 4326, always_xy=True)

    def to_state(lon, lat):
        return Point(forward.transform(lon, lat))

    def pin(station_id):
        stop = stations[station_id]
        return to_state(stop["lon"], stop["lat"])

    def world_to_state(x, z):
        lat = ORIGIN[0] - z / 111047.0
        lon = ORIGIN[1] + x / (111320.0 * cos(radians(ORIGIN[0])))
        return to_state(lon, lat)

    coarse = pin("G22"), pin("A42"), pin("F20"), pin("F27")
    tracks = {}
    route_query = ",".join(f"'{route_id}'" for route_id in TRACKS)
    _, ids, geometries, columns = read(args.filegdb, layer="DOS_Track_Network",
        where=f"RouteId IN ({route_query})", columns=["RouteId"], return_fids=True)
    for fid, feature, route_id in zip(ids, geometries, columns[0]):
        if TRACKS[route_id] != int(fid):
            raise ValueError(f"Recheck MTA dataset release and FID {fid} for {route_id}")
        parts = linemerge(force_2d(from_wkb(feature)))
        segments = (parts,) if isinstance(parts, LineString) else parts.geoms
        start, end = coarse[:2] if route_id.startswith("IND-E-") else coarse[2:]
        track = min(segments, key=lambda section: section.distance(start) + section.distance(end))
        tracks[route_id] = track if track.project(start) < track.project(end) else track.reverse()
    if set(tracks) != set(TRACKS):
        raise ValueError("Missing Crosstown or Culver passenger roads in the public archive")
    public_lanes = []
    features = []
    for lane in (1, 2):
        branch_id, trunk_id = f"IND-E-{lane}", f"IND-B-{lane}"
        branch, trunk = tracks[branch_id], tracks[trunk_id]
        join = Point(branch.coords[-1])
        gap = join.distance(trunk) * US_FOOT
        if gap > .10:
            raise ValueError(f"Public branch {branch_id} no longer joins {trunk_id}; residual {gap:.3f} m")
        clipped_branch = substring(branch, branch.project(coarse[0]), branch.length)
        clipped_trunk = substring(trunk, trunk.project(join), trunk.project(coarse[-1]))
        route = LineString([*clipped_branch.coords, *list(clipped_trunk.coords)[1:]])
        public_lanes.append(route)
        for route_id, section in [(branch_id, clipped_branch), (trunk_id, clipped_trunk)]:
            features.append({"type": "Feature", "geometry": {"type": "LineString", "coordinates":
                [reverse.transform(x, y) for x, y in section.coords]}, "properties": {
                    "layer": "MTA passenger XY only", "route_id": route_id, "fid": TRACKS[route_id],
                    "length_m": round(section.length * US_FOOT, 2), "mta_join_gap_m": round(gap, 3)}})
    for i, stop in enumerate(audit["stations"]):
        s = stations[stop["id"]]
        progress = [round(line.project(pin(stop["id"])) * US_FOOT, 2) for line in public_lanes]
        features.append({"type": "Feature", "geometry": {"type": "Point", "coordinates": [s["lon"], s["lat"]]},
            "properties": {"layer": "Public G station", "order": i+1, "id": stop["id"],
                           "name": stop["name"], "LRS_pair_chainage_m": progress}})
    rows = {}
    for side, samples in audit["lanes"].items():
        rows[side] = [(at, world_to_state(x, z)) for at, x, _y, z in samples]
        features.append({"type": "Feature", "geometry": {"type": "LineString", "coordinates":
            [reverse.transform(point.x, point.y) for _, point in rows[side]]},
            "properties": {"layer": "Current City Below G running lane", "side": int(side)}})
    assignment = min([(0, 1), (1, 0)], key=lambda indices: sum(
        median(line.distance(point) for _, point in rows[side][::20])
        for line, side in zip((public_lanes[index] for index in indices), sorted(rows))))
    with (args.output / "g-segment-offsets.tsv").open("w", newline="") as file:
        writer = csv.writer(file, delimiter="\t")
        writer.writerow(["start", "end", "game_side", "LRS_pair", "samples", "median_m", "p95_m", "max_m", "worst_game_stationing_m"])
        for before, after in zip(audit["stations"], audit["stations"][1:]):
            lo, hi = sorted((before["at"],after["at"]))
            for i, side in zip(assignment, sorted(rows)):
                readings = [(public_lanes[i].distance(p) * US_FOOT, at) for at, p in rows[side] if lo <= at <= hi]
                values = [value for value, _ in readings]
                if len(values) < 2: continue
                largest, at = max(readings)
                writer.writerow([before["id"], after["id"], side, i+1, len(values),
                                 round(median(values), 2), round(quantiles(values, n=20)[18], 2), round(largest, 2), round(at, 2)])
    data = {"type": "FeatureCollection", "sources": [TRACK_LRS, ROUTE],
            "scope": "Public running-road XY only; no engineering elevations or turnout operating details.", "features": features}
    (args.output / "g-public-v-game.geojson").write_text(json.dumps(data, separators=(",", ":")) + "\n")
    print("MTA passenger road lengths (m):", [round(lane.length * US_FOOT,2) for lane in public_lanes])
    print("Output:", args.output)


if __name__ == "__main__":
    main()
