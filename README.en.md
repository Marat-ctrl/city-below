# City Below

**Alpha preview · A New York City subway simulator built in Godot**

Walk down from the street at Times Square, follow the signs, and step through the doors of a waiting train. City Below is about quiet rides and the places between them: street stairs, fare halls, narrow transfer corridors, and platforms.

[Download for macOS](https://github.com/Marat-ctrl/city-below/releases/download/v0.1.0-alpha.1/City-Below-macOS-v0.1.0-alpha.1.zip) · [Release notes](https://github.com/Marat-ctrl/city-below/releases/tag/v0.1.0-alpha.1) · [Русский](README.md)

![An R142 on the 2 at Times Square, in game](docs/screenshots/new-fleet/r142-line-2-times-square.jpg)

## Start here

- **Take a ride.** Press **F2**, select **Times Sq–42 St (1/2/3)** and board a stopped 2 through its open doors. This is the best-tested spot for boarding. **J** skips ahead to 30 seconds before a boardable train, when one is available.
- **Walk a transfer.** At Times Square, explore the fare halls and the pedestrian connections toward Port Authority, Bryant Park and 5 Av. Selected platform lifts work in the game. At 47–50 Sts–Rockefeller Ctr, the street links lead to the fare hall and B/D/F/M platforms.
- **Read the network.** **M** opens a map with exits, moving trains, audio controls and the fleet catalog. The minimap follows your heading. Times on station boards are simulated, not live MTA arrivals.
- **Drive a train from source.** Open `scenes/line_1_stations.tscn` in Godot, press **F6**, then **T**. The manual R62A scene runs between South Ferry and Rector Street.

## Download and controls

The [macOS release](https://github.com/Marat-ctrl/city-below/releases/tag/v0.1.0-alpha.1) contains a standalone app for macOS 13 or later. No Godot editor is required. The alpha is not Apple-notarized. See the release notes if macOS asks you to review the download. Windows and Linux binaries are not available in this release.

To run from source, open `project.godot` in **Godot 4.7.2**, wait for the import, and press **F5**. On a Mac with Godot installed, `Играть.command` launches the same city scene. The project is capped at 30 FPS.

| Key | Action |
| --- | --- |
| WASD, mouse, Shift, Space | Walk, look, run, jump |
| M, F2, Tab | Map, station picker, controls |
| J | Skip to just before a boardable train arrives |
| G | Toggle free flight |
| Esc / click | Release / capture mouse |

For a longer visual tour, open the [Russian homepage with 104 frames](README.md#станции-в-игре). Every thumbnail opens a full-size screenshot or render.

## From the street to the platform

| South Ferry | Rector Street |
| --- | --- |
| ![South Ferry island platform and train](docs/images/underground/ferry.jpg) | ![Rector Street mosaic and side platform](docs/images/underground/rector.jpg) |

| Rockefeller Center above ground | Rockefeller Center below ground |
| --- | --- |
| ![Rockefeller Center buildings in Godot](docs/screenshots/rockefeller/rock240.jpg) | ![Rockefeller Center station platform in Godot](docs/screenshots/rockefeller-station/timesRock7.jpg) |

## Rolling stock

| Model | Services | Blender exterior | Blender interior |
| --- | --- | --- | --- |
| **[R62A](docs/r62a.md)** | 1 · driving demo | [![R62A exterior](docs/images/r62a.png)](docs/images/r62a.png) | [![R62A interior](docs/images/r62a-interior.png)](docs/images/r62a-interior.png) |
| **[R142](docs/r142_asset.md)** | 2, 4, 5 | [![R142 exterior](docs/screenshots/new-fleet/r142-exterior.jpg)](docs/screenshots/new-fleet/r142-exterior.jpg) | [![R142 interior](docs/screenshots/new-fleet/r142-interior.jpg)](docs/screenshots/new-fleet/r142-interior.jpg) |
| **[R160B Siemens](docs/trains/r160b-siemens.md)** | E, F, FX, R | [![R160B Siemens exterior](docs/screenshots/new-fleet/r160-exterior.jpg)](docs/screenshots/new-fleet/r160-exterior.jpg) | [![R160B Siemens interior](docs/screenshots/new-fleet/r160-interior.jpg)](docs/screenshots/new-fleet/r160-interior.jpg) |
| **[R179](docs/trains/r179-bombardier.md)** | J/Z · eight cars | [![R179 exterior](docs/screenshots/r179/r179-exterior.jpg)](docs/screenshots/r179/r179-exterior.jpg) | [![R179 interior](docs/screenshots/r179/r179-saloon.jpg)](docs/screenshots/r179/r179-saloon.jpg) |
| **[R188](tools/blender/r188/README.md)** | 7/7X · eleven cars | [![R188 exterior](docs/screenshots/r188/r188-exterior.jpg)](docs/screenshots/r188/r188-exterior.jpg) | [![R188 interior](docs/screenshots/r188/r188-interior.jpg)](docs/screenshots/r188/r188-interior.jpg) |
| **[R211A](docs/handoff/2026-12-19-r211a.md)** | A, B, C, D, Rockaway Park Shuttle | [![R211A exterior](docs/screenshots/r211a-closed/exterior.jpg)](docs/screenshots/r211a-closed/exterior.jpg) | [![R211A interior](docs/screenshots/r211a-closed/closed-end.jpg)](docs/screenshots/r211a-closed/closed-end.jpg) |
| **[R211T](docs/handoff/2026-12-19-r211t.md)** | G · five cars | [![R211T exterior](docs/screenshots/r211t-realism/exterior.jpg)](docs/screenshots/r211t-realism/exterior.jpg) | [![R211T interior](docs/screenshots/r211t-realism/interior.jpg)](docs/screenshots/r211t-realism/interior.jpg) |

Some services still use placeholders. These are game assignments, not a live fleet roster. On the R211T, the continuous interior can be explored on the model stand; walking across moving gangways in the city scene is not yet available.

| Times Square transfer in game | Port Authority A/C/E in game |
| --- | --- |
| ![East transfer hallway](docs/screenshots/times-square/06-east-connector.jpg) | ![Port Authority platform](docs/screenshots/times-square/15-port-authority-ace-platform.jpg) |

[Full gallery](docs/screenshots/README.md) · [Rolling stock](docs/trains/live-fleet-integration.md) · [Times Square survey notes](docs/times-square-circulation.md) · [Roadmap](docs/roadmap.md) · [Known issues](docs/known-issues.md)

This is not a survey-grade recreation of the full MTA network. Entrance access, track geometry, boarding clearance and terminal reversals vary by station and line. Published MTA and NYC datasets inform the map; elevations and interior details are modeled where they could not be verified. No affiliation with the MTA. [Artwork credits](station_source/poster_originals/CREDITS.md).
