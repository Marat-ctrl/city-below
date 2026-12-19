# City Below

City Below is a Godot subway sandbox set in New York City. Drive an R62A between South Ferry and Rector St, or explore stations across all five boroughs on foot. It is an independent fan project, not affiliated with the MTA.

[![R62A at Rector Street](docs/images/manhattan/rector-minimap.jpg)](README.md#скриншоты)

[Русский](README.md) · [Current screenshots](README.md#скриншоты) · [December 18 development screenshots](docs/2026-12-18-progress.md) · [Roadmap (RU)](docs/roadmap.md)

## Play

Open `project.godot` in **Godot 4.7.2**, wait for the assets to import, and press **F5**. On macOS, use [Играть.command](Играть.command) to open the same city scene in a separate **1920×1080** window. The older Line 1 cab demo can be run directly from `scenes/line_1_stations.tscn` in the editor. The main city no longer offers scene shortcuts. The source project runs at a 30 FPS cap. No Blender install is needed to play.

- **Line 1:** The R62A already leaves South Ferry when the player spawns. It stops, opens its doors, waits and reverses automatically between South Ferry and Rector St. Press **T** to take that same train’s controls. Press **F2** to visit any of the line’s 38 stops on foot. Through service beyond the demo is not drivable.
- **Manhattan:** Press **F3** from the Line 1 demo to open the Manhattan map. The preview has 153 station records across 121 station complexes, with explorable platforms, schematic transfers and public exits. Walk on terrain made from NYC elevation and street data. Six modeled exteriors mark the Times Square and Bryant Park exits; most of the city is still unmodeled. [Times Square screenshots and test notes](docs/handoff/2026-12-19-times-square.md).
- **Citywide 3D preview:** Press **F4**. The map lists 475 subway station records and 21 stops on the separate Staten Island Railway; not every street entrance or transfer has walkable geometry. All 28 subway designations and the SIR use simulated service, with departure boards for the available directions. Walk straight through an open door of a stopped train. Walk out through an open door at the platform when the train stops. Nearby trains show the original R62A body, interior, glass and sliding doors; distant trains use lighter models. Platforms, grades, tracks and passages remain schematic outside the detailed demo.
- **Map:** Press **M** for the full map. The [fleet tab (Составы)](docs/fleet_catalog.md) shows model images, confirmed New York route examples, and in-game status. The bottom-left minimap follows you. The **Вся сеть** toggle in the Manhattan preview shows a citywide 2D overview; the F4 map also includes Staten Island Railway. **Tab** opens a context-specific controls card, and **F2 → Линии** opens the line reader. In the main city, clicking an exit marker or list item sets a walking waypoint. Use the separate **Переместиться к выходу** button to fast travel to a verified outdoor landing beside the exit. An optional map layer shows gray reference-only MTA entrance pins; these are not walkable destinations. The full map stays north-up; the minimap turns with the player. Colored diamonds are simulated trains, not live MTA positions.

**R211A.** The welded body has closed inter-car doors and three detail levels. Open `scenes/r211_preview.tscn` and press **F6** for the [rolling stock test scene](docs/r211_preview.md). The F5 fleet is unchanged. [Blender sources and A-line fit notes](docs/handoff/2026-12-19-r211a.md).

**R211T.** The [open-gangway variant with raster lettering](docs/handoff/2026-12-19-r211t.md) is available in `scenes/r211t_preview.tscn` → **F6**. The F5 fleet is unchanged.

| Mode | Controls |
| --- | --- |
| On foot | Click to capture the mouse; **WASD** to move, **Space** to jump, **Esc** to release. **E** interacts where prompted. |
| Waiting on a platform | **J**, or release the cursor with **Esc** and click **Ждать поезд** on the arrivals board. This advances the simulation to 30 seconds before a train you can board from this platform. If the train is already there or closer than 30 seconds, time stays put. |
| Game audio | Open the map with **M** and use the volume slider in the lower-right corner. **Shift+M** toggles mute. The level is saved. |
| Line 1 cab | **T** takes the controls, **W/S** applies power or brakes, **E** operates doors at platforms, **V** switches view, **C** changes car, and **R** changes ends at the terminus. **F** lets you leave the cab when stopped. **Shift+M** toggles Line 1 sound. |
| Manhattan | **F2** searches stations; **Home** opens the full Manhattan overview on the map. walk through a signed Transfer entrance to switch platforms, **X** lists public exits, and **T** starts a surface walk where indicated. **E/X** returns from the surface. |

## Sources and limits

- **Subway:** [MTA static GTFS](https://rrgtfsfeeds.s3.amazonaws.com/gtfs_subway.zip), [station inventory](https://data.ny.gov/d/39hk-dx4f), and [station complexes](https://data.ny.gov/d/4ta5-wz5s). See [Manhattan sources and coverage](docs/manhattan-preview.md), [station references](docs/manhattan-station-evidence.md), and [Line 1](docs/full-line-1.md).
- **Surface:** [NYS GIS NYC 2017 elevation](https://elevation.its.ny.gov/arcgis/rest/services/NYC_TopoBathymetric_2017_1_meter/ImageServer), [NYC DCP borough boundaries](https://data.cityofnewyork.us/d/gthc-hcne), and [NYC OTI Street Centerline](https://data.cityofnewyork.us/d/inkn-q76z). See [citywide terrain and road credits](docs/nyc-terrain.md).
- **Art:** [R62A model notes](train_source/README.md) and [MTA Courtesy Counts poster credits (CC BY 2.0)](station_source/poster_originals/CREDITS.md). The poster license does not apply to the rest of the project.

The public datasets support the geographic layout. They do not provide surveyed track profiles, exact station depths, signals or transfer geometry. Train movement on the Manhattan map is simulated; the preview uses R62A stand-ins for other lines and does not model actual fleet assignments or timetables.

The separate R142 test oval is in [scenes/world.tscn](scenes/world.tscn). Open that scene and press **F6**.
