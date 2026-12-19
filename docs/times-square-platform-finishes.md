# Times Square public platform finishes

The finish kit covers the five operating subway platform families in complex 611. It reads the station shell's existing wall spans and column locations. It does not set platform dimensions, track coordinates, passenger routes, fare gates or exits.

| Stop | Visible finish | Reference |
| --- | --- | --- |
| `127`, 1/2/3 | Green steel and the existing cross-shaped `T` faience plaques. Gray floor and slightly warm lamp tint. | [NPS nomination, §7 pp. 3–4](https://s3.amazonaws.com/NARAprodstorage/lz/electronic-records/rg-079/NPS_NY/04001016.pdf#page=6); [southbound platform, Pacific Coast Highway](https://commons.wikimedia.org/wiki/File:Times_Square-42nd_Street_(Broadway-Seventh_Avenue_Line).jpg). |
| `R16`, N/Q/R/W | Blue-gray columns with cream upper paint, square gray floor tile, white trackside tile, a red and white warning stripe and blue `42` plaques. NPS records five-foot steel bays, a plaque every 15 feet and a plain southern platform extension; the in-game transition is approximate. | [NPS nomination, §7 p. 4](https://s3.amazonaws.com/NARAprodstorage/lz/electronic-records/rg-079/NPS_NY/04001016.pdf#page=6); [uptown platform, Tdorante10](https://commons.wikimedia.org/wiki/File:Times_Sq-42nd_St_td_37_-_BMT_Broadway.jpg); [trackside wall, Kidfly182](https://commons.wikimedia.org/wiki/File:42nd_Street_Times_Square_Station.jpg). |
| `725`, 7/7X | Green riveted column trim, satin gray square tiles with narrow joints, white trackside tile and `TS` plaques at the documented 15-foot spacing. | [NPS nomination, §7 pp. 4–5](https://s3.amazonaws.com/NARAprodstorage/lz/electronic-records/rg-079/NPS_NY/04001016.pdf#page=6); [Flushing island platform, Harrison Leong](https://commons.wikimedia.org/wiki/File:Times_Square_-_42nd_Street_-_Flushing_Line_Platform.jpg). |
| `902`, 42 St Shuttle | Current post-rebuild finish: dark steel, slate square floor tile, cool linear fixtures and a red and white trackside warning stripe. | [MTA Capital Program Committee, p. 5](https://www.mta.info/document/85841#page=5); [MTAPhotos, 2021 opening](https://www.flickr.com/photos/61135621@N03/51443955809/); [platform, D. Benjamin Miller, December 2023](https://commons.wikimedia.org/wiki/File:Shuttle_platform,_Times_Square-42nd_St.,_December_30,_2023.jpg). |
| `A27`, A/C/E | Blue steel, light floor tile and dark purple IND band with near-black edging. The modern station sign identifies Port Authority Bus Terminal; no historic name tablet is added. | [Public platform sign and finishes, Kidfly182](https://commons.wikimedia.org/wiki/File:42nd_Street_Port_Authority_Bus_Terminal_Station.jpg); [42nd Street platform photo archive and accompanying notes](https://www.nycsubway.org/wiki/IND_8th_Avenue_Line#42nd_Street-Port_Authority_Bus_Terminal). |

No reference photos or contemporary public art are included as game textures. Plaque forms, tile scale and paint colors are modeled approximations. Column signs identify the stop without arrows; use the game's signed public passage mouths for directions, not a generic platform sign. The wall ribbons and plate backings share station mesh batches, while the labels and smaller detail cells have distance limits. The fixture pool, shadow budget and collision shapes are unchanged by this module.

### Platform steel at eye level

The 1/2/3 and N/Q/R/W island columns now show the recessed web between the painted flanges instead of solid rectangular posts. The green 1/2/3 columns have paired rivet rows on their upper splice plates, visible in the [MTA platform photograph, October 2021](https://commons.wikimedia.org/wiki/File:MTA_Leadership_and_Members_of_%22Mask_Force%22_Hand_out_Thousands_of_Pink_Masks_in_Honor_of_Breast_Cancer_Awareness_Month_(51606490372).jpg) and in [D. Benjamin Miller's 2022 photograph of an arriving 3](https://commons.wikimedia.org/wiki/File:3_train_arrives_at_42nd_St-Times_Square,_December_23,_2022.jpg). The Broadway columns keep their cream-over-blue finish. The black station plates face along the platforms, as seen in the [1/2/3 platform photograph](https://commons.wikimedia.org/wiki/File:Times_Square-42nd_Street_(Broadway-Seventh_Avenue_Line).jpg) and [N/Q/R/W platform photograph](https://commons.wikimedia.org/wiki/File:Times_Sq-42nd_St_td_37_-_BMT_Broadway.jpg). Section and splice dimensions are modeled, not surveyed. The column colliders, rails, approach paths and lamps are unchanged.

Run the two-shell regression with `godot --headless --path . --script res://tests/city_times_square_eye_level.gd`.

Run the in-game smoke test with `godot --headless --path . --script res://tests/city_times_square_station_finishes.gd`.

## Bryant Park and the Shuttle roof

| Stop | Visible finish | Reference |
| --- | --- | --- |
| `D16`, B/D/F/M | Reddish-orange columns, cream tile with a black-bordered orange band, and black `42 St / Bryant Park` column signs. | [Southbound platform, IliketrainsR211T, August 2026](https://commons.wikimedia.org/wiki/File:42nd_Street_-_Bryant_Park_Southbound_IND_6th_Avenue_Line_Platform,_August_2026.jpg); [IND platform archive](https://www.nycsubway.org/wiki/IND_6th_Avenue_Line#42nd_Street-Bryant_Park). |
| `724`, 5 Av | Oxblood columns, a slate stripe in the square platform tiles, track-wall braces and `5` plaques in a brown-and-gold band. The plaque spacing is a model repeat, not a measured survey. | [2025 platform view, Tdorante10](https://commons.wikimedia.org/wiki/File:5_Av%E2%80%93Bryant_Pk_IRT_td_(2025-03-13)_01_-_Platform_Barrier.jpg); [track-wall photo, 2014](https://commons.wikimedia.org/wiki/File:R188_Subway_Car,_7898,_7,_September_5th,_2014.jpg); [2018 track-wall and plaque photos, Kevin Walsh](https://forgotten-ny.com/2018/10/5th-avenue-irt-station/). |
| `902`, 42 St Shuttle | Dark steel runs beneath a low flat soffit, with short fixture hangers and braces at the center-column heads. This replaces the generic vaulted ceiling in the public platform view. | [Post-rebuild platform, D. Benjamin Miller](https://commons.wikimedia.org/wiki/File:Shuttle_platform,_Times_Square-42nd_St.,_December_30,_2023.jpg); [2021 opening platform photo, MTA](https://www.flickr.com/photos/61135621@N03/51443955809/). |

These are finishes on the existing play space. They do not model artwork, platform barriers, work zones or new passage geometry.


## Bryant Park transfer signs

The north stair signs on both Bryant Park islands and the paid mouth above them say "To Times Sq." Two rows list the Shuttle and onward 1/2/3, A/C/E and N/Q/R/W trains. The east gallery keeps its separate 5 Av signs for the 7, and the street mouth still says "Exit." The west sign advertises onward walking connections, not direct platform access to every listed train.

[The MTA environmental assessment, p. 8](https://www.mta.info/document/110781#page=8) records the free connections across the combined complex. [MTA's project overview, p. 2](https://www.mta.info/document/163616#page=2) identifies the existing Times Square Shuttle Passageway 011, and [the architect's project page](https://ddp-ny.com/projects/42nd-street-connector/) documents the connector and its stair access from the Sixth Avenue platforms. The game sign copy, grouping and placement are modeled guidance, not a replica of the photographed signs. No portal, collision or train path changed.

## Port Authority downtown stair

The downtown stair head in the paid 42 St–Port Authority mezzanine has the black down-arrow board for Downtown & Brooklyn (A/C/E), dark rail pickets and light handrail caps visible in [4300streetcar's January 2025 photo](https://commons.wikimedia.org/wiki/File:Stairs_to_downtown_A_C_E_platform_at_42nd_Street_Port_Authority_Bus_Terminal.jpg). The finish follows the existing modeled stair on the southbound island. The mezzanine layout, sign size and handrail spacing are not measurements. No photo, artwork, fare equipment or storefront was added; the stair and its collision are unchanged.

## Port Authority and Broadway mezzanine ceilings

At Port Authority and the Broadway line's Times Square station, the existing raised stair openings now keep their lower soffit between the flights. A cream-painted lining closes the space seen above the deck, in the character of the photographed Port Authority mezzanine. The enclosure follows the game's existing volumes; it is not a survey of either mezzanine. The stair slopes, walkable area, collision and rail paths are unchanged.
