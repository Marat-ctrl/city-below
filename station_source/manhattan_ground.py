import json
import math
import statistics
import struct
import sys
from pathlib import Path

if len(sys.argv) != 2:
    raise SystemExit('usage: python3 station_source/manhattan_ground.py exported-elevation.tif')
data = Path(sys.argv[1]).read_bytes()
assert data[:4] == b'II*\0'
unpack = lambda kind, offset: struct.unpack_from('<' + kind, data, offset)
directory = unpack('I', 4)[0]
count = unpack('H', directory)[0]
tags = {tag: (kind, items, offset) for tag, kind, items, offset in
        (unpack('HHII', directory + 2 + i * 12) for i in range(count))}
assert tags[259][2] == 1 and tags[339][2] == 3 and tags[258][2] == 32
width, height = tags[256][2], tags[257][2]
block_width, block_height = tags[322][2], tags[323][2]
offsets = unpack(f'{tags[324][1]}I', tags[324][2])
dx, dy, _ = unpack('ddd', tags[33550][2])
_, _, _, west, north, _ = unpack('dddddd', tags[33922][2])
stride = math.ceil(width / block_width)

def terrain(lat, lon):
    x = int((lon - west) / dx)
    y = int((north - lat) / dy)
    heights = []
    for row in range(max(0, y - 1), min(height, y + 2)):
        for col in range(max(0, x - 1), min(width, x + 2)):
            tile = offsets[(row // block_height) * stride + col // block_width]
            if not tile:
                continue
            z, = unpack('f', tile + 4 * ((row % block_height) * block_width + col % block_width))
            if math.isfinite(z) and -12 < z < 140:
                heights.append(z)
    return round(statistics.median(heights), 1) if heights else None

output = {
    'source': 'https://elevation.its.ny.gov/arcgis/rest/services/NYC_TopoBathymetric_2017_1_meter/ImageServer',
    'datum': 'NAVD88, Geoid 12B',
    'sample': '2017 bare earth, exported at about 10 m; median of 3 x 3 pixels. Not a surveyed stair sill, platform or bridge deck.',
}
for label, filename, collection in [
    ('stations', 'data/manhattan_network.json', 'stations'),
    ('entrances', 'data/manhattan_public_entrances.json', 'entries'),
]:
    rows = json.loads(Path(filename).read_text())[collection]
    sampled = {row['id']: terrain(row['lat'], row['lon']) for row in rows}
    output[label] = {key: value for key, value in sampled.items() if value is not None}
    missing = [row['id'] for row in rows if row['id'] not in output[label]]
    print(label, len(sampled), 'missing', missing)
Path('data/manhattan_ground.json').write_text(json.dumps(output, indent=2) + '\n')
