# Pelham local and express tracks

Between 3 Av–138 St and Parkchester, the game uses the single center rail for the 6 express and the two outside rails for the 6 local. North of Parkchester the modeled peak express resumes local stops and uses the same two running rails as the local. The older city build used those same two outside rails for both services throughout the Bronx.

| Game role | MTA Track LRS | Scheduled assignment |
| --- | --- | --- |
| Southbound local | `IRT-P-2` | `02` |
| Northbound local | `IRT-P-3` | `03` |
| Peak-direction express | `IRT-P-M` | `0M` |

Horizontal geometry comes from [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7), `DOS_Track_Network` in EPSG:2263. The [runtime extract](../data/mta_pelham_running_tracks.json) contains the selected three passenger centerlines and a paired outer midpoint. Use `station_source/pelham_running_tracks.py` with the public FileGDB and `data/nyc_subway_overview.json` to regenerate the archive. Selected features have zero `Z`; the game does not interpret it as a level.

[The published revenue schedules](https://data.ny.gov/d/g8es-h7gb) show `0M` for 63 northbound and 50 southbound express calls at Hunts Point Av and Parkchester on January 7, 2026. A few trains at 3 Av–138 St have different assignments. [The MTA 6 timetable](https://www.mta.info/schedules/subway/6-train) describes express service as peak-direction service, not simultaneous two-way operation on that rail. The sandbox represents both directions with one reversible express consist. It does not reproduce the real timetable, short turns, signals, switch controls or dispatch rules.

3 Av–138 St, Hunts Point Av and Parkchester each have two island platforms around the three running tracks. The old Public Service Commission report describes the [three-track subway and elevated railway](https://nycsubway.org/wiki/IRT_Pelham_Line#Description_of_Route), and the [MTA Parkchester notice](https://www.mta.info/document/101976#page=1) confirms its elevated public boarding platforms. The [NYSDOT geotechnical report](https://www.dot.ny.gov/main/business-center/designbuildproject47/repository/X73163%20Hunts%20Point%20Geotechnical%20Data%20Report_Report%20and%20Appendix%20A_20190314.pdf#page=4) locates the portal near Whitlock Avenue and Aldus Street, but it does not supply a rail grade survey. The game's straight docking sections, vertical approaches and smooth joins onto the outer rails are modeled. The separate physical middle rail farther north is outside this scheduled-running-rail pass; it is not shown as a regular express route. No service areas or yard routes are modeled from this extract.
