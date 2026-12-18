# Newkirk Plaza public access

Newkirk Plaza (D31) has four Brighton tracks and two island platforms. One station house spans the public plaza above the open cut. Its lobby leads down to both islands. This is one house with two street thresholds, not two independent subway entrances with duplicate roofs.

The [MTA entrance and exit dataset](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja) reports both records as bidirectional `Station House` points. City Below projects their WGS84 latitude and longitude without moving either entrance.

| MTA row | Latitude | Longitude |
| --- | ---: | ---: |
| `row-cdye.6pqy~9itm` | 40.6350503 | -73.9627394 |
| `row-yyiv~uu7f_mysk` | 40.6350403 | -73.9628408 |

[Brooklyn Community Board 14's Newkirk Plaza file](https://cb14brooklyn.com/wp-content/uploads/2024/03/2024-Supporting-Docs-Newkirk-Letter.pdf#page=85) includes an agreement describing the public plaza at grade over the subway's open cut. The [NYC budget description](https://www.nyc.gov/assets/omb/downloads/pdf/cbrboro4-22.pdf#page=539) identifies the plaza as a deck above the station. [Brighton Line station photographs and notes](https://www.nycsubway.org/wiki/BMT_Brighton_Line#Newkirk_Plaza) confirm the islands, cottage-like house and east-wall plaque. The [2020 Assembly district newsletter](https://assembly.ny.gov/member_files/042/covid/pdfs/20200813.pdf#page=11) shows the modern doorway, station sign, and fare-control frontage. [2013 street photographs](https://forgotten-ny.com/2013/03/newkirk-plaza-midwood-park/) show the renovated roof, skylights, plaza railings and lamps.

The door points and public circulation are source-based. Roof dimensions, platform stair treads, landing elevations and detailed interior positions are game measurements, not a survey. The concourse and stair rails clear the existing running lanes. The build does not include shops, staff access, a lift or an added transfer.

Run `godot --headless --path . --fixed-fps 60 --script tests/city_newkirk_headhouse.gd` to walk in through each threshold, reach both islands, and walk out through the opposite threshold without a map jump.
