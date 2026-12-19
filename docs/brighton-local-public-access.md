# Beverley and Cortelyou public access

Beverley Road (D29) and Cortelyou Road (D30) are Q stops on the Brighton open cut. Two outer side platforms flank four tracks; the inner B express tracks pass the stations. Each street-level station house is on the south side of its road, near the north end of the platforms.

The [MTA entrances and exits dataset](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja) supplies one bidirectional `Station House` point per station:

| Station | MTA row | Latitude | Longitude |
| --- | --- | ---: | ---: |
| Beverley Road | `row-qscj.yahi-zvz9` | 40.644272 | -73.964528 |
| Cortelyou Road | `row-3e35.avf3~66ye` | 40.641314 | -73.963996 |

That point anchors one house, not two map entrances. The paired front apertures lead to a public fare hall. The hall crosses above the running tracks into two side stair systems, one per platform. Each side has an upper stair and two opposing lower flights. [Beverley Road visitor photographs](https://www.subwaynut.com/bmt/beverleyq/index.php) and [Cortelyou Road visitor photographs](https://www.subwaynut.com/bmt/cortelyouq/index.php) show the pair of steel flights and their common upper landings. The [Brighton Line guide](https://www.nycsubway.org/wiki/BMT_Brighton_Line#Beverley_Road) confirms the over-track mezzanines. The [National Register record](https://npgallery.nps.gov/AssetDetail/NRIS/04001024) identifies Beverley's Mission Revival station house. [Suzanne Spellen's Beverley photographs](https://www.brownstoner.com/architecture/building-of-the-day-1512-beverley-road/) and [Harrison Leong's Cortelyou photograph](https://commons.wikimedia.org/wiki/File:Cortelyou_Road_-_Brighton_Line_Stationhouse.jpg) inform the roof and facade.

The game uses the projected public pin exactly. The door openings, stair sizes, window dimensions and surface finishes are not survey measurements. The real `Garden Stops` art is not reproduced. No doors to the separate nonpublic building, additional street entrances or elevators were added. Track geometry and service patterns are unchanged.

Run `godot --headless --path . --fixed-fps 60 --script tests/city_brighton_local_headhouses.gd` to enter a real doorway, descend both branches of each side stair, reach both platform floors, and leave through the other doorway. The test does not call a teleport helper.
