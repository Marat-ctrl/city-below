"""Public-facing Rector Street fittings. Coordinates are station-local metres."""

from architecture import TREAD
from vertical_profile import RECTOR

DIRECTIONS = (-1, 1)
HALL_HALF_WIDTH = 1.87
STREET_STAIR_WIDTH = 2.02
FLOOR_RISE = 21 * .172


def _halls(b):
    for side in DIRECTIONS:
        for direction in DIRECTIONS:
            x = side * (b.wall - 1.025)
            start = 66.42 if side > 0 and direction > 0 else 68.93 * direction
            vestibule = start + direction * 21 * TREAD
            street_stair = vestibule + direction * (6.1 if direction > 0 else 3.21)
            yield side, direction, x, vestibule, street_stair


def _floor_plate(b, material, x, s, height, width, length):
    b.face(material, [(x + dx * width / 2, s + ds * length / 2, height)
                      for dx, ds in ((-1, -1), (1, -1), (1, 1), (-1, 1))])


def _portal(b, x, stair, direction, plate, has_rear_sign=True):
    half = STREET_STAIR_WIDTH / 2
    z = RECTOR
    roof_edge = stair + direction * 1.17
    top_step = stair + direction * 22 * TREAD
    rear = roof_edge - direction * .116
    rail_end = top_step + direction * .16
    for side in DIRECTIONS:
        post = x + side * (half + .092)
        for s in (rear, rail_end):
            b.box("blackgreen", post, s, z + .191, .176, .175, .058)
            b.box("blackgreen", post, s, z + .228, .136, .137, .031)
            for dx in DIRECTIONS:
                b.box("iron", post + dx * .056, s + direction * .058,
                      z + .223, .016, .017, .013)
        for i in range(1, 40):
            if i % 10 == 0:
                continue
            s = rear + (rail_end - rear) * i / 40
            tip = (post, s, z + 1.174)
            corners = [(post + dx * .018, s + ds * .014, z + 1.11)
                       for dx, ds in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            for k, point in enumerate(corners):
                b.face("blackgreen", [point, corners[(k + 1) % 4], tip])
        b.rod("steel", (x + side * (half - .045), top_step, z + 1.02),
              (post - side * .023, rail_end - direction * .022, z + 1.02), .029, 8)
        b.rod("nickel", (post - side * .024, rail_end - direction * .022, z + 1.02),
              (post - side * .007, rail_end - direction * .022, z + 1.02), .058, 8)
        _floor_plate(b, "yellow", x + side * (half - .14),
                     top_step + direction * .078, z + .003, .226, .12)
        _floor_plate(b, "yellow", x + side * (half + .222),
                     rail_end + direction * .23, z + .003, .065, .54)
    if has_rear_sign:
        panel = rear + direction * .083
        b.box("blackgreen", x, panel, z + .675, 1.53, .048, .542)
        for side in DIRECTIONS:
            b.box("blackgreen", x + side * .56, rear + direction * .045, z + .862,
                  .077, .105, .062)
        b.box("black", x, panel + direction * .022, z + .676, 1.48, .016, .49)
        b.rect(plate, x, panel + direction * .032, z + .676, 1.42, .443,
               "N" if direction > 0 else "S")
    edge_mount = roof_edge - direction * .105
    b.box("iron", x, edge_mount, z - .353, 1.48, .207, .083)
    b.box("lamp", x, edge_mount + direction * .029, z - .399, 1.33, .125, .017)
    for side in DIRECTIONS:
        b.box("silver", x + side * .69, edge_mount, z - .395, .071, .156, .019)


def _street(b):
    b.layer("16 | Street")
    for side, direction, x, _, stair in _halls(b):
        plate = "southbound" if side < 0 else "greenwich"
        _portal(b, x, stair, direction, plate)
        if side > 0 and direction < 0:
            _portal(b, x + 3.74, stair, direction, plate)
    _portal(b, -9.32, 7.744 + 6.1, 1, "exitonly", has_rear_sign=False)
    b.flush("Rector portal castings and step lights")


def _pedestal_status(b, x, s, floor, direction, is_high):
    # The existing reader lies on the approach end of the pedestal.
    depth = .205 if is_high else .144
    height = .84 if is_high else .28
    centre = s + .133 * direction
    b.box("silver", x, centre, floor + 1.02 + height / 2, .204, depth, height)
    face = centre - direction * (depth / 2 + .004)
    b.box("gasket", x, face, floor + 1.052 + height * .48, .137, .015, height * .70)
    for fraction, material in ((.27, "red"), (.57, "globe"), (.77, "dark")):
        z = floor + 1.02 + fraction * height
        b.rod(material, (x, face - direction * .007, z),
              (x, face - direction * .012, z), .019, 8)
    if is_high:
        # Keep the return in the footprint of the pedestal.
        bend = ((.0, 1.843), (.0, 2.015), (.061, 2.111), (.165, 2.151),
                (.276, 2.151), (.374, 2.101), (.426, 2.017), (.426, 1.024))
        points = [(x, centre + ds * direction, floor + h) for ds, h in bend]
        for first, last in zip(points, points[1:]):
            b.rod("nickel", first, last, .035, 8)


def _ceiling_service(b, x, first, last, height):
    b.rod("nickel", (x, first, height), (x, last, height), .019, 8)
    for frac in (.12, .48, .84):
        s = first + frac * (last - first)
        b.box("steel", x, s, height + .014, .093, .045, .052)
    s = first + .25 * (last - first)
    b.box("silver", x, s, height - .009, .254, .26, .119)
    b.box("iron", x, s, height - .073, .208, .222, .014)
    for dx in DIRECTIONS:
        b.box("steel", x + dx * .079, s - .083, height - .082, .016, .016, .009)


def _vestibules(b):
    b.layer("15 | Fare halls and street entrances")
    floor = b.level + FLOOR_RISE
    for side, direction, x, vestibule, stair in _halls(b):
        for lane in DIRECTIONS:
            centre = x + lane * (.74 if direction > 0 else 1.01)
            _pedestal_status(b, centre, vestibule + direction * 3.76, floor,
                             direction, is_high=direction < 0)
        x_out = x + side * (HALL_HALF_WIDTH - .27)
        _ceiling_service(b, x_out, vestibule - direction * 2.6,
                         stair - direction * .165, RECTOR - .377)
        if side > 0 and direction < 0:
            _ceiling_service(b, x + 3.74 + HALL_HALF_WIDTH - .27, vestibule + direction * .18,
                             stair - direction * .28, RECTOR - .377)
    _ceiling_service(b, -10.87, 8.04, 13.42, RECTOR - .377)
    b.flush("Rector fare indicator towers and ceiling junctions")


def _speaker(b, x, s):
    b.box("silver", x, s, 4.085, .322, .281, .123)
    b.box("ivory", x, s, 4.015, .318, .274, .025)
    b.rod("gasket", (x, s, 4.005), (x, s, 3.997), .101, 12)
    for index in range(-3, 4):
        b.box("nickel", x + index * .022, s, 3.997,
              .006, .165 - .013 * abs(index), .004)
    b.rod("iron", (x - .15, s, 4.09), (x - .24, s, 4.09), .017, 8)


def _outlet(b, x, s, height, side):
    b.box("nickel", x - side * .016, s, height, .033, .095, .137)
    for h in (-.032, .032):
        b.box("gasket", x - side * .033, s, height + h, .007, .063, .042)
        for ds in (-.015, .015):
            b.box("black", x - side * .037, s + ds, height + h + .002, .004, .005, .020)


def _platforms(b):
    b.layer("14 | Platform ceiling and services")
    bay = 4.572
    for side in DIRECTIONS:
        column = side * (b.edge + 1.187)
        pipe = column - side * .296
        for index in range(-14, 15, 2):
            s = bay * index + .37
            b.rod("iron", (pipe, s - .031, b.level + 2.91),
                  (pipe, s + .031, b.level + 2.91), .068, 10)
            b.box("iron", pipe, s, b.level + 3.018, .046, .044, .136)
        for index in (-12, -8, -4, 0, 4, 8, 12):
            s = bay * index + .83 * side
            _speaker(b, column + side * .71, s)
        for index in (-13, -8, -2, 4, 10, 12):
            s = bay * index - 1.51 * side
            _outlet(b, side * b.wall, s, b.level + .487, side)
    b.flush("Rector platform speakers and conduit fittings")


def build(b):
    if b.sf:
        return
    _platforms(b)
    _vestibules(b)
    _street(b)
