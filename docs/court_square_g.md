# Court Sq: public G platform pilot

The G level has one shared island between two passenger tracks. It is not the elevated 7 or the Court Sq–23 St Queens Boulevard deck. [Court Sq platform photograph](https://commons.wikimedia.org/wiki/File:R211_G_train_at_Court_Square_September_2025.jpg) · [NYCT G line review and passenger transfers](https://www.nysenate.gov/sites/default/files/G%20Line%20Review%20Final%207.10.13_0.pdf#page=4)

[NYCT's published track LRS](https://data.ny.gov/d/dyuj-5if7) gives the island axis and the separation between the two passenger track centerlines. The three sections in `data/mta_court_square_g_platform.json` span 70 m: their track separations are 9.285, 9.292 and 9.300 m. The game places the two rails at ±4.646 m from the fitted centerline. The 1.604 m distance from each rail center to the coping is a model allowance, not a measured platform edge. The floor height, platform ends, and shape of the modeled approach and upper landing remain estimates. The existing public transfer destinations and street entrance coordinates are unchanged.

The old side-platform kit placed the coping 1.430 m from a track center and overlapped an R211T sill by about 94 mm. Correcting the topology and coping gives a nominal 80 mm horizontal gap in the five-car dock test. The tests exercise all 20 door bays on a single side in each timetable direction, collision just inside and outside both curbs, the above-rail passenger stair, and the existing 7 and Queens Boulevard links. They do not prove an operating turnback or authorize R211T on the whole G. The G fleet remains unchanged.

To reproduce the public sections and run the test:

```sh
uv run --with pyogrio --with pyproj --with shapely station_source/court_square_g.py \
  /path/to/Subways_Track_LRS.gdb data/nyc_outer_station_evidence.json /tmp/court-square-g.json
godot --headless --path . --script res://tests/city_court_square_g_island.gd --fixed-fps 60
```
