"""Rasterize public NYC planimetric polygons in the City Below metric frame."""
import json
import math
import struct
import sys
import urllib.parse
import urllib.request
import zlib
from pathlib import Path

ORIGIN = (40.702068, -74.013664)
METRES_PER_LAT = 111048.4
METRES_PER_LON = 84512.9
X_MIN, Z_MIN, X_MAX, Z_MAX = -200, -820, 200, 220
PPM = 3
WIDTH, HEIGHT = (X_MAX-X_MIN)*PPM, (Z_MAX-Z_MIN)*PPM
BBOXES = {
    "south_ferry":(-74.0160,40.7003,-74.0116,40.7040),
    "rector":(-74.0160,40.7059,-74.0117,40.7091),
}
LAYERS = {"road":"i36f-5ih7","sidewalk":"52n9-sdep"}


def fetch(area,layer):
    w,s,e,n = BBOXES[area]
    query = {
        "$limit":10000,
        "$select":"the_geom,source_id,feat_code",
        "$where":f"intersects(the_geom, 'POLYGON (({w} {s}, {e} {s}, {e} {n}, {w} {n}, {w} {s}))')",
    }
    with urllib.request.urlopen(f"https://data.cityofnewyork.us/resource/{LAYERS[layer]}.geojson?"+
                               urllib.parse.urlencode(query),timeout=30) as r:
        return json.load(r)


def pixel(point):
    lon,lat = point[:2]
    return (((lon-ORIGIN[1])*METRES_PER_LON-X_MIN)*PPM,
            ((ORIGIN[0]-lat)*METRES_PER_LAT-Z_MIN)*PPM)


def fill_polygon(channel,rings):
    edges = []
    for ring in rings:
        coords = list(map(pixel,ring))
        for (x1,y1),(x2,y2) in zip(coords,coords[1:]+coords[:1]):
            if y1>y2:
                x1,y1,x2,y2 = x2,y2,x1,y1
            if y1<y2:
                edges.append((x1,y1,y2,(x2-x1)/(y2-y1)))
    if not edges:
        return
    lo = max(0,math.ceil(min(e[1] for e in edges)-.5))
    hi = min(HEIGHT,math.ceil(max(e[2] for e in edges)-.5))
    for row in range(lo,hi):
        y = row+.5
        xs = sorted(x1+(y-y1)*slope for x1,y1,y2,slope in edges if y1<=y<y2)
        for start,end in zip(xs[::2],xs[1::2]):
            a,b = max(0,math.ceil(start-.5)),min(WIDTH,math.ceil(end-.5))
            if a<b:
                p = row*WIDTH+a
                channel[p:p+b-a] = b"\xff"*(b-a)


def chunk(kind,payload):
    packet = kind+payload
    return struct.pack(">I",len(payload))+packet+struct.pack(">I",zlib.crc32(packet))


def main():
    dataset_dir = Path(sys.argv[1]) if len(sys.argv)>1 else None
    channels = [bytearray(WIDTH*HEIGHT),bytearray(WIDTH*HEIGHT)]
    for area in BBOXES:
        for i,layer in enumerate(LAYERS):
            source = dataset_dir / f"{area}_{layer}.geojson" if dataset_dir else None
            data = json.loads(source.read_text()) if source else fetch(area,layer)
            for record in data["features"]:
                g = record["geometry"]
                if not g:
                    continue
                groups = [g["coordinates"]] if g["type"]=="Polygon" else g["coordinates"]
                for rings in groups:
                    fill_polygon(channels[i],rings)
            print(area,layer,len(data["features"]))
    raw = bytearray()
    for row in range(HEIGHT):
        a,b = row*WIDTH,(row+1)*WIDTH
        rgb = bytearray(WIDTH*3)
        rgb[::3] = channels[0][a:b]
        rgb[1::3] = channels[1][a:b]
        raw.extend(b"\0"+rgb)
    dst = Path(__file__).resolve().parents[1]/"materials"/"nyc_street_plan.png"
    dst.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",struct.pack(">IIBBBBB",WIDTH,HEIGHT,8,2,0,0,0)) +
                    chunk(b"IDAT",zlib.compress(raw,8))+chunk(b"IEND",b""))
    print(dst.name,WIDTH,HEIGHT,dst.stat().st_size,"bytes")


if __name__=="__main__":
    main()
