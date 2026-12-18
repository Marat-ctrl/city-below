# Tidal water

A visual-only layer from [NYC Planimetric Hydrography](https://data.cityofnewyork.us/Environment/NYC-Planimetric-Database-Hydrography/pjs3-c3z5), using the city's river/basin and bay/ocean polygons. It follows their coverage boundary; it does not model tides, inland reservoirs, waves as physics, underwater facilities or the New Jersey coastline outside the source. The plane at 0 m is a visual choice, not a tide prediction.

The layer is tiled and has no collision, reflection pass or shadow workload. It does not alter `ground_at()`, shoreline walkability, or subway scenes. Faces are visible from above, not from below. A simple distance-faded pattern provides a water surface on the Mac.

Regenerate the checked GeoJSON-derived mesh with Shapely 2.1+:

```sh
curl -fsSG 'https://data.cityofnewyork.us/resource/pjs3-c3z5.geojson' \
  --data-urlencode "$where=feat_code in ('2620','2660')" \
  --data-urlencode '$order=source_id' -o /tmp/nyc-water.geojson
python3 station_source/tidal_water.py --geojson /tmp/nyc-water.geojson
```

`tests/city_tidal_water.gd` tests five bodies of water, dry land, and that the layer never supplies collision. A native Metal capture additionally verified the visible surface.
