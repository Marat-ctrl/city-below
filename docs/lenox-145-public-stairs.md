# 145 St and Lenox Avenue public stairs

This is the 3 stop at West 145th Street and Lenox Avenue (302), not the 145th Street stops on Broadway or St. Nicholas Avenue. Two western stairs lead to the southbound platform fare control. The two eastern stairs are exits from the northbound platform. There is no paid passage between the platforms.

The [MTA entrances and exits dataset](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja) supplies the four mouth positions and permitted directions. Table 12-11 of [NYC Planning's One45 transit study](https://www.nyc.gov/assets/planning/download/pdf/applicants/env-review/one-45-museum/12-deis.pdf#page=24) records effective widths, rather than whole sidewalk structure widths.

| Corner | MTA row | Latitude | Longitude | Effective width | Use |
| --- | --- | ---: | ---: | ---: | --- |
| Southwest | `row-cbbc_hef4-a8kf` | 40.820343 | -73.936508 | 5.17 ft (1.576 m) | Entry and exit |
| Northwest | `row-9jwx_k3u8.f65d` | 40.8206788 | -73.936268 | 5.25 ft (1.600 m) | Entry and exit |
| Southeast | `row-xevb~tne7~u7sb` | 40.820161 | -73.936253 | 5.42 ft (1.652 m) | Exit only |
| Northeast | `row-hzc9_d823~hrbs` | 40.820602 | -73.935933 | 5.50 ft (1.676 m) | Exit only |

The [NY State 2022 orthophoto](https://orthos.its.ny.gov/arcgis/rest/services/wms/2022/MapServer) and [southwestern entrance photograph](https://commons.wikimedia.org/wiki/File:145_Lenox_IRT_sta_jeh.JPG) show the stairs parallel to Lenox Avenue at the intersection. [The street photograph of an eastern stair](https://commons.wikimedia.org/wiki/File:145_Street_Lenox_exit_vc.jpg) shows its exit-only sign. The [platform guide](https://www.nycsubway.org/wiki/IRT_White_Plains_Road_Line#145th_Street) describes the southbound platform-level fare control and the isolated eastern exit gates. An [MTA service notice](https://www.mta.info/document/125796#page=1) tells 145 St passengers to use the first five cars. This work does not change in-game train stops, car doors, or track geometry.

The four surface pins and access directions are source-based, as is the lack of a platform-to-platform passage. Stair run, rail dimensions, ceiling levels and the exact geometry of the western control room are modeled, not surveyed. Street grade uses the game's existing terrain. No photograph or private atlas page is embedded.

Run `godot --headless --path . --fixed-fps 60 --script tests/city_lenox_145_public_stairs.gd` to verify both public directions on the west and one-way exit on the east using the real player capsule.
