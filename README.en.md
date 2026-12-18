# City Below

City Below is a Godot subway sandbox set in New York City. Drive an R62A between South Ferry and Rector St, or explore Manhattan on foot. It is an independent fan project, not affiliated with the MTA.

[![R62A at Rector Street](docs/images/manhattan/rector-minimap.jpg)](README.md#скриншоты)

[Русский](README.md) · [Current screenshots](README.md#скриншоты)

## Play

Open `project.godot` in **Godot 4.7.2**, wait for the assets to import, and press **F5**. On macOS, you can also run [Играть.command](Играть.command) from Finder. The source project runs at a 30 FPS cap. No Blender install is needed to play.

- **Line 1:** Drive between **South Ferry** and **Rector St**. Press **F2** to visit any of the line’s 38 stops on foot. Through service beyond the demo is not drivable.
- **Manhattan:** Press **F3** to switch modes. The preview has 153 station records across 121 station complexes, with explorable platforms, schematic transfers and public exits. Walk on terrain made from NYC elevation and street data, without modeled buildings.
- **Map:** Press **M** for the full map. The minimap follows you; colored diamonds are simulated trains, not live MTA positions.

| Mode | Controls |
| --- | --- |
| On foot | Click to capture the mouse; **WASD** to move, **Space** to jump, **Esc** to release. **E** interacts where prompted. |
| Line 1 cab | **T** takes the controls, **W/S** applies power or brakes, **E** operates doors at platforms, **V** switches view, **Tab** changes car, and **R** changes ends at the terminus. **F** lets you leave the cab when stopped. **Shift+M** toggles Line 1 sound. |
| Manhattan | **F2** searches stations; **Home** returns to the overview. **E** uses transfers, **X** lists public exits, and **T** starts a surface walk where indicated. **E/X** returns from the surface. |

## Sources and limits

- **Subway:** [MTA static GTFS](https://rrgtfsfeeds.s3.amazonaws.com/gtfs_subway.zip), [station inventory](https://data.ny.gov/d/39hk-dx4f), and [station complexes](https://data.ny.gov/d/4ta5-wz5s). See [Manhattan sources and coverage](docs/manhattan-preview.md), [station references](docs/manhattan-station-evidence.md), and [Line 1](docs/full-line-1.md).
- **Surface:** [NYS GIS NYC 2017 elevation](https://elevation.its.ny.gov/arcgis/rest/services/NYC_TopoBathymetric_2017_1_meter/ImageServer), [NYC DCP borough boundaries](https://data.cityofnewyork.us/d/gthc-hcne), and [NYC OTI Street Centerline](https://data.cityofnewyork.us/d/inkn-q76z). See [terrain and hydrography credits](docs/manhattan-terrain.md).
- **Art:** [R62A model notes](train_source/README.md) and [MTA Courtesy Counts poster credits (CC BY 2.0)](station_source/poster_originals/CREDITS.md). The poster license does not apply to the rest of the project.

The public datasets support the geographic layout. They do not provide surveyed track profiles, exact station depths, signals or transfer geometry. Train movement on the Manhattan map is simulated; the preview uses R62A stand-ins for other lines and does not model actual fleet assignments or timetables.

The separate R142 test oval is in [scenes/world.tscn](scenes/world.tscn). Open that scene and press **F6**.
