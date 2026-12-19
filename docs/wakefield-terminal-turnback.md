# Wakefield–241 St turnback

Line 2 reverses on one platform berth. It arrives on W-3 and departs along the
public W-3 → W-M → W-2 route, with no side transfer during the stop. This is
one of the paths allowed by the layout, not a reconstruction of the entire
terminal's operating plan. No yard or non-passenger route is added.

The horizontal alignment uses [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7)
FIDs 1775, 1777 and 1776. The seven source points describe a 166.52 m route.
The middle retains published horizontal locations. Near the ends, the model
joins to its existing running rails; the larger join correction is 1.95 m.
Rail height follows the existing game approach, not a survey. The terminal
platform and modeled buffers are unchanged.

```sh
godot --headless --path . --script res://tests/city_wakefield_turnback.gd
```
