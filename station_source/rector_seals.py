"""Close daylight seams between Rector's platform crown and stair halls."""

from architecture import TREAD

CROWN_UNDERSIDE = 4.14
STREET_ROOF = 8.44
HALF_ROOM = 1.87


def _masonry(b, x, s, width, depth, bottom, top):
    b.box("concrete", x, s, (bottom + top) / 2, width, depth, top - bottom)


def _hall(b, x, lower_start, direction, twin=0):
    d = direction
    top = b.level + 21 * .172
    lower_end = lower_start + d * 21 * TREAD
    back = lower_end - d * (0 if twin < 0 else 4.88)
    far = lower_end + d * ((6.1 if d > 0 else 3.21) + 22 * TREAD)
    bottom = CROWN_UNDERSIDE - .012
    # The back face is before the crown aperture. This spandrel leaves the
    # same clearance as the surrounding platform soffit, not a new bulkhead.
    _masonry(b, x, back - d * .074, 2 * HALF_ROOM + .35, .188, bottom, top + .018)
    _masonry(b, x, far + d * .082, 2 * HALF_ROOM + .35, .184, bottom, top + .018)
    for side in (-1, 1):
        if side == twin:
            continue  # Keep the passage to the second south uptown stair.
        xx = x + side * (HALF_ROOM + .094)
        _masonry(b, xx, (back + far) / 2, .175, abs(far - back) + .16, bottom, top + .018)
        # The backing overlaps the tiled corner without narrowing the passage.
        for s in (back - .034 * d, far + .034 * d):
            _masonry(b, xx, s, .16, .142, top - .025, STREET_ROOF - .016)


def _middle(b):
    x = -b.wall + .831
    bottom = CROWN_UNDERSIDE - .012
    top = 4.466
    for side in (-1, 1):
        s = 9.144 + side * 6.08
        _masonry(b, x, s, 2.54, .183, bottom, top)
        # The end cap and the short west return do not meet at the corner.
        _masonry(b, -7.326, s, .061, .16, top - .04, STREET_ROOF - .016)
    _masonry(b, -5.19, 9.144, .156, 12.26, bottom, top)
    for s in (5.444, 12.844):
        _masonry(b, -7.39, s, .134, 4.62, bottom, top)
    # The gap in the west return remains open to the central street landing.


def build(b):
    if b.sf:
        return
    b.layer("15 | Stairwell crown continuity")
    for side in (-1, 1):
        x = side * (b.wall - 1.025)
        _hall(b, x, 66.42 if side > 0 else 68.93, 1)
        twin = 1 if side > 0 else 0
        _hall(b, x, -68.93, -1, twin)
        if twin:
            _hall(b, x + 3.74, -68.93, -1, -1)
    _middle(b)
    b.flush("Rector stair soffits and corner backing")
