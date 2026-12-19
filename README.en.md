# City Below

An independent New York City subway simulator in Godot. Take the controls of an R62A on line 1, or walk downstairs, wait on the platform and board as a passenger. The focus is on trains, stations and unhurried rides.

[Русский](README.md) · [Quick start](#quick-start) · [Screenshots](#screenshots) · [Roadmap](docs/roadmap.md)

Use `main` for the standard build. The screenshots and new inspection scenes below are from the [development build](https://github.com/Marat-ctrl/city-below/tree/fleet-r142-r160), which must be opened separately. These trains and the new catalog are not in `main`.

![A line 1 train at Times Square, with the minimap and arrival board](https://raw.githubusercontent.com/Marat-ctrl/city-below/509381fb8239cdbdf7b6d145479630838e732fb0/docs/screenshots/times-square/02-irt-with-train.jpg)

## Quick start

1. Open `project.godot` in **Godot 4.7.2**, let it import and press **F5** for the city. On macOS, [Играть.command](Играть.command) opens it in a separate 1920 × 1080 window.
2. Open `scenes/line_1_stations.tscn` and press **F6** for the **South Ferry ↔ Rector Street** driving demo. Press **T** to take the controls.
3. You do not need Blender to run the game. The project is capped at **30 FPS**.

Trains run on a simulated schedule. Board through the open doors of a stopped train and step out at another platform. **M** opens the map, **F2** finds a station, **Tab** shows controls and **J** advances time to 30 seconds before a boardable arrival. The minimap follows your heading. The full map shows waypoints and separately offers fast travel to verified exit landings.

## Rolling stock

In the development build, **M → Составы** opens the fleet catalog. Its cards separate real NYC route examples from in-game availability. On `fleet-r142-r160`, the ten-car R142 now runs on line 2. Other lines still use the previous stock; the R160B and R211 are available in the inspection scenes below. [Find the R142 in-game](https://github.com/Marat-ctrl/city-below/blob/fleet-r142-r160/docs/trains/live-fleet-integration.md).

Open an inspection scene and press **F6**. **E** opens the side doors and **Tab** switches to walking.

| Model | Scene | Detail |
| --- | --- | --- |
| R142 | `scenes/r142_inspection.tscn` | Three doorways per side, the shorter numbered-line body and its own interior. |
| R160B (Siemens) | `scenes/r160_inspection.tscn` | Four doorways per side, the wider body and a separate lettered-line interior. |
| R211A | `scenes/r211_preview.tscn` | Welded body with closed inter-car doors. |
| R211T | `scenes/r211t_preview.tscn` | Walk through all five cars within one unit. |

[Fleet catalog and sources](https://github.com/Marat-ctrl/city-below/blob/509381fb8239cdbdf7b6d145479630838e732fb0/docs/fleet_catalog.md) · [R142 and R160 development report](https://github.com/Marat-ctrl/city-below/blob/509381fb8239cdbdf7b6d145479630838e732fb0/docs/handoff/2026-12-19-r142-r160.md) · [R211 models and test notes](https://github.com/Marat-ctrl/city-below/blob/509381fb8239cdbdf7b6d145479630838e732fb0/docs/handoff/2026-12-19-fleet.md)

## Screenshots

Station shots were captured in Godot. The train images show the inspection models, not active assignments on the simulated network.

| Times Square–Bryant Park passage | Fleet catalog |
| --- | --- |
| ![The Bryant Park connector](https://raw.githubusercontent.com/Marat-ctrl/city-below/509381fb8239cdbdf7b6d145479630838e732fb0/docs/screenshots/times-square/06-east-connector.jpg) | ![The fleet catalog in the map menu](https://raw.githubusercontent.com/Marat-ctrl/city-below/509381fb8239cdbdf7b6d145479630838e732fb0/docs/screenshots/fleet/fleet-1920.jpg) |
| **R142** | **R160B (Siemens)** |
| ![Rebuilt R142 model](https://raw.githubusercontent.com/Marat-ctrl/city-below/509381fb8239cdbdf7b6d145479630838e732fb0/docs/screenshots/new-fleet/r142-cab.jpg) | ![Rebuilt R160 model](https://raw.githubusercontent.com/Marat-ctrl/city-below/509381fb8239cdbdf7b6d145479630838e732fb0/docs/screenshots/new-fleet/r160-cab.jpg) |

[Times Square walkthrough, sources and screenshots](https://github.com/Marat-ctrl/city-below/blob/509381fb8239cdbdf7b6d145479630838e732fb0/docs/handoff/2026-12-19-times-square.md) · [Original line 1 demo](docs/full-line-1.md)

## Data and limitations

The map uses [MTA data](https://www.mta.info/developers/terms-and-conditions), [public entrance records](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja), the [NYC street grid](https://data.cityofnewyork.us/d/inkn-q76z) and [city elevation data](docs/manhattan-terrain.md). It covers all five boroughs and the separate Staten Island Railway. Map markers do not mean every station entrance or transfer can be walked. Many stations, grades and track layouts are still schematic. The train positions and arrivals are simulated, not live MTA information.

Not affiliated with the MTA. [Poster and material credits](station_source/poster_originals/CREDITS.md).
