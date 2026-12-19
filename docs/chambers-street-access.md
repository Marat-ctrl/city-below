# Chambers St (1/2/3): public access

The Broadway–Seventh Avenue station is MTA GTFS stop `137`, not the Chambers St A/C station or the Chambers St J/Z station. The [MTA entrance inventory](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja) lists these six two-way public entrances.

| MTA row | Type | Latitude | Longitude |
|---|---|---:|---:|
| `row-euar.p5kn.k2b2` | Stair | 40.7154451 | −74.0094670 |
| `row-35vg_zqky_6hfy` | Stair | 40.7155528 | −74.0094938 |
| `row-pami-mkzc_fbzm` | Stair | 40.7157126 | −74.0093289 |
| `row-saqh_mrs5~qn8r` | Stair | 40.7153917 | −74.0091988 |
| `row-jg2p_rhub-w22f` | Stair | 40.7155616 | −74.0090760 |
| `row-33z9_nap8_65vf` | Elevator | 40.7158293 | −74.0093180 |

The five stairs meet the central mezzanine **above** the two island platforms. [Manhattan Community Board 1, p. 9](https://www.nyc.gov/assets/manhattancb1/downloads/pdf/resolutions/04-10-19.pdf#page=9) records the street lift at the northwest corner of Hudson St and Chambers St and two additional platform lifts. The [July 2004 Electric Railroaders' Association bulletin, p. 1](https://erausa.org/pdf/bulletin/2000s/2004/2004-07-bulletin.pdf#page=1) distinguishes the street lift to the unpaid side of the mezzanine from the separate lift down to each platform on the paid side. The [NYC Planning map, p. 5](https://www.nyc.gov/assets/planning/download/pdf/plans-studies/zoning-for-accessibility/applicability_maps/mn01.pdf#page=5) locates the station envelope but labels its outline illustrative. [Robbie Rosenfeld's street photo](https://www.nycsubway.org/perl/show?101027) shows the glass and stainless entry enclosure. [Aliandro Brathwaite's mezzanine photo](https://www.nycsubway.org/perl/show?97370) shows the lift and stair relationship and the upper black railing overlooking the platform.

The coordinates above do not establish a door heading, top-of-rail elevation or the path dimensions below ground. No passage, shaft or stair measurements were found in the public sources.

The current pass uses the first two rows at their published XY coordinates. Both southwest stairs meet the same west lobby. From there the player can descend to either island or turn back and walk out the other stair without a map action. The game uses its existing street and rail heights; stair widths, runs, headings and interior limits were fitted to those heights and are not surveyed. The three other stairs and all three lifts retain their previous approximation or remain unmodeled; this is not an accessibility route.

`tests/city_chambers_street_walk.gd` walks the player from both published street pins to the station, checks both island floors and returns by the opposite stair. It verifies the movement at every physics tick and does not set the player position again after placing them on the initial sidewalk.
