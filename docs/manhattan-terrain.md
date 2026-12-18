# Manhattan surface

The terrain is bare earth from NYS's [NYC 2017 topobathymetric elevation service](https://elevation.its.ny.gov/arcgis/rest/services/NYC_TopoBathymetric_2017_1_meter/ImageServer), in metres relative to NAVD88 (Geoid 12B). The source is an approximately 10 m WGS84 GeoTIFF export; the game mesh uses a 24 m grid and measures heights only from dry parts of that export. The borough’s [Department of City Planning boundaries](https://data.cityofnewyork.us/City-Government/Borough-Boundaries/gthc-hcne/data) trim the coast at mean high tide. [NYC DOT Hydrography](https://a841-dotweb01.nyc.gov/arcgis/rest/services/GAZETTEER/NYCDOTBaseMap_Dark/MapServer/33) supplies inland lake and pond cutouts.

The mesh includes the main island, Marble Hill, Roosevelt Island, Randall's and Wards islands, and other borough land within the DEM extent. The supplied raster ends around latitude 40.695° N, so harbor islands south of it are not extended from guessed heights. The mesh contains no buildings or water plane. The pavement finish is generic; it is not an authoritative inventory of street surfacing, curb profiles, road decks, or subway elevations.

The same geographic origin and scale are used by `ManhattanPreview.project` and the terrain lookup. `ground_at(x, z)` returns a source height in metres NAVD88; water and places outside the land mesh return `NAN`. Translated public exit scenery and local track cuts do not change these measurements. The terrain itself has no physics bodies. A walking mode should test its next horizontal step against the height query, reject steps off land or over a walking slope limit, and not treat bare-earth elevations as bridge decks or station thresholds.

Generate the runtime asset with Python 3, NumPy, Shapely 2 and mapbox_earcut:

```sh
python3 station_source/manhattan_terrain.py nyc-elev.tif manhattan-shore.geojson \
    data/manhattan_terrain.bin --hydrography manhattan-hydro.geojson
```

The shoreline export is the Manhattan feature (BoroCode 1) from the official [arcGIS nybb service](https://services2.arcgis.com/IsDCghZ73NgoYoz5/ArcGIS/rest/services/nybb/FeatureServer/5). The Hydrography export uses feature codes 2600 (Lake/Reservoir) and 2610 (Pond). Both exports use EPSG:4326. If packaging Godot with packed resources, include `data/manhattan_terrain.bin` in the export filter.
