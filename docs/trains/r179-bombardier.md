# Bombardier R179

The A car has a driver's cab. The B car has passenger-only seating and closed intercar doors at both ends. Neither has a walk-through gangway. The close models use one welded shell per car with real window and passenger-door openings. Doors, seat interiors, equipment and two animated bogie meshes are separate. The display, emergency notices, identification and the flag are original raster textures. No reference photo pixels enter the build.

## What the sources establish

- [NYCT R179 report, September 2020](https://www.mta.info/document/20276#page=1): Bombardier contract and 318 delivered cars.
- [New York Senate procurement release](https://www.nysenate.gov/newsroom/press-releases/2012/betty-little/senator-betty-little-joins-governor-cuomo-announce-600): stainless shells and assembly in Plattsburgh.
- [MTA rolling-stock inventory](https://data.ny.gov/Transportation/MTA-Subway-Rolling-Stock/kir5-i9xt): verifies 3010–3014 as A1/B/B/B/A2 and 3050–3057 as two A1/B/B/A2 units. 3010 and 3011 are the editable models' fallback numbers; the gallery shows the A display as a presentation example, not today's assignment of either unit. In-game routes replace the display and serial materials.
- [Fan Railer photo of the 3010–3014 train](https://commons.wikimedia.org/wiki/File:NYC_Subway_Bombardier_R179_at_Rockaway_BLVD.jpg) and [Mtattrain's Kings Highway photo](https://commons.wikimedia.org/wiki/File:MTA_NYC_Subway_Bombardier_R179_train_testing_at_Kings_Highway.jpg): narrow silver brow above the black bonnet, left-side operator glazing in a head-on view, stainless storm door with safety cables, lower paired lights, and four passenger door openings per side. The two nose photos take priority over an R160 shape.
- [Mtattrain's photo of 3015's saloon](https://commons.wikimedia.org/wiki/File:MTA_NYC_Subway_Bombardier_Transportation_R179_3015_interior.jpg): longitudinal lavender benches, curved grabrails and multi-rail seat screens, black speckled floor, coved fluorescent bands and a separate FIND panel.
- [Fan Railer's photograph of the Bombardier truck plate on 3017](https://commons.wikimedia.org/wiki/File:Bombardier_R179_Truck_Build_Plate.jpg): type B-45P, 82-inch axle spacing, 34-inch new wheel diameter.
- [NYC Planning Broadway Junction Transportation Study, p. 28](https://www.nyc.gov/assets/planning/download/pdf/plans/transportation/broadway_junction_pt3.pdf#page=28): 60.5-foot length class for B Division cars. The study considers a pre-procurement 75-foot R179 proposal; it is cited only for the existing car-length class, not to assert the as-built R179 dimension.

## Geometry contract

Blender X is lateral, positive Y is toward the A cab, and Z is above the railhead. In Godot, the cab points to negative Z and height is on Y.

| Feature | Value | Basis |
| --- | ---: | --- |
| Game car pitch | 18.4404 m | B Division nominal length class, not surveyed coupler pin pitch |
| Threshold maximum width | 3.012 m | Model datum |
| Side skin width | 2.962 m | Model datum |
| Threshold/floor above railhead | 1.138 m | Model datum |
| Roof/body crown | 3.570 m; vents reach 3.581 m | Photo-fit envelope |
| A passenger door centers, from cab end | +6.11, +1.78, -2.56, -6.90 m in local Y | Photo-fit estimates |
| B passenger door centers | +6.78, +2.26, -2.26, -6.78 m in local Y | Photo-fit estimates |
| Passenger clear opening | 1.270 m × 1.905 m | Modeled NYCT envelope; exact height not independently measured on an R179 |
| Slide distance | 0.650 m per leaf, longitudinal only | Animation datum that fully clears opening |
| Bogie center positions | ±6.7945 m | Shared game mounting datum; exact R179 truck centers not surveyed |
| Axle separation / nominal tread diameter | 2.0828 / 0.8636 m | Photograph of Bombardier B-45P plate, converted from inches |
| A cab partition | +7.24 m in local Y | Game datum |

No full manufacturing drawing or cab survey was available. Cab equipment and underfloor case/duct shapes are external visual approximations. The train uses the existing game's lighting, physics and boarding systems, not a reconstruction of its electrical or operating controls.

## Build and verification

Run from the City Below repository. `blender` denotes the Blender 5.3 CLI.

```sh
stage=/tmp/city-below-r179
swift tools/blender/r179/build_prints.swift "$stage/out" "$stage/prints"
blender -b -t 1 --factory-startup --python-exit-code 1 \
  -P tools/blender/r179/build_r179.py -- "$stage/out" "$stage/source" "$stage/prints"
python3 tools/blender/r179/qa_glb.py "$stage/out"
```

| Export | A triangles | B triangles |
| --- | ---: | ---: |
| Near, sliding doors and pivoted bogies | 41,628 | 38,616 |
| Mid, static with replaceable plates | 14,266 | 12,252 |
| Far, single static mesh | 7,150 | 6,704 |

The builder checks the connected manifold shell, faces and thresholds, and runs 720 rays across both carbodies, all tiers and all close leaf sweeps. The no-engine GLB audit verifies packed textures, ±6.7945 m bogie pivots, 16 correctly named and directed door leaves per car, and tier geometry limits. Route runtime, platform clearances and stop placement are outside the asset verifier; test those with the integrated Godot service before release.
