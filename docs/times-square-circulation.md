# Times Sq–42 St in City Below

The main scene uses five operating decks in complex 611. Bryant Park and Fifth Avenue are connected stations. Their six tracks are excluded from the count below. Closed platforms, storage tracks and interlockings are excluded.

| Deck | Active platform tracks | Islands | Access in the game |
|---|---:|---:|---|
| Seventh Avenue 1/2/3 | 4 | 2 | Outer 1, inner 2/3. Each island has stairs up to Broadway and Shuttle, down to 7, A/C/E and street choices. |
| Broadway N/Q/R/W | 4 | 2 | Upper concourse to Seventh Avenue and Shuttle, lower connection to 7. |
| Flushing 7 | 2 | 1 | Stairs up to the lower mezzanine. Select Broadway, Seventh Avenue or Port Authority. |
| 42 St Shuttle S | 2 | 1 | Tracks 1 and 4, six cars each. The east connector leads to Bryant Park. |
| Port Authority A/C/E | 4 | 2 | Staggered islands. The W 41 St passage serves the lower concourse. |

## Dimensions and evidence

- [MTA DOS Track LRS](https://data.ny.gov/d/dyuj-5if7), DOS_Track_Network, EPSG:2263. Cross sections through the MTA stop coordinates, rotated to the game street axes, metres per survey foot 0.3048006096. At 40.755290, -73.987495 the four IRT-V axes project to −13.035, −3.418, +0.747 and +10.371 m. The model centres the pairs at ±11.69 and ±2.08 m, a symmetric fit near the middle of the platforms. At 40.755477, -73.987691 the IRT-CC pair is 11.983 m apart, modeled at ±5.99 m. The real lines curve and diverge. These are horizontal measurements only.
- [Broadway and Eighth Avenue measurements](times-square-broadway-eighth-tracks.md) include the existing representative service patterns. The game does not dispatch every service variation.
- [National Register nomination, section 7](https://s3.amazonaws.com/NARAprodstorage/lz/electronic-records/rg-079/NPS_NY/04001016.pdf) and [station layout](https://en.wikipedia.org/wiki/Times_Square%E2%80%9342nd_Street_station#Station_layout) describe the two levels and circulation under 41st Street. [MTA connector work](https://www.mta.info/document/163616) describes the Bryant Park connection.
- [WSP design](https://www.wsp.com/en-us/insights/times-square-shuttle-station-prepares-for-reconstruction) and [MTA completion update](https://www.mta.info/document/85841) inform the rebuilt Shuttle. The island is 28 ft wide. The 102 m deck allows clearance around six cars of 15.6464 m nominal pitch. Length is a game estimate.

## Limits

Nine game links include two east connections, S to Bryant Park and Bryant Park to Fifth Avenue. Links are selectable walks with shared sections, not a count of physical corridors. Only the selected passage streams in. The upper and lower stair locations, turns, vertical grades, and landings are fitted to the game. The entire trapezoidal concourse, elevator network, fare arrays, and individual stair inventories are not reconstructed. The east connector has no time-of-day closure in the simulation.

## Walking checks

Run the scripts under `tests/` with Godot in the project directory using `--headless --max-fps 30 --script res://tests/<file>`.

- `city_times_square_irt_tracks.gd` probes the rail positions, car alignment and boarding side at Seventh Avenue and Flushing.
- `city_times_square_shuttle_approach.gd` checks the six-car stops and approach curvature. The track alignment continues straight past the shorter deck.
- `city_times_square_transfer_graph.gd` and `city_times_square_transfer_walk.gd` exercise the public links and their return directions.
- `city_times_square_west_passages.gd` checks train clearance and grades. The full in-game walk from the Seventh Avenue lower mouth to the Port Authority mouth includes approaches and is about 311 m. The shared straight stretch from the Flushing junction is about 179 m.
- `city_times_square_sidewalk_to_sidewalk.gd` follows a continuous route between Eighth and Fifth avenues. Append `-- --reverse` for the other direction.

## Street and fare-control pass

The [2024 MTA entrance inventory](https://data.ny.gov/d/i9wp-a4ja) lists 28 records for complex 611. Two passage records lead into Port Authority and are excluded from sidewalk navigation. The game builds 11 Seventh Avenue, four Broadway, two Shuttle and nine Port Authority street connections. A doorway pin confirms its horizontal position, not the stair alignment, number of steps or whether it is open today.

The Broadway Plaza fare bank follows the [June 2022 opening report](https://www.erausa.org/pdf/bulletin/2020s/2022-06-bulletin.pdf#page=6) for the count of ten turnstiles, two emergency gates and ten glazed panels. The panels use tinted surfaces. Each selected approach streams its own view of the bank. Other street branches use representative three-lane banks. The metal housings have collision, while payment, rotating arms and emergency latches are not simulated.

[MTA's equipment description](https://www.mta.info/document/88326#page=3) identifies the Broadway platform elevators and a three-stop connection elsewhere in the complex. The seven modeled platform cabins use two stops and automatic travel. Enter the centre of a car and exit through the opposite side. The plaza street lift reaches an intermediate landing with stairs beyond. These rides are not a complete accessible route. Exact shaft positions, a continuous three-stop elevator and the full set of interior stairs remain unresolved.

The test `tests/city_times_square_frontages.gd` builds each branch, checks street coordinates and fare banks, and cycles the cabins. It does not walk every individual street branch.
