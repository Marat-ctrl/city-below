# Central Times Square landmarks

Two exterior-only shells stand on either side of W 42 St. Source footprints are the [NYC Office of Technology and Innovation BUILDING polygons](https://data.cityofnewyork.us/d/5zhs-2jue), read by BIN from the public record. The outline at grade uses the published coordinates. Setbacks, glass bays, and larger façade details follow public views but are not surveyed construction plans.

| Building | Public sources and model height |
| --- | --- |
| One Times Square, BIN `1022581`, 1475 Broadway | 110.6 m architectural height, from [CTBUH](https://www.skyscrapercenter.com/building/building/15984) and the [Cast Connex project record](https://www.castconnex.com/projects/one-times-square). The OTI roof field is 337 ft and dates to before the recladding; it is retained separately in metadata. [S9 Architecture](https://s9architecture.com/one-times-square/) supplies views of the dark glazed wedge and narrower rear tower. The north skywalk's 55 ft projection is documented by [DeSimone](https://www.desimone.com/projects/one-times-square-redevelopment). The modeled 139 ft mast and 12.5 ft sphere follow the [official Ball fact sheet](https://timessquareball.net/times-square-ball-facts/); the ball's resting height in the model is illustrative. |
| Times Square Tower, BIN `1086069`, 7 Times Square | 221.3 m architectural top from [CTBUH](https://www.skyscrapercenter.com/new-york-city/times-square-tower/1226); the OTI roof field is 687.61 ft (209.6 m). The [owner's exterior photograph](https://www.bxp.com/properties/7-times-square) shows the rising blue-glass crown and exposed diagonal pattern. The slope and panel placement are approximate. |

The landmark roots expose the projected `footprint_xz`, source and height metadata. Street level uses the game's terrain profile. There are no building interiors, collision bodies, extra lights, or replicated advertisements. The window grid shades a few continuous façade surfaces; the skywalk trim, blank media boxes, and diagonal mullions use shared mesh batches.

One Times Square has raised dark aluminum storefront mullions and transoms on Broadway and around the short plaza corner. The [fin supplier](https://www.gobamco.com/news/one-times-square/) describes the custom aluminum extrusions, and [DeSimone's street photographs](https://www.desimone.com/projects/one-times-square-redevelopment) show their dark finish and the glazing rhythm. Bay dimensions are modeled, not surveyed. No doors, signs, or advertisements were added.

Run `godot --headless --path . --script res://tests/times_square_landmark_central.gd` for the coordinate and mesh smoke test.
