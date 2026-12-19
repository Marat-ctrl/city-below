# Kawasaki R188 for City Below

Three editable vehicle roles (A/B/C) at real scale. The near mesh builds one
connected manifold steel shell with open windows and door pockets; the leaves,
trucks, floor and furnishings remain separate. The model was built from
geometric sections and procedural artwork, not a reskin or a photo overlay.

## Output layout

- r188-cab is the physical A cab, including control stand, framed front
  route marker, black mask, Kawasaki center storm portal and red lamp surrounds.
- r188-intermediate is the non-cab B coach.
- r188-c-car is the C intermediate. It shares the passenger shell and door
  geometry with B but has a different underfloor equipment silhouette. The
  specific extra equipment box is a labeled reconstruction, not an observed
  make or exact installation location.
- Each role has near GLB (.glb), middle (-mid.glb), and far (-lod.glb). Door
  pivots exist in near where they are used for gameplay. All tiers have the
  proper bogie pivots. Editable .blend files are the near masters.
- Serial textures cover the real indexed factory batch 7811–7821. The
  production consist order from the fleet inventory is
  A1–C–B–B–A2 | A2–B–B–B–C–A1, with cab reversals at canonical 4 and 10
  (zero-based) and C roles at 1 and 9.

## Sources and limits

- [Kawasaki’s R188 order announcement](https://global.kawasaki.com/en/corp/newsroom/news/detail/new_york_city_transit_to_order_new_model_subway_cars.html)
  establishes the R142A lineage and CBTC role. The short translated dimension
  line appears to exchange cross-section axes and is not used as a gauge
  drawing.
- [Kawasaki’s first acceptance release, 23 Jan 2014](https://origin.global.kawasaki.com/en/corp/newsroom/news/detail/?f=20140123_1100)
  confirms a three-train base order at eleven cars per train.
- [MTA Subway Rolling Stock inventory](https://data.ny.gov/Transportation/MTA-Subway-Rolling-Stock/kir5-i9xt)
  gives fleet IDs and type/role data. [MTA’s CBTC strategy](https://future.mta.info/documents/MTA%202050%20-%20Modernizing%20Signals-Making%20Service%20More%20Reliable.pdf#page=4)
  depicts R188s on the Flushing 7 in Queens. [Kawasaki’s 2013 report](https://global.kawasaki.com/en/corp/sustainability/report/environmental/pdf/13_houkokusyo_07.pdf#page=3)
  supplies a manufacturer image.
- [Exterior reference by Gary Chatterton](https://www.nycsubway.org/perl/show?158923)
  shows the silver storm portal, dark glazing surround, crimson headlight
  plates and recessed round matrix marker of 7876. [Interior reference
  photograph](https://commons.wikimedia.org/wiki/File:R188_7_train_interior.jpg)
  shows the blue benches, ladder guards, end door, poles, white diffusers and
  roof slits. These links are reference only. No photo pixel, decal or
  third-party art is embedded. The U.S. flag, fleet plates, matrix letters,
  station strips and safety notices are made procedurally for this model.

The game uses 15.6464 m pitch, 1.13665 m floor-to-rail, and bogie
centers **10.9728 m apart** (2 × 5.4864 m) with a 2.0828 m axle spacing.
The 3.6227 m crown, 2.621 m body width, modeled 1.33985 m sill half-width and
1.3716 m × 1.905 m door openings are calibrated to the A-division envelope
and community dimensions, not a surveyed original manufacturing drawing.
Door positions, lower equipment details, cab instruments and weathering are
reconstructions. Routes and performance are not enabled by these assets alone.

## Reproduce / verify

In the repo, run Blender 5.3 with one CPU thread from this directory. The
overlay can specify CITY_BELOW_BLEND_TOOLS to the existing tools/blender folder.
Source objects remain available in the named .blend masters.

    blender -t 1 -b --python-exit-code 1 --python build_r188.py -- /path/assets/r188 --source source
    python3 qa_r188.py /path/assets/r188
    blender -t 1 -b --python-exit-code 1 --python qa_r188.py -- /path/assets/r188 --source source

Native checks: 438 door rays per role (open aperture and clear retract pocket,
both closed leaves, and half-slide transitions). Export checks compare
role/name schema, contained PNG material slots, dimensions, triangle budgets,
and degeneracy/finite transforms. In each cab tier, nine front-facing rays
must reach the textured route display without hitting its housing. Manifold
shell validation is run on every Blender export tier.

| Asset | Near | Mid | Far |
| --- | ---: | ---: | ---: |
| A | 94,404 | 25,544 | 8,270 |
| B | 90,742 | 23,278 | 7,208 |
| C | 91,906 | 23,290 | 7,220 |
