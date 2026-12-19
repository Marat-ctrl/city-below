"""Extract the documented passenger tracks at the two terminals of the F."""
import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

METRES_PER_FOOT = 1200 / 3937
JAMAICA = (980, 994, 1007, 1015)
STILLWELL = tuple(range(352, 360))
CULVER = ((356, 41, 802), (357, 52, 829))
CULVER_CROSSOVERS = (88, 89)
HORIZONTAL_SOURCE = "https://data.ny.gov/d/dyuj-5if7"


def dump_line(fid, name, line, coordinates):
    return {
        "fid": fid,
        "track": name,
        "length_m": round(line.length * METRES_PER_FOOT, 3),
        "coordinates": [coordinates(vertex) for vertex in line.coords],
    }


def nearby_slice(line, point, reach_m):
    mid = line.project(point)
    reach = reach_m / METRES_PER_FOOT
    return substring(line, max(0, mid - reach), min(line.length, mid + reach))


def endpoint_gap(line, other):
    return min(Point(*end[:2]).distance(other) for end in (line.coords[0], line.coords[-1]))


def select_bridge(shape, first, last):
    candidates = shape.geoms if shape.geom_type == "MultiLineString" else (shape,)
    bridge = min(candidates, key=lambda g: endpoint_gap(g, first) + endpoint_gap(g, last))
    if max(endpoint_gap(bridge, first), endpoint_gap(bridge, last)) * METRES_PER_FOOT > .015:
        raise ValueError("The chosen Culver passenger segment does not connect both ends.")
    return bridge


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filegdb", type=Path)
    parser.add_argument("city_stops", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    fids_to_read = sorted(set(JAMAICA + STILLWELL + CULVER_CROSSOVERS + tuple(f for t in CULVER for f in t)))
    _, fids, rows, columns = read(args.filegdb, layer="DOS_Track_Network", fids=fids_to_read,
        columns=["RouteId"], return_fids=True)
    records = {int(fid): (name, linemerge(from_wkb(raw))) for fid, name, raw in zip(fids, columns[0], rows)}
    if set(records) != set(fids_to_read):
        raise ValueError("Some public track source rows were not found.")
    stations = {stop["id"]: stop for stop in json.loads(args.city_stops.read_text())["stations"]}
    to_grid = Transformer.from_crs(4326, 2263, always_xy=True).transform
    to_world = Transformer.from_crs(2263, 4326, always_xy=True).transform

    def stop_point(stop_id):
        stop = stations[stop_id]
        return Point(*to_grid(stop["lon"], stop["lat"]))

    def coords(vertex):
        lon, lat = to_world(*vertex[:2])
        return [round(lat, 9), round(lon, 9)]

    jamaica = []
    stillwell = []
    for stop_id, track_ids, archive in (("F01", JAMAICA, jamaica), ("D43", STILLWELL, stillwell)):
        pin = stop_point(stop_id)
        for fid in track_ids:
            name, line = records[fid]
            if line.geom_type != "LineString":
                raise ValueError(f"{name} has no unique passenger platform alignment.")
            row = dump_line(fid, name, nearby_slice(line, pin, 90.0), coords)
            row["closest_to_gtfs_pin_m"] = round(line.distance(pin) * METRES_PER_FOOT, 3)
            archive.append(row)

    roads = []
    for platform, continuation, ind in CULVER:
        name, raw = records[continuation]
        ind_line = records[ind][1]
        station_line = records[platform][1]
        bridge = select_bridge(raw, station_line, ind_line)
        row = dump_line(continuation, name, bridge, coords)
        row["from_platform_fid"] = platform
        row["to_ind_fid"] = ind
        row["platform_connection_m"] = round(endpoint_gap(bridge, station_line) * METRES_PER_FOOT, 5)
        row["ind_connection_m"] = round(endpoint_gap(bridge, ind_line) * METRES_PER_FOOT, 5)
        roads.append(row)

    diagonal_rows = []
    for fid in CULVER_CROSSOVERS:
        name, line = records[fid]
        nearest_roads = [min(roads, key=lambda row: LineString(
            [to_grid(lon, lat) for lat, lon in row["coordinates"]]).distance(Point(*vertex[:2])))["fid"]
            for vertex in (line.coords[0], line.coords[-1])]
        if set(nearest_roads) != {41, 52}:
            raise ValueError(f"{name} does not link the Culver passenger pair.")
        row = dump_line(fid, name, line, coords)
        row["joins_fids"] = nearest_roads
        diagonal_rows.append(row)

    args.output.write_text(json.dumps({
        "source": HORIZONTAL_SOURCE,
        "coordinates": "Public horizontal NYCT tracks only, WGS84 latitude/longitude. No surveyed rail Z.",
        "station_windows": "Clipped within 90 m along each mainline from its projection of the GTFS station pin. Not surveyed platforms.",
        "F01": {"station_tracks": jamaica, "relay_modeled": False},
        "D43": {"station_tracks": stillwell, "f_platform_fids": [356, 357],
            "f_approach": roads, "f_crossovers": diagonal_rows},
    }, indent=2) + "\n")


if __name__ == "__main__":
    main()
