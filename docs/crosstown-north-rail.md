# G: 21 St to Greenpoint Av

Both the rendered rails and train poses use the same local alignment between the two existing dock approaches. The interior horizontal axis follows the public passenger-track midpoint; the tapered ends meet the station rail tangents. The Court Sq approach, station frames, public entries, platform levels and Culver alignment are not moved. Existing game rail spacing is retained at the docks.

The [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7) supplies XY for `IND-E-1` and `IND-E-2` (features 1119 and 1125). The [MTA G timetable](https://www.mta.info/schedules/subway/g-train) identifies the two consecutive public stops. The [NYC Greenpoint–Williamsburg EIS](https://www.nyc.gov/assets/planning/download/pdf/plans/greenpoint-williamsburg/gw_feis_ch_16.pdf#page=10) places the route under Manhattan Avenue from Newtown Creek. None of these establishes actual railhead elevations. The vertical fit is an estimate based on the game's existing dock heights, with a lower, nearly level creek crossing and gradual approaches. The retained tunnel gauge/clearances are not an as-built survey.

Regenerate `data/mta_crosstown_north.json` with `station_source/crosstown_north.py`, passing the public FileGDB, `data/nyc_subway_overview.json`, and the output path. Test on an imported project:

```sh
godot --headless --path . -s res://tests/city_g_north_approach.gd
```

In the original game geometry, a 2 m sweep measured 45.39% maximum grade, a 21.30° maximum change in 3D rail direction, and a 3.66° maximum body pitch step. The fitted geometry measures 3.27%, 1.67°, and 0.02° respectively. Both G22 R211T berth fits and 60 legacy door positions at each of G22/G24/G26 are preserved. This does not certify G24 or G26 for R211T boarding, repair the rest of the G, or provide physically modeled terminal reversals. R211T remains disabled on the G.
