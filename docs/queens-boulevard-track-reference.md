# Queens Boulevard local and express tracks around Elmhurst

This pass covers Jackson Heights–Roosevelt Av, Elmhurst Av, Grand Av–Newtown and Woodhaven Blvd on the underground Queens Boulevard Line. The two outer tracks carry the modeled M/R and late-night F local patterns. The two middle tracks carry the modeled E/F/FX express patterns. The express uses the inside faces of Roosevelt Avenue's two islands and passes the three side-platform stations without stopping. The elevated 7 track geometry and upper station are unchanged.

## References

- [MTA Subway Track LRS](https://data.ny.gov/d/dyuj-5if7), layer `DOS_Track_Network`, contains the four public running axes `IND-D-1` (FID 980), `IND-D-2` (994), `IND-D-3` (1007) and `IND-D-4` (1015). The original XY uses EPSG:2263; all four rows have zero Z. At Roosevelt Avenue the source outer axes are about 20.75 m apart and the inner axes about 4.08 m apart. The game uses those horizontal separations and models the vertical profile, shell and platform dimensions.
- [MTA Subway Schedules: 2026](https://data.ny.gov/d/g8es-h7gb) revenue rows for January 7 identify the D1/D2 local tracks (M, R and late-night E/F) and D3/D4 express tracks (regular E/F and FX) at Jackson Heights. The [E](https://www.mta.info/schedules/subway/e-train#page=1) and [F](https://www.mta.info/schedules/subway/f-train#page=1) timetables note their late-night local operation. This patch does not add a separate late-night E variant or change the game's existing stop roster.
- [DHK, Roosevelt Avenue/74th Street Station Complex Rehabilitation](https://www.dhkinc.com/project/roosevelt-avenue-74th-street-station-complex-rehabilitation/) and [FXCollaborative's built project](https://www.fxcollaborative.com/projects/88/roosevelt-avenue-intermodal-station/) document the separate elevated and underground levels and the public mezzanine/stairs. The [Queens Boulevard passenger-platform photo survey](https://www.nycsubway.org/wiki/IND_Queens_Boulevard_Line#Roosevelt_Avenue-Jackson_Heights) records two islands at Roosevelt Avenue and side platforms farther east. The game uses a schematic mezzanine and retains the existing playable paid connection; it does not reconstruct the station complex as built.

The archive contains only the four active public running tracks, cropped to this area. Closed tracks, off-limits spaces and exact interlockings are excluded. Fitted station approaches and vertical blends are not surveyed grades.

To regenerate the archive:

```sh
uv run --with pyogrio --with shapely --with pyproj python station_source/queens_boulevard_tracks.py \
  /path/to/Subways_Track_LRS.gdb data/nyc_subway_overview.json data/mta_queens_boulevard_tracks.json
```
