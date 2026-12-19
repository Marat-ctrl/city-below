# Public F/G platforms at 15 St and Fort Hamilton Pkwy

The [15 St–Prospect Park platform photograph](https://commons.wikimedia.org/wiki/File:15th_St%E2%80%93Prospect_Pk_td_(2019-02-03)_09.jpg) shows one shared island. At Fort Hamilton Pkwy, the [Queens-bound platform](https://commons.wikimedia.org/wiki/File:Ft_Hamilton_Pkwy_IND_td_(2018-04-18)_30.jpg) and the [Coney Island-bound platform](https://commons.wikimedia.org/wiki/File:Ft_Hamilton_Pkwy_IND_td_(2023-10-09)_03.jpg) are on opposite outside faces. The [NYCT G line review](https://www.nysenate.gov/sites/default/files/G%20Line%20Review%20Final%207.10.13_0.pdf#page=6) confirms that the two services share the local corridor in this part of Brooklyn.

The game uses horizontal sections of the two public local rails in the [MTA LRS](https://data.ny.gov/d/dyuj-5if7). A single fitted curve sets both station edges and the shared F/G rails. The same transform places the walkable slab, coping, roof, fixtures and boarding coordinates. At each rail the 1.604 m distance to the coping is an explicit game assumption; the LRS does not document platform edges, vertical levels, or stopping markers. Platform length, stairs and paid exit geometry remain modeled. The passenger street references are unchanged. The express bypass is not part of this archive or change.

```sh
uv run --with pyogrio --with pyproj --with shapely station_source/culver_local_platforms.py \
  /path/to/Subways_Track_LRS.gdb data/nyc_outer_station_evidence.json /tmp/culver-local-platforms.json
godot --headless --path . --script res://tests/city_culver_local_platforms.gd --fixed-fps 60
```

The baseline failed 19 of the 46 topology and floor checks. After the change, the expanded test passed 79 checks, including the three platform stairs, the shared F/G rails at five sections in each direction and the actual slab edge. The current stock reached 30/30 bays at all eight calls.

| Modeled candidate | 15 St, direction −/+ | Fort Hamilton, direction −/+ |
| --- | ---: | ---: |
| Five-car R211T on G | 20/20, 19/20 | 20/20, 18/20 |
| Ten-car R160B on F | 40/40, 36/40 | 40/40, 35/40 |

At the remaining failed bays, the curved pose puts the sill too close to the coping or slightly over it. These counts are from the game's current stop centers; they are not acceptable substitutes for a later berth and clearance check. The route and stock assignment tables are unchanged.
