# Kawasaki R160B Siemens, 8843–8847

The native Blender models describe one five-car R160B Siemens unit: cab cars 8843 and 8847, intermediate cars 8844–8846. The F display is a modeled service example, not a claim about today’s assignment of those exact numbers. The train has closed car ends and inter-car safety barriers, not an R211T gangway.

## Drawings and photos

- [NYCT R160 equipment sheet](https://www.nycsubway.org/img/cars/sheet-r160.jpg): original cab/car-end views and A/B elevations, side and end portals, height and width, bogie and axle spacing, visible equipment envelopes. The elevation depicts Alstom-numbered cars; [Kawasaki's 2006 delivery release](https://global.kawasaki.com/en/corp/newsroom/news/detail/ba_c3061115.html) identifies it as engineering lead for the family and supplier of the trucks for both manufacturers. Photographs of Kawasaki cars control visible variation.
- [Kawasaki's metric specifications](https://www.khi.co.jp/pressrelease/detail/c3061115-1.html): class dimensions 18.352 × 2.98 × 3.665 m. [2007 order announcement](https://www.khi.co.jp/pressrelease/detail/c3070726-1.html) lists 18.325 m; the current model uses the 2006 length consistent with the NYCT drawing's nominal anticlimber datum.
- [MTA car inventory](https://data.ny.gov/Transportation/MTA-Subway-Rolling-Stock/kir5-i9xt): verifies 8843A/8844–8846B/8847A as the Siemens subtype, designated R160 ST in the dataset.
- [8847 photograph](https://www.railpictures.net/photo/827733/), [Siemens R160B photographed on F service](https://commons.wikimedia.org/wiki/File:Kawasaki_R160B-2_(Siemens)_on_the_F_train._(71_Ave).jpg), [R160B F at Herald Square](https://commons.wikimedia.org/wiki/File:R160B_F_train_at_34th_Street_-_Herald_Square_June_2026.jpg): black front bonnet, single large driver window, steel storm door, red front route indicator, paired lower lamp lenses, nested safety cables and stepped anticlimber.
- [Antenna's original design work](https://www.antennadesign.com/work/transit/r143-160-subway-car), [R160B saloon photograph](https://commons.wikimedia.org/wiki/File:R160_Interior.jpg), [NYCT-coauthored R160 A seating plan, Fig. 2(c)](https://lexciestuff.net/Papers/13-1639_Seating_20130308.pdf#page=21), and [Siemens R160B F passenger recording](https://www.youtube.com/watch?v=OPrXB1s6uZI): light slate-blue longitudinal seating, formed stainless screens, straight and curved grabs, white ceiling coves, dark resilient floor and the separate information panels.

## Dimensions

| Item | Value | Basis |
| --- | ---: | --- |
| Overall car length | 18.3515 m over anticlimbers | NYCT 60 ft 2.5 in, close to Kawasaki's nominal 18.352 m |
| Game car pitch | 18.352 m | Simulation convention, not a claim of as-built coupler pin pitch |
| Body side skin / thresholds | 2.9789 / 3.048 m | NYCT 9 ft 9.28 in and 10 ft maximum |
| Railhead to crown / finished floor | 3.665 / 1.1557 m | Kawasaki overall height; NYCT 45.5 in floor |
| Side passenger clear aperture | 1.270 × 1.905 m | NYCT 50 × 75 in; four per side |
| Truck center spacing / axle spacing | 13.589 / 2.0828 m | NYCT 44 ft 7 in and 6 ft 10 in |
| Nominal wheel diameter | 0.8636 m | NYCT 34 in; model flange protrudes 21 mm below the running surface |
| Door-center longitudinal position, A | +6.00, +1.70, −2.59, −6.88 m | Scaled from NYCT side drawing, not directly dimensioned |
| Door-center longitudinal position, B | +6.74, +2.25, −2.25, −6.74 m | Scaled from NYCT side drawing, not directly dimensioned |
| Sliding leaf travel | 0.648 m per leaf | Game travel selected to fully clear the nominal doorway |

X is lateral, positive Y toward the cab in Blender, Z upward from railhead. Godot sees the cab toward negative Z and the height on Y. Roof contours, small radii, surface textures, cab furnishing and underfloor shapes are modeled estimates. Operation of drive electronics and individual authentic cab controls is outside this asset.

## Close fittings

The [June 2026 Herald Square photo](https://commons.wikimedia.org/wiki/File:R160B_F_train_at_34th_Street_-_Herald_Square_June_2026.jpg) shows stepped lamp bezels, the wiper below the cab window, the storm-door gasket and hinges, and the returns around the side doors. The high model adds these parts without moving the shell or changing the boarding aperture. The inspection plugs follow the side elevation; their latch sizes are visual estimates.

The [early Kawasaki saloon photograph](https://commons.wikimedia.org/wiki/File:R160_Interior.jpg) shows slotted air returns, formed window surrounds, and a framed notice. The high model has these parts and the looped central grips documented by [Antenna](https://www.antennadesign.com/work/transit/r143-160-subway-car). The FIND has a framed destination screen and separate stop strip drawn for a sample Queens-bound F trip, not a live feed. The plain emergency notice and speaker perforations are original pixels, not scans; printed lettering lives in packed PNGs on sign planes.

The high meshes retain the original 22 exported meshes and 40 nodes per car; additions share the existing static mesh rather than adding one runtime node per fitting. The four MID/FAR GLBs are byte-identical to the published base. The shell's exact port geometry still comes from the original builder; the detail pass changes no game routing, motion or collision code.

## Build and checks

    swift tools/blender/r160/build_prints.swift /tmp/r160-build/prints
    blender -b -t 2 --python-exit-code 1 -P tools/blender/r160/build_r160.py -- both /tmp/r160-build
    godot --headless --path . --script res://tests/r160_asset_import.gd -- /tmp/r160-build

The A and B Blender files contain one welded, vertex-connected manifold primary shell each. Window and door cutouts have thickness returns instead of solid backing. Glass, working door pairs, truck equipment, seats and lettering plates remain separate editable parts. Printed letters and the route signs are original raster textures. Stainless and vinyl use original packed PBR materials; no photo pixels, ads or third-party models are incorporated.

| Asset | Editable high | Middle static | Far static |
| --- | ---: | ---: | ---: |
| Cab | 65,056 triangles | 17,438 | 8,048 |
| Intermediate | 59,160 triangles | 16,532 | 7,732 |

Only the high meshes carry animated-door pivots. The middle proxy preserves a separate number plate surface; the far proxy uses opaque glass and does not render the saloon. The Godot inspection controller is responsible for selection of the three tiers. The builder checks one connected manifold shell, actual doorway openings, wheel and envelope dimensions, 16 named near door leaves per car, and the exported geometry and sign resources. The close-asset build also checks that the FIND, notice and speaker maps are embedded PNGs. The Godot import test verifies both door pairs, full opening travel and serial/indicator surfaces (114 checks).
