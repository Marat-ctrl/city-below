# Court Sq to 21 St on the G

The live train still uses the previous G stock and no terminal movement was
added. This patch fits the two passenger running tracks and replaces the
generic side platforms at 21 St with one curved island.

The [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7) provides horizontal
coordinates for the two main roads (1119 and 1125). At 21 St the pair is
about 9.26 m apart. [Harrison Leong's platform photo](https://commons.wikimedia.org/wiki/File:21_St_-_Platform.jpg)
shows both tracks beside the same island. The game places the coping 1.604 m
from each rail center; it does not treat the photo, curb, mezzanine, grade,
or street passages as engineering measurements. The established G24 modeled
frame remains in place. The centerline registration correction tapers out
before reaching the Court approach.

The approach archive carries 164 public horizontal cross sections. Runtime
uses their midpoints and half-widths through the published G22 approach
footprint, then agrees with the same curved G24 section used by the platform
floor, collision, and passenger coordinates. Its vertical profile is a smooth
interpolation between the existing modeled dock elevations. That estimated
grade is separate from LRS. Three existing public entrance pins are unchanged;
the curved model gives the street builder the same modeled upper landing
whether or not the island is already streamed in.

The small 1129 archive is **diagnostic only**. Previously its endpoints were
within the game's fitting cap while essentially coinciding with the wrong
main road in the middle. It now has a clear horizontal footprint relative to
the fitted running pair. Any future movement still needs visible rail,
stationary pose and same-train verification, physical reservation, and a
full route run. NYCT describes a [same-platform reversal at Court Sq](https://www.nysenate.gov/sites/default/files/G%20Line%20Review%20Final%207.10.13_0.pdf#page=20),
distinct from the [out-of-service relay after the southbound Church Av call](https://www.nysenate.gov/sites/default/files/G%20Line%20Review%20Final%207.10.13_0.pdf#page=5).
Neither operation is assigned by this patch.

The five-car R211T static G24 stop clears all doors in direction -1. In
direction +1 car 5 still touches the modeled deck; leave that direction and
the full replacement inactive. This is separate from R62A shell clearance
and the demonstrated public walking access.

Verification:

```sh
godot --headless --path . --single-threaded-scene --fixed-fps 60 \
  -s res://tests/city_court_square_g_approach.gd
godot --headless --path . --single-threaded-scene --fixed-fps 60 \
  -s res://tests/city_twenty_first_g_access.gd
```

Source extraction is in `station_source/court_square_g_approach.py`. The
three JSON files contain coordinates measured from the public track record,
not station depths. The extractor also demonstrates the overlap of the old
model. Run the independent game-vs-source planar audit before proposing a
turnout binding. On the current exported lanes, 512 of its 513 distinct-road
samples meet the 3.100 m margin; the remaining sample is at 3.084 m. This
conservative preflight remains a blocker for the dormant movement, not a
failure of the two running rails in the passenger-service checks above.

## 21 St gameplay coping

The MTA centerlines and station datum stay fixed. On the island's +X face only, the outer 0.80 m of the modeled slab takes a smooth retreat of up to 46 mm. The affected strip is between station-local +34 and +46 m from the berth. The center of the island, opposite edge, and station-to-street connection coordinates stay fixed. The same transform moves the physical slab, tactile edge, and boarding geometry. The [public track archive](https://data.ny.gov/d/dyuj-5if7) does not give the as-built coping position; this is a gameplay allowance, not a measured platform width.

The allowance addresses the moving mid-car R211T shell contact on the +1 road. It does not change train scale, train motion, the stopping point, the Court Sq movement guard, or the fleet assignments. Run `tests/city_twenty_first_g_coping.gd` for the low-body sweep at 0.25 m intervals and static door report, and `tests/city_twenty_first_g_access.gd` for the three existing public entrances and the physical access walk.

Native checks found zero R62A or R211T moving shell contacts on either road after the change (897 samples per road and stock). Both legacy calls retain 30/30 door bays. R211T retains 20/20 usable door apertures on the −1 berth and 18/20 on the +1 berth. The same two car-5 doorway centers on +1 were blocked before and remain below the existing 25 mm crossing gap after the change. The change removes the hard shell contact; it does not mark those doors usable or remove the warning.
