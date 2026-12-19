# Church Av public platforms

Church Av (F27, Culver) has two public islands. The [MTA running-road archive](https://data.ny.gov/d/dyuj-5if7) supplies four centerlines in plan. They cross the station in the order B1 (802), B3 (839), B4 (853), B2 (829), west to east. The local roads are on the outside and the express roads are next to the central gap. The [northbound island photo](https://commons.wikimedia.org/wiki/File:Church_Avenue_IND_td_(2019-02-03)_20.jpg) shows the express-side face; a [local G arrival](https://commons.wikimedia.org/wiki/File:Church_Avenue_IND_td_(2019-11-09)_11.jpg) and a [local departure](https://commons.wikimedia.org/wiki/File:Church_Avenue_IND_td_(2025-11-15)_02a.jpg) show the local faces in use. These are examples of public service, not a record of every track assignment.

The island slabs, coping, collision and boarding points share the same horizontal transform. The railhead elevation is the existing modeled Church Av level; the length, coping, station interior, and approach gradients are game dimensions, not a survey. The six public stair pins and street elevator pin come from the [MTA entrance inventory](https://data.ny.gov/d/i9wp-a4ja). The [MTA accessibility guide](https://new.mta.info/sites/default/files/2019-01/Accessibility_Guide_8.pdf#page=13) identifies the street lift by Church Av and McDonald Av.

The [NYCT G line review, printed page 3 note 2](https://www.nysenate.gov/sites/default/files/G%20Line%20Review%20Final%207.10.13_0.pdf#page=5) describes a separate empty move after unloading: the train continues beyond the southbound local platform, changes ends, then returns to the northbound platform to board. The pilot does not build or activate that relay. The short G rail coverage in the game ends at the public station footprint. The F and FX running paths continue through it. The model does not establish a relay grade, exact movements, or real stopping markers.

With a local Godot 4 executable and the public MTA Track LRS extracted:

```sh
uv run --with pyogrio --with pyproj --with shapely station_source/church_av_public.py \
  /path/to/Subways_Track_LRS.gdb data/nyc_outer_station_evidence.json /tmp/church-av-public.json
godot --headless --path . --single-threaded-scene --fixed-fps 60 -s res://tests/city_church_av_berths.gd
```

The test takes the physical berths from the schedule and reads the station collision/boarding footprint. It counts legacy doors, checks the candidate R160B and R211T envelopes without activating them, compares visible railhead coverage, and checks the public access paths. It does not certify G fleet deployment.

The station test covers both directions on F, FX and G. All six calls have 30 usable legacy door bays and clear all candidate door and body checks in the given fixture. Samples at 2 m intervals also cleared the platform edges for both existing and proposed stock; the worst retained railhead discrepancy was under 1 mm within the platform footprint. The full G audit no longer reports any Church Av body contact and finds rail under every scheduled leg. Earlier approach clearance, heading and consist-motion warnings remain, as do the unbound Court Sq turnout and the unmodeled Church Av relay. The F25/F26 checks retain their prior results.

Both islands were walked to the sidewalk and back. The test also walks the other five modeled street stairs and rides the street elevator in both directions. The entrances keep their published pins. This checks the game's access layout, not the as-built lower passage or a step-free route from the street to each island.
