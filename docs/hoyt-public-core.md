# Hoyt–Schermerhorn: the public station core

A/C and G now use two distinct pairs of running roads through the game station. The two public boarding islands sit between each G road and its neighboring A/C road. Both islands use a common modeled passage to the existing public street entrances.

| At the centre of the station | Running-road position in the game station frame |
| --- | ---: |
| `IND-A-3` (FID 610) | −11.559 m |
| `IND-E-2` (FID 1125) | −2.138 m |
| `IND-E-1` (FID 1119) | +2.138 m |
| `IND-A-4` (FID 618) | +11.736 m |

The shared running and rendering code samples these roads along the platform; it does not spread four constant-width rails apart at a single cross-section. The platform meshes, solid coping and passenger checks use the same section warp. The coping offset, shape of the passage and vertical datum are game geometry, not an engineering survey. The six-track complex is documented by the Transit Museum; only the four public stopping roads are modeled by this pilot, not the two outer non-stopping roads.

The fit holds the station section to 108 m from its centre and blends back to the existing game guides by 178 m. It does not certify the approaches: MTA's XY centerlines alone cannot resolve the separate crossing levels and the F/G merge towards Bergen. No fleet assignment, extra train movement, entrance coordinates or claim of accessibility has been added.

## Reproduce

- [NYCT Track LRS GIS](https://data.ny.gov/d/dyuj-5if7), station vicinity transects only.
- [New York Transit Museum IND guide, page 10](https://www.nytransitmuseum.org/wp-content/uploads/2026/03/DEEP-DIVE-REVISED-IND-100-years-3-22-26.pdf#page=10), station layout.
- `station_source/hoyt_public_core.py` extracts the four FIDs from `DOS_Track_Network` with pyogrio, pyproj and Shapely. Use the extracted FileGDB, `data/nyc_outer_station_evidence.json` and an output path to regenerate `data/mta_hoyt_public_core.json`.
- `godot --headless --path . --single-threaded-scene --fixed-fps 60 -s res://tests/city_hoyt_public_core.gd` runs the live F5 station checks.
