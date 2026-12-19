# Five-borough ground and street layer

The city view keeps the existing 24 m Manhattan archive and adds an 84 m ground mesh for the Bronx, Brooklyn, Queens, Staten Island and harbor islands outside the original archive. Both use the same local east/south projection. Heights describe bare ground in metres above NAVD88, not platform, building, transit structure or pavement surveys. The 84 m archive smooths steps, curb edges and small embankments. The city still has no buildings, water mesh, bridge decks or tunnels in this surface layer.

- Elevation: [New York State 2017 NYC topobathymetric elevation service](https://elevation.its.ny.gov/arcgis/rest/services/NYC_TopoBathymetric_2017_1_meter/ImageServer). The source is reprojected to WGS84 for the generator.
- Shore: [NYC Department of City Planning borough boundaries (clipped to shoreline)](https://services2.arcgis.com/IsDCghZ73NgoYoz5/ArcGIS/rest/services/nybb/FeatureServer/5).
- Inland open water: [NYC DOT Hydrography](https://a841-dotweb01.nyc.gov/arcgis/rest/services/GAZETTEER/NYCDOTBaseMap_Dark/MapServer/33), polygon types 2600 and 2610.
- Street layout: [NYC Office of Technology and Innovation Centerline](https://data.cityofnewyork.us/dataset/Centerline/inkn-q76z). The outer-borough pack includes constructed street, highway, alley and path records when both ends are coded at grade. Lines do not replace surveyed pavement footprints or represent bridges and ramps.

Use `NYCTerrain.ground_at(x, z)` for a bare-earth sample; off-shore or uncovered points return `NAN`. Station scenes should retain their authored walkable collision and keep the terrain hidden underground. Outer neighborhoods have chunked visual geometry, not a citywide physics collision mesh. Street widths inherit the public Centerline width where available and otherwise use a visual default.

The two new runtime archives are `data/nyc_outer_terrain.bin` and `data/nyc_street_centerlines.json`. Both are read directly with `FileAccess`; include them in the non-resource export filter when building a package for distribution. Regenerate with `station_source/nyc_terrain.py` and `station_source/nyc_streets.py`; keep raw downloads outside the game. Headless checks:

```sh
godot --headless --path . --script res://tests/nyc_terrain.gd
```
