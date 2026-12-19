"""Extract the public NYCT Wakefield W2–M–W3 approach, retaining horizontal coordinates only."""
import argparse
import json
from pathlib import Path

from pyogrio.raw import read
from pyproj import Transformer
from shapely import from_wkb
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, substring

FEET_TO_METRES = 1200 / 3937
FIELDS = {
    1751: "IRT-W-2", 1752: "IRT-W-3", 1777: "IRT-W-M",
    1776: "IRT-W-995A_995B_S416", 1775: "IRT-W-987A_987B_S416",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("gdb", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    _, fids, raw, cols = read(args.gdb, layer="DOS_Track_Network", fids=sorted(FIELDS),
                              columns=["RouteId"], return_fids=True)
    records = {int(fid): (rid, linemerge(geom)) for fid, geom, rid in zip(fids, from_wkb(raw), *cols)}
    assert all(records[fid][0] == name for fid, name in FIELDS.items()), records.keys()
    w2, w3, mid, inbound, outbound = [records[fid][1] for fid in (1751,1752,1777,1776,1775)]

    def lead_from(link, source, target):
        points = list(link.coords)
        if Point(points[0][:2]).distance(source) > Point(points[-1][:2]).distance(source):
            points.reverse()
        assert Point(points[0][:2]).distance(source)*FEET_TO_METRES < .05
        assert Point(points[-1][:2]).distance(target)*FEET_TO_METRES < .05
        return [xy[:2] for xy in points]

    lead = lead_from(inbound,w2,mid)
    out = lead_from(outbound,mid,w3)
    chain = substring(mid,mid.project(Point(lead[-1])),mid.project(Point(out[0])))
    assert chain.length*FEET_TO_METRES > 10
    bridge = [xy[:2] for xy in chain.coords]
    assert Point(lead[-1]).distance(Point(bridge[0]))*FEET_TO_METRES < .05
    assert Point(out[0]).distance(Point(bridge[-1]))*FEET_TO_METRES < .05
    xy = lead[:-1] + bridge + out[1:]
    inverse = Transformer.from_crs(2263,4326,always_xy=True)

    def convert(points):
        return [[round(lat,8),round(lon,8)] for lon,lat in (inverse.transform(*p[:2]) for p in points)]

    coordinates = convert(xy)
    assert coordinates[0][0] < coordinates[-1][0], "expected northbound geometry"
    result = {
        "station_id":"201", "route":"2", "berth_key":"wakefield:201",
        "source":"NYCT Subways Track LRS; public horizontal geometry only.",
        "source_url":"https://data.ny.gov/d/dyuj-5if7",
        "links":[1776,1777,1775],
        "length_m":round(LineString(xy).length*FEET_TO_METRES,2),
        "coordinates":coordinates,
        "tracks": {str(fid):convert(records[fid][1].coords) for fid in (1751,1752)},
    }
    args.output.write_text(json.dumps(result, indent=2)+"\n")
    print("201 W2 -> W-M -> W3:", result["length_m"], "m;", len(coordinates), "samples")


if __name__ == "__main__":
    main()
