# Flatbush Avenue–Brooklyn College turnback

The approaches to station 247 use the two existing passenger crossovers from
[MTA Track LRS](https://data.ny.gov/d/dyuj-5if7), not a lateral move at the
platform. The simulated 2 and 5 reverse on one shared berth. A following train
waits until the departing train's last car clears the turnout. This models one
public operating path, not every peak track assignment. No fleet substitution
is enabled by this work.

| DOS_Track_Network FID | NYCT track link | Horizontal length |
| --- | --- | ---: |
| 1374 | IRT-D-483B_483A_N359 | 33.22 m |
| 1375 | IRT-D-485A_485B_N359 | 33.32 m |

The raw diagonals sit north of the platform reference point. Both connect tracks
IRT-D-2 and IRT-D-3 in the public map. The [MTA bottleneck report](https://future.mta.info/next-twenty-years/bottleneck-report)
also describes the existing approach switches and identifies longer-term changes
as proposals, not existing infrastructure.

The archive contains horizontal locations only. Godot aligns each end to its
existing modeled running rail and takes the vertical profile from the adjacent
modeled rail. It does not import a surveyed grade or move the platform or rail
buffers. The exact public rail-stop limits and a survey-grade platform datum
remain separate from the game's current berth.

```sh
godot --headless --path . --script res://tests/network_multiple_turnouts.gd
godot --headless --path . --script res://tests/city_flatbush_turnback.gd
```
