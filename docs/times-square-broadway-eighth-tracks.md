# Running tracks at Times Square and Bryant Park

| Public stop | Inner pair | Outer pair | Model half-spacing, inner / outer |
|---|---|---|---|
| Broadway, Times Sq–42 St (`R16`) | Q | N, R, W | 2.05 m / 11.38 m |
| Eighth Avenue, 42 St–Port Authority (`A27`) | A | C, E | 2.16 m / 12.55 m |
| Sixth Avenue, 42 St–Bryant Pk (`D16`) | B, D | F, FX, M | 1.905 m / 8.05 m (existing shell) |

At each stop, trains traveling in the same direction use opposite faces of one island. Port Authority has one active deck. The northbound island extends north of 42nd Street, the southbound island extends south, and the two overlap briefly around 42nd Street. Train stops use the center of the correct island. No closed platform is modeled.

Bryant Park trains now serve both faces of each existing island. This pass keeps the station shell and transfer portal in place. It does not extend the track fit through Rockefeller Center or Herald Square.

## Evidence and limits

- [MTA Subway Schedules: 2026](https://data.ny.gov/d/g8es-h7gb), January 7 revenue rows for stops `R16`, `A27` and `D16` identify scheduled tracks. At R16 most N and Q trips use the pairs shown above, with some trips on the opposite pair; all sampled R/W trips use the outer pair. At A27 most A trips use the inner pair, with some using the outer pair; the sampled C/E trips use the outer pair. At D16 all sampled B/D trips use B3/B4, and F/FX/M use B1/B2. The game retains representative patterns, not scheduled track changes by hour.
- [MTA Guide to Accessible Transit, pp. 26–27](https://new.mta.info/sites/default/files/2019-01/Accessibility_Guide_8.pdf#page=16) lists both directions at 42 St–Bryant Park as same-platform B/D/F/M transfers.
- [MTA Second Avenue Subway final environmental impact statement, chapter 5B](https://www.mta.info/document/22126#page=22) notes the southbound N's local-to-express switch south of Times Square. This pass does not reproduce the switch.
- [MTA Subway Track LRS](https://data.ny.gov/d/dyuj-5if7), `DOS_Track_Network`, contains the BMT-A and IND-A passenger running axes. In EPSG:2263, take perpendicular cross sections along the game station frame at 25 m intervals through the platform area (±75 m at each stop). Measure the separation of tracks 1/2 and 3/4 at each section and halve each median. These numbers fit the Broadway and Eighth Avenue platforms. At Bryant Park the public IND-B axes are about 24.4 m apart on the outer pair, but the game keeps its narrower existing deck so the transfer mouth does not move. The map does not give reliable Z.
- [New York Transit Museum, IND Subway Deep Dive Tour, p. 12](https://www.nytransitmuseum.org/wp-content/uploads/2023/09/Deep-Dive-IND-Tour-Backgrounder.pdf#page=12) documents the two wide, staggered islands and the mezzanine above them. The 182 m usable lengths, ±76 m model stagger, grade, approach curves and compact public mezzanine are game estimates. This is not a survey of the station or its approaches.

The city-scene regression at `tests/city_times_square_broadway_eighth.gd` checks both running railheads for each lane, a boardable door on every car, the offset platform collision at A27, and matching street-mouth positions before and after the station loads.

Bryant Park keeps the stair guards for its existing street exit. Across eight F/FX/M stop patterns and directions, those guards exclude 24 individual bays on 16 cars. Every car still has a route to at least one door: `tests/city_bryant_park_boarding.gd` walked the player from the platform into all 80 stopped cars, including the 16 beside the guards. The car mesh animates grouped leaves; the guarded bays can look open even though the walking controller excludes them.
