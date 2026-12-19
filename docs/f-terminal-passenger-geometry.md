# F terminal geometry before R160B rollout

The [MTA F timetable](https://www.mta.info/schedules/subway/f-train) identifies
Jamaica–179 St and Stillwell Av as the F terminals under both trunk route
patterns. This audit covers the modeled end stops, not a reconstruction of an
MTA timetable or interlocking.

## Jamaica–179 St (F01)

The [MTA station work scope, p. 3](https://www.mta.info/document/148356#page=3)
confirms two island platforms under Hillside Avenue. Four public passenger
track lines run alongside them in [NYCT Track LRS](https://data.ny.gov/d/dyuj-5if7):
980 / 994 (D-1 / D-2, local pair) and 1007 / 1015 (D-3 / D-4, express pair).
The archive clips around the stop and does not model tracks beyond the passenger
station. The line's real relay operation cannot be replaced by reversing on an
invented platform crossover. In the current game the F stops at a generic
side-platform station and its rail ends at the *middle* of the deck. Both
patterns centre their old consist about 78.23 m from that middle. The ten-car
R160B has a 13.528 m rail overrun at the old berth. Moving it 13.648 m onto
valid rail does not fix boarding: one arriving side still gives only 13 safe
door centres on four cars, the departing side gives none, and neither full
formation passes.

The public tracks at the game's central cross-section are D-2 −10.921 m,
D-4 −3.572 m, D-3 −0.159 m and D-1 +7.156 m, measured in the existing game
station frame. The next geometry pass needs two passenger islands and four
rails on those verified alignments, a complete berth, then a separately
verified relay solution. It should not simply lower the docking thresholds.

## Coney Island–Stillwell Av (D43)

[NYCT's HAER survey](https://tile.loc.gov/storage-services/master/pnp/habshaer/ny/ny1800/ny1863/data/ny1863data.pdf#page=3)
identifies the Culver/F tracks as 5 and 6 on platform 3, with passenger
approaches from the south. The [Transit Museum's operating brochure](https://www.nytransitmuseum.org/wp-content/uploads/2023/07/ConeyIslandBrochure_070823.pdf#page=1)
also identifies this as the F platform after the rebuild. The historic survey's
platform dimensions do not substitute for an as-built survey of the current
deck or its grade.

| Public passenger link | NYCT Track LRS FID | Extracted horizontal length |
| --- | ---: | ---: |
| Track 5 / Track 6 | 356 / 357 | station windows only |
| BMT-A-1, connects Track 5 to IND-B-1 | 41 | 578.779 m |
| BMT-A-2, connects Track 6 to IND-B-2 | 52 | 592.709 m |
| Culver crossover BMT-A-945A_945B_S57 | 88 | 24.155 m |
| Culver crossover BMT-A-955B_955A_S57 | 89 | 20.866 m |

The 41/52 passenger sections connect at both ends within 1 cm in the source.
The two diagonals link that same passenger pair. The nearby 90/91 diagonals
connect the adjacent Brighton pair, not the F. The station archive contains all
eight through platform roads as references because an isolated shift of the F
roads can encroach on the adjacent track or platform. Only the F passenger pair
and its two crossover links are included outside the station windows.

At the game's central cross-section, the public Track 6 and 5 coordinates are
−12.961 m and −1.698 m; the game uses −11.10 m and −1.90 m. The existing F
island edges (−9.67 m / −3.33 m) overlap the sill envelope on the modeled
tracks. If only the rails are moved onto the source, the western edge would
still be about 1.77 m from the R160B's Track 6 sill. A real-platform refit must
register the adjacent roads, the island deck and the passenger approach as a
unit. The game has 0.240 m of whole-consist rail margin at its current berth, no
safe platform aperture and no bound physical turnout, for both F patterns.

## Repeat the audit

```sh
uv run --with pyogrio --with shapely --with pyproj python station_source/f_terminal_passenger_tracks.py \
  /path/to/Subways_Track_LRS.gdb data/nyc_subway_overview.json data/mta_f_terminal_passenger_tracks.json
godot --headless --path . --script res://tests/city_f_terminal_geometry.gd
```

The test prints modeled berth and rail measurements separately from the public
horizontal source. It probes both F patterns in both directions. Use
`-- --require-docking` when testing a candidate terminal fix; it requires the
whole ten-car formation to fit and a physically bound turnback at both ends.
The archive is diagnostic only and does not change train placement or enable F.
