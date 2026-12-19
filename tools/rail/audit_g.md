# Crosstown G running-rail audit

Audit-only baseline for the 21 public stops from Court Sq (G22) to Church Av (F27). It clones the runtime corridor into a local five-car R211T candidate. It does not activate the stock, patch the service, run a renderer, or change either terminal. The fleet-integration baseline for the first run was `bc92a9d`.

## Run

From the project directory, point `GODOT` at the local Godot 4 executable and `MTA_LRS` at the extracted public FileGDB:

```sh
"$GODOT" --headless --path . --single-threaded-scene \
  -s res://tools/rail/audit_g_sweep.gd -- --out=/tmp/g-swept-audit.json
uv run --with pyogrio --with shapely --with pyproj python tools/rail/audit_g_sources.py \
  "$MTA_LRS" data/nyc_subway_overview.json /tmp/g-swept-audit.json /tmp/g-audit
```

Add `--strict` after `--` to make any finding exit nonzero. The GeoJSON overlays the two game roads, the two public MTA roads, and the 21 station pins. The TSV reports median, 95th percentile and maximum game-to-source planar deviation for both lanes of every interstation section. Georeferencing uses the game's own projection. Inputs are distinguished from modeled railhead elevations; this is not construction geometry.

The 2 m sweep uses all five bodies, both trucks per body and both roads. It compares current visual truck frames with a rail-chord frame at the modeled 82-inch truck wheelbase; computes wheel-tread residuals, body support error, each coupler face separation/change and existing open-gangway joint acceptance; screens neighboring lanes and deck footprints; and checks visible railhead coverage from `NetworkTracks`' retained mesh spans. Grade and directional step are position-based. This is not a continuous collision or dispatch replay: tight clearance flags near deliberate switches require geometric review and the final candidate still needs a timed both-terminal rider/turnback run. Station fits are at modeled existing dock centers, with no attempt to find better offsets. The overlap screen finds plan/height envelope candidates; it is not proof of two simultaneous scheduled trains colliding.

## Baseline and recommended sequence

The game supplies 16.893 km of nominal G paths and no masked service spans, but modeled versus retained visible railheads differ by more than 0.22 m at 228 samples, all between Fulton and Bergen. The worst gap is 0.618 m on the Fulton–Hoyt approach. Both defects and confirmed rail continuity matter: traversable service data alone doesn't prove the wheels have track underneath them.

1. **Court Sq to Greenpoint.** Preserve the solved G22 island (`city_court_square_g_island.gd`), which is the only two-sided static R211T fit (2/42 across the route). The model drops abruptly south of 21 St, before Greenpoint: 45.4% peak grade and 26.1° per 2 m change in rail direction. Fit true XY before vertical smoothing with independent level anchors; don't stretch the known 21 St dock or zero out the existing new Court Sq platform work. Court Sq has a logical terminal turn but no physical turnout in this baseline.
2. **Greenpoint through Bedford–Nostrand.** Fit a shared pair from the public two roads, not two copies of a coarse GTFS curve. Preserve source lateral spacing where it changes and adapt the platform edges around the physical track envelope. Nassau–Metropolitan misses one source road by up to 14.96 m; Myrtle–Willoughby–Bedford–Nostrand has sharp heading changes. Do not infer use of any third track from regular service frequency alone.
3. **Fulton–Hoyt–Bergen.** The current G deviates from the public pair by 21.57 m between Fulton and Hoyt. Areas of the target game lane around Hoyt coincide with modeled A/C envelopes; the game needs distinct roadway ownership at Hoyt and a deliberate shared F/G path after the sourced Culver merge, not a blanket collision tolerance. Retain the distinct public Bergen stopping and through-running levels.
4. **Culver viaduct and south of 7 Av.** Maintain the verified elevated layout and smooth the Bergen–Carroll blend. The existing detailed archive stops around 7 Av. Extend the *same* local physical rail pair for F/G to Church Av; the current paths diverge and re-converge near 15 St and Fort Hamilton, with F/FX/G envelope candidates and large pitch/yaw changes. Fort Hamilton–Church misses one public road by 18.18 m. Church Av currently has a logical turn, no physical turn, and insufficient rail for a centered 92.202 m R211T. Source the passenger movement before implementing it; don't model private areas or infer switch geometry merely because the stop is a terminus.
5. **Vehicle solver after rail cleanup.** `NetworkTrainVisuals` currently calls `NetworkService.pose_at` for both animated trucks, giving each the same 13.589 m body-chord sampler. The model's two truck frames should instead follow their own 2.0828 m wheelbase chords on that rail. The body then follows the two mounted pivots, with a bounded stationing solve for fixed pivot spacing on curves. Re-evaluate the inter-car faces with small permitted drawbar articulation and require all four gangways to remain in range when the formation moves. On the baseline, the largest modeled displayed wheel deviation is 1.544 m (0.336 m even with a wheelbase chord on the rough input), nominal coupler-face separation 2.110 m, and face-vector change 1.102 m per 2 m. The existing open-gangway gate rejected 7,712 sampled joints. The largest body step was 2.094 m per 2 m of chainage, so this spatial pass did not see a large through-running position jump; it did not test a timed terminal reversal. These are game measurements, not real-car tolerances.

## Public references

- [MTA G timetable and stop order](https://www.mta.info/schedules/subway/g-train); [MTA five-car Crosstown formation](https://www.mta.info/document/143306#page=8); [MTA R211T service on G](https://www.mta.info/document/167241#page=9). This supports modeling one five-car R211T, not exclusive use of R211T on the whole line.
- [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7): `IND-E-1`/`IND-E-2` (FIDs 1119/1125) meet `IND-B-1`/`IND-B-2` (802/829) without a measurable plan gap. Stop-to-stop lengths by direction are approximately 16,898.71 m and 16,860.29 m. LRS is used only for public running-track XY, not elevation, water clearance, or interlocking operation.
- [NYC DCP Greenpoint–Williamsburg EIS, transit map/context](https://www.nyc.gov/assets/planning/download/pdf/plans/greenpoint-williamsburg/gw_feis_ch_16.pdf#page=10); [Transit Museum IND guide, Hoyt–Schermerhorn multi-track layout](https://www.nytransitmuseum.org/wp-content/uploads/2026/03/DEEP-DIVE-REVISED-IND-100-years-3-22-26.pdf#page=10); [MTA Culver Viaduct and elevated Smith–9 St](https://www.mta.info/document/11976#page=3).
