"""Finish details for the modern South Ferry Line 1 public areas."""

from itertools import pairwise
from math import ceil

import vertical_profile as levels


FLIGHTS = ((-45, -1, "plaza"), (-7, 1, "middle"), (39, 1, "battery"))
SIDES = (-1, 1)


def _vault_z(x):
    return 4.443 - .194 * (x / 1.51) ** 2


def _platform_crown(b):
    """Brushed panels and dark arched ribs between the first light coves."""
    b.layer("19 | South Ferry platform finishes")
    width = 1.51
    a, end = -b.half + 1.0, b.half - 1.0
    marks = [width * i / 3 for i in range(-3, 4)]
    bays = list(pairwise(marks))
    cuts = sorted(
        tuple(sorted((start + 1.0 * direction, start + direction * (levels.flight(key)[0] * .286 + .15))))
        for start, direction, key in FLIGHTS
    )
    runs = [(lo, hi) for lo, hi in zip([a, *(hi for _, hi in cuts)], [*(lo for lo, _ in cuts), end])]
    for lo, hi in runs:
        count = max(1, ceil((hi - lo) / 2.4384))
        span = (hi - lo) / count
        for k in range(count):
            s0, s1 = lo + k * span + .004, lo + (k + 1) * span - .004
            for x0, x1 in bays:
                b.face("aluminium", [
                    (x0, s0, _vault_z(x0)), (x0, s1, _vault_z(x0)),
                    (x1, s1, _vault_z(x1)), (x1, s0, _vault_z(x1)),
                ])
        for side in SIDES:
            b.strip("nickel", side * (width - .016), lo, hi,
                    _vault_z(width) + .130, .038, 2.4, .269)

    for i in range(-14, 15):
        s = i * 6.096 + 2.962
        if not any(lo + .28 < s < hi - .28 for lo, hi in runs):
            continue
        for x0, x1 in bays:
            lower0, lower1 = _vault_z(x0) - .047, _vault_z(x1) - .047
            upper0, upper1 = lower0 + .058, lower1 + .058
            a, end = s - .038, s + .038
            b.face("blackgreen", [(x0,a,lower0),(x0,end,lower0),(x1,end,lower1),(x1,a,lower1)])
            b.face("blackgreen", [(x0,a,lower0),(x1,a,lower1),(x1,a,upper1),(x0,a,upper0)])
            b.face("blackgreen", [(x1,end,lower1),(x0,end,lower0),(x0,end,upper0),(x1,end,upper1)])
    b.flush("South Ferry arched crown finishes")


def _platform_fixtures(b):
    z = b.level
    for i in range(-13, 14):
        s = i * 6.096
        if any(lo <= s <= hi for lo, hi in b.blocked):
            continue
        for side in SIDES:
            x = side * .408
            for hand in SIDES:
                b.box("steel", x, s + hand * .407, z + 1.79, .026, .035, 3.21)
            b.box("nickel", x, s + .144, z + .509, .018, .232, .253)
            b.box("silver", x + side * .013, s + .144, z + .509, .012, .211, .232)
            if i % 2 == 0:
                b.box("nickel", x + side * .040, s, z + 2.270, .105, .364, .071)
                lower, upper = x + side * .070, x + side * .175
                b.beam("aluminium", (lower,s,z + 2.307),(upper,s,z + 2.355),.031,.354)
                b.box("lamp", x + side * .101, s, z + 2.339, .067, .306, .023)
        if i in (-6, -3, 5):
            side = 1 if i != -3 else -1
            x = side * .438
            b.box("steel", x, s, z + 1.485, .083, .496, 1.072)
            b.box("black", x + side * .047, s, z + 1.492, .022, .447, 1.008)
            b.rect("diagram", x + side * .063, s, z + 1.450, .399, .807,
                   "E" if side > 0 else "W")
            b.box("blue", x + side * .062, s, z + 1.937, .013, .299, .031)

    # Flush service covers sit near the platform centre, away from the boarding edge.
    for x, s in ((.66,-33.42),(-.61,-10.45),(.86,24.76)):
        b.deck("gasket", x - .352, x + .352, s - .390, s + .390, z + .0014)
        b.deck("plinth", x - .336, x + .336, s - .374, s + .374, z + .0031)
        for offset in (-.254, .254):
            b.deck("nickel", x - .242, x + .242, s + offset - .004, s + offset + .004, z + .0044)
    b.flush("South Ferry pier fixtures and covers")


def _vending_machine(b, x, s, z):
    # Side-on against the tile wall, with the screen facing the open lobby.
    b.box("plinth", x, s, z + .065, .327, .607, .135)
    b.box("silver", x, s, z + .853, .310, .593, 1.562)
    b.box("steel", x, s, z + 1.654, .329, .613, .078)
    b.box("black", x - .172, s, z + 1.119, .047, .523, .944)
    b.box("teal", x - .197, s + .071, z + 1.346, .012, .297, .351)
    b.box("blue", x - .205, s + .071, z + 1.450, .009, .209, .037)
    for dy, m in ((-.145,"signal"),(-.090,"globe")):
        b.box(m, x - .203, s + dy, z + 1.140, .012, .025, .043)
    b.box("nickel", x - .198, s, z + .902, .021, .386, .124)
    b.box("black", x - .210, s, z + .902, .012, .285, .027)
    b.box("steel", x - .156, s, z + .465, .026, .423, .268)


def _landing_finishes(b):
    b.layer("20 | South Ferry landing finishes")
    for start, direction, key in FLIGHTS:
        anchor = start + direction * levels.flight(key)[0] * .286
        ceiling = (levels.BATTERY if key == "battery" else levels.PLAZA) - .34
        z = b.level + levels.LOWER_RISE[key]
        lo, hi = sorted((anchor + direction * .39, anchor + direction * 7.64))
        seams = [lo + i * (hi - lo) / 6 for i in range(7)]
        widths = [-2.31, -1.155, 0, 1.155, 2.31]
        panel_z = ceiling - .003
        for x in widths:
            b.face("nickel", [(x-.006,lo,panel_z),(x-.006,hi,panel_z),
                              (x+.006,hi,panel_z),(x+.006,lo,panel_z)])
        for s in seams[1:-1]:
            for a, end in pairwise(widths):
                b.face("nickel", [(a+.007,s-.007,panel_z),(a+.007,s+.007,panel_z),
                                  (end-.007,s+.007,panel_z),(end-.007,s-.007,panel_z)])
        for r in (2.30, 5.90):
            for x in (-.586, .586):
                s = anchor + direction * r
                b.box("aluminium", x, s, ceiling - .017, .757, .537, .041)
                b.box("lamp", x, s, ceiling - .041, .706, .483, .018)

        for side in SIDES:
            if key == "plaza":
                continue
            x = side * 3.329
            s = anchor + direction * 2.68
            b.box("steel", x, s, z + 1.588, .052, .908, 1.107)
            b.box("black", x - side * .030, s, z + 1.588, .018, .851, 1.053)
            b.rect("diagram", x - side * .042, s, z + 1.588, .802, 1.003,
                   "W" if side > 0 else "E")

        if key == "plaza":
            for r in (5.83, 6.61):
                _vending_machine(b, 3.182, anchor - r, z)
    b.flush("South Ferry landing ceiling grid and machines")


def build(b):
    if not b.sf:
        return
    _platform_crown(b)
    _platform_fixtures(b)
    _landing_finishes(b)
