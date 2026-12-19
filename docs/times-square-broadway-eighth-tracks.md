# Broadway and Eighth Avenue running tracks at Times Square

| Public stop | Inner pair | Outer pair | Model half-spacing, inner / outer |
|---|---|---|---|
| Broadway, Times Sq–42 St (`R16`) | Q | N, R, W | 2.05 m / 11.38 m |
| Eighth Avenue, 42 St–Port Authority (`A27`) | A | C, E | 2.16 m / 12.55 m |

At each stop, trains traveling in the same direction use opposite faces of one island. Port Authority has one active deck. The northbound island extends north of 42nd Street, the southbound island extends south, and the two overlap briefly around 42nd Street. Train stops use the center of the correct island. No closed platform is modeled.

## Evidence and limits

- [MTA Subway Schedules: 2026](https://data.ny.gov/d/g8es-h7gb), January 7 revenue rows for stop IDs `R16` and `A27`, distinguish track numbers. At R16 most N and Q trips use the pairs shown above, with some trips on the opposite pair; all sampled R/W trips use the outer pair. At A27 most A trips use the inner pair, with some using the outer pair; the sampled C/E trips use the outer pair. The game retains representative patterns, not scheduled track changes by hour.
- [MTA Second Avenue Subway final environmental impact statement, chapter 5B](https://www.mta.info/document/22126#page=22) notes the southbound N's local-to-express switch south of Times Square. This pass does not reproduce the switch.
- [MTA Subway Track LRS](https://data.ny.gov/d/dyuj-5if7), `DOS_Track_Network`, contains the BMT-A and IND-A passenger running axes. In EPSG:2263, take perpendicular cross sections along the game station frame at 25 m intervals through the platform area (±75 m at each stop). Measure the separation of tracks 1/2 and 3/4 at each section and halve each median. These numbers fit straight, symmetric platform faces to variable source axes. The map does not give reliable Z.
- [New York Transit Museum, IND Subway Deep Dive Tour, p. 12](https://www.nytransitmuseum.org/wp-content/uploads/2023/09/Deep-Dive-IND-Tour-Backgrounder.pdf#page=12) documents the two wide, staggered islands and the mezzanine above them. The 182 m usable lengths, ±76 m model stagger, grade, approach curves and compact public mezzanine are game estimates. This is not a survey of the station or its approaches.

The city-scene regression at `tests/city_times_square_broadway_eighth.gd` checks both running railheads for each lane, door side and walking entry on every car, the offset platform collision at A27, and matching street-mouth positions before and after the station loads.
