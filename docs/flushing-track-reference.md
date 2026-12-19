# Public Flushing running tracks

The 7 uses the distinct outer pair east of Queensboro Plaza. The simulated peak express uses the single reversible middle track, serving Woodside–61 St, Junction Blvd and Mets–Willets Point. At 111 St, the middle track passes above the two local tracks without boarding. Queensboro Plaza and the Hudson Yards terminal stay outside this change.

## Sources and limits

- [MTA Subway Track LRS](https://data.ny.gov/d/dyuj-5if7), layer `DOS_Track_Network`, provides the passenger XY axes `IRT-C-1` (FID 1274), `IRT-C-2` (1275) and `IRT-C-M` (1308). The track records are in EPSG:2263; published Z values for these rows are all zero. The game clips the alignment for this passenger segment and fits straight, boardable platform edges. Rail elevations, grade transitions and switch geometry are modeled.
- [NYC Planning, North Corona Transportation Study, p. 65](https://www.nyc.gov/assets/planning/download/pdf/plans/transportation/td_partonenorthcorona.pdf#page=65) records the regular peak-direction stop pattern between Queensboro Plaza and Willets Point. The [MTA's Woodside construction notice, p. 2](https://www.mta.info/document/180651#page=2) and its [2026 Subway Schedules](https://data.ny.gov/d/g8es-h7gb) show that construction-era services differ. For example, on January 7, 2026 both directions of 7X were scheduled on `0M` at Junction Blvd, while Queens-bound express used `0M` and Manhattan-bound express used `01` at Willets. The current game is a representative run, not a reconstruction of a specific day's schedule.
- [New York Transit Museum World's Fair tour, p. 8](https://www.nytransitmuseum.org/wp-content/uploads/2024/04/Worlds-Fair-Tour-Guide.pdf#page=8) documents the upper bidirectional 111 St express track. Its new steel truss and 6.05 m modeled separation show the level relationship, not measured dimensions. The two lower local passenger tracks are the only tracks reproduced at platform level.
- The [public photo survey of Mets–Willets Point](https://www.nycsubway.org/wiki/IRT_Flushing_Line#Mets-Willets_Point) shows the side–local–center–island–local–side arrangement. The game models the island and Manhattan-bound side as regular boarding surfaces. The outer Flushing-bound side is visible, but special-event passenger operations are not simulated. The center track docks at the island in both representative directions.

A single model express consist alternates directions so two 7X trains cannot meet head-on on the reversible track. This does not model MTA peak dispatch or its interlocking logic. Staff routes and non-revenue branches are not included.

To rebuild the source archive:

```sh
uv run --with pyogrio --with shapely --with pyproj python station_source/flushing_running_tracks.py \
  /path/to/Subways_Track_LRS.gdb data/nyc_subway_overview.json data/mta_flushing_running_tracks.json
```
