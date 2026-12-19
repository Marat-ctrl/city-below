# G: Greenpoint Av to Bedford–Nostrand Avs

The six running sections now follow the midpoint and changing spacing of the same two public Crosstown passenger roads. Both geometry consumers use these fits. The ends taper into the existing straight docks: station frames, platform edges, streets, and legacy door clearances are not adjusted. Source widening into Bedford–Nostrand is represented away from the dock, without moving the existing platform or modeling a third passenger road from inference.

The [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7) supplies the XY of `IND-E-1` and `IND-E-2` (features 1119/1125). The [public G timetable](https://www.mta.info/schedules/subway/g-train) provides the stop order. LRS does not give a usable railhead profile: modeled dock elevations are joined with smooth grades. The extracted lateral dimensions are track-center distances, not surveyed platform gaps. Regenerate `data/mta_crosstown_middle.json` with `station_source/crosstown_middle.py`, passing the public FileGDB, Subway overview and output path.

```sh
godot --headless --path . -s res://tests/city_g_middle_approaches.gd
```

The targeted 2 m sweep measured at most 2.64% grade, 2.64° rail-direction change and 1.39° body-direction change per 2 m. The fitted interiors stay within 0.10 m of the public pair midpoint and 0.05 m of its half-spacing. All 420 legacy door bays and their seven station/street relationships stayed available. The full route sweep no longer reports heading changes over 7° in the formerly flagged Greenpoint–Nassau, Nassau–Metropolitan and Myrtle–Willoughby–Bedford sections. No running rail gaps or new adjacent-track finding buckets appear. Nominal R211T coupler separation still reaches about 0.32 m between Nassau and Metropolitan and 0.68 m before Bedford. This patch does not change coupler behavior, loosen door thresholds, or authorize R211T service. The remaining platform, Hoyt/Culver and terminal work is separate.
