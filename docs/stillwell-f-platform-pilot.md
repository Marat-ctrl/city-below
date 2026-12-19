# Stillwell Avenue F island pilot

The [NYCT survey](https://tile.loc.gov/storage-services/master/pnp/habshaer/ny/ny1800/ny1863/data/ny1863data.pdf#page=3)
identifies the Culver passenger island as platform 3, between Tracks 5 and 6.
[Public NYCT Track LRS](https://data.ny.gov/d/dyuj-5if7) places those rails
at −1.698 m and −12.961 m in the existing game frame's central cross-section.

This pass matches Track 5 at −1.70 m in the station and retains the modeled
Track 6 at −11.10 m. Using the source's exact Track 6 without moving the
neighboring D track would leave 1.94 m between those two track centers, less
than the two cars' combined half-widths. The F island's fitted edges are
−9.46 m and −3.34 m; the visible coping, collision slab and boarding geometry
use those same edges. The unchanged F stair centers still serve the same
public platform.

The Q, D and N platform and running-rail fits are unchanged. The pilot takes
its rail height from the existing game and does not claim surveyed platform
dimensions, an exact Track 6 alignment, or the real Culver physical turnback.
The source for the southern throat is recorded in
[f-terminal-passenger-geometry.md](f-terminal-passenger-geometry.md) for a
coordinated rail pass. No R160B schedule, crossover, or relay is enabled here.

The Godot check clears the complete ten-car R160B shell and all doors on the
serving side in both directions for the two regular F patterns and the
express variant. It also checks boarding on the unchanged Q, D and N islands.
On the fitted stops, the minimum measured game rail margin is 0.239 m and
the nearest adjacent train envelopes remain 0.726 m apart. These are stored
dwell poses, not a dynamic proof of the complete F service.

```sh
godot --headless --path . --script res://tests/city_stillwell_f_pilot.gd
```
