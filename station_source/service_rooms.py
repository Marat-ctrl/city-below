"""Game-only rooms behind the station's public-facing service doors."""

from math import pi


DOOR_HEIGHT = 2.12
DOOR_WIDTH = 1.03


def leaf(b, name, hinge, heading, swing, width, height=DOOR_HEIGHT, window=False):
    # The exporter maps Blender Z to Godot Y. The leaf starts on local +X.
    b.flush("Service room shell and fixtures")
    gap = .014
    span = width - 2 * gap
    center = width / 2
    if window:
        b.box("silver", center, 0, .550, span, .052, 1.056)
        b.box("silver", center, 0, height - .106, span, .052, .184)
        for x in (gap + .046, width - gap - .046):
            b.box("steel", x, 0, 1.513, .092, .052, .866)
        b.box("canopy", center, 0, 1.510, span - .184, .014, .860)
    else:
        b.box("silver" if b.sf else "ivory", center, 0, height / 2, span, .052, height - .028)
        b.box("rubber", center, -.028, .380, span * .70, .014, .442)
        for i in range(8):
            b.box("nickel", center, -.038, .224 + .044 * i, span * .65, .017, .016)
        b.box("burgundy", center, -.029, 1.654, .217, .008, .062)
    for side in (-1, 1):
        lock = width - .145
        b.box("nickel", lock, side * .029, 1.044, .048, .013, .209)
        b.rod("steel", (lock, side * .032, 1.041), (lock, side * .072, 1.041), .016, 8)
        b.rod("steel", (lock, side * .072, 1.041), (lock - .108, side * .072, 1.041), .015, 8)
    for height_at in (.252, 1.06, 1.89):
        b.rod("nickel", (.001, 0, height_at - .041), (.001, 0, height_at + .041), .013, 8)
    suffix = "P" if swing > 0 else "N"
    panel = b.flush(f"InteractiveDoor__{name}__{suffix}", warp=False)
    panel.location = b.world(*hinge)
    panel.rotation_euler.z = heading - b.axis(hinge[1])[2]


def _span(b, mat, x, first, last, bottom, top, thickness=.144):
    if last - first > .0001:
        b.strip(mat, x, first, last, (bottom + top) / 2, thickness, 1.2192, top - bottom)


def _facade(b, mat, x, first, last, z, roof, side, doors, windows=()):
    cursor = first
    openings = [(s, DOOR_WIDTH, None) for s, _ in doors]
    openings.extend((s, width, z + 1.095) for s, width in windows)
    for s, width, sill in sorted(openings):
        lo, hi = s - width / 2, s + width / 2
        _span(b, mat, x, cursor, lo, z, roof)
        cursor = hi
        if sill is None:
            _span(b, mat, x, lo, hi, z + DOOR_HEIGHT, roof)
            for lip in (-1, 1):
                b.box("nickel", x, s + lip * (width / 2 + .021), z + DOOR_HEIGHT / 2,
                      .169, .043, DOOR_HEIGHT)
            b.box("nickel", x, s, z + DOOR_HEIGHT + .026, .168, width + .086, .052)
        else:
            head = sill + 1.421
            _span(b, mat, x, lo, hi, z, sill)
            _span(b, mat, x, lo, hi, head, roof)
            b.box("glass", x, s, (sill + head) / 2, .039, width - .057, head - sill)
            for lip in (-1, 1):
                b.box("steel", x, s + lip * (width / 2 - .014), (sill + head) / 2,
                      .158, .041, head - sill + .05)
            for edge in (sill, head):
                b.box("steel", x, s, edge, .174, width + .037, .042)
    _span(b, mat, x, cursor, last, z, roof)
    for s, name in doors:
        leaf(b, name, (x, s - DOOR_WIDTH / 2, z), pi / 2, side, DOOR_WIDTH)


def _furnish(b, x, s, z):
    b.box("dark", x, s, z + .757, .425, 1.020, 1.48)
    b.box("wood", x, s, z + 1.515, .457, 1.047, .048)
    for dy in (-.214, .239):
        b.box("steel", x, s + dy, z + 1.605, .297, .273, .136)
    b.box("aluminium", x, s, z + 2.585, .146, .89, .045)
    b.box("lamp", x, s, z + 2.556, .101, .823, .018)


def south_operations(b, half_width, first, last, center, glazed):
    z, roof = b.level, b.level + 3.30
    section = "North" if glazed else "South"
    for s in (first, last):
        b.box("enamel", 0, s, (z + roof) / 2, half_width * 2, .15, roof - z)
    _span(b, "enamel", 0, first, last, z, roof, .14)
    b.strip("concrete", 0, first, last, roof + .068, half_width * 2, 1.2192, .136)
    for side in (-1, 1):
        wing = "East" if side > 0 else "West"
        doors = [(first + 2.38, f"SF_Ops_{section}_{wing}_A"),
                 (last - 3.10, f"SF_Ops_{section}_{wing}_B")]
        windows = [(center + (i - 2.5) * 1.193, 1.11) for i in range(6)] if glazed else ()
        _facade(b, "enamel", side * half_width, first, last, z, roof, side, doors, windows)
        _furnish(b, side * .37, center + 1.47, z)
    b.flush("Operations room interiors")


def rector_neck(b, x, back):
    z, roof = b.level, b.level + 3.001
    first, last = 75.63 - 5.678 / 2, 75.63 + 5.678 / 2
    for s in (first, 76.07, last):
        b.box("charcoal", (x + back) / 2, s, (z + roof) / 2, back - x, .144, roof - z)
    _span(b, "charcoal", back, first, last, z, roof)
    b.strip("concrete", (x + back) / 2, first, last, roof - .054, back - x, 1.2192, .108)
    doors = ((74.90, "RC_Neck_A"), (77.24, "RC_Neck_B"))
    _facade(b, "charcoal", x, first, last, z, roof, -1, doors)
    for s, _ in doors:
        _furnish(b, back - .37, s, z)
    b.flush("Rector utility room interiors")
