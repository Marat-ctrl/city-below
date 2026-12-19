"""Waist-high subway turnstile and staffed booth meshes, in station-local metres."""

import service_rooms


def _case(b, mat, x, s, z, width, length, low, high, corner):
    """Bevel the four vertical corners without stacking intersecting boxes."""
    a, r = width / 2, length / 2
    outline = (
        (-a + corner, -r), (a - corner, -r), (a, -r + corner),
        (a, r - corner), (a - corner, r), (-a + corner, r),
        (-a, r - corner), (-a, -r + corner),
    )
    bottom = [(x + i, s + j, z + low) for i, j in outline]
    top = [(i, j, z + high) for i, j, _ in bottom]
    b.face(mat, bottom[::-1])
    b.face(mat, top)
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        b.face(mat, [bottom[i], bottom[j], top[j], top[i]])


def turnstile(b, x, s, z, d, arms=True):
    """Add a pedestal; a signed arms value selects which lane the tripod faces."""
    _case(b, "nickel", x, s, z, .303, 1.426, 0, .054, .019)
    _case(b, "silver", x, s, z, .275, 1.398, .043, .949, .026)
    _case(b, "gasket", x, s, z, .283, 1.409, .938, .970, .026)
    _case(b, "steel", x, s, z, .298, 1.422, .961, 1.028, .027)

    for hand in (-1, 1):
        # End-cap direction indicators and the flush service panel fasteners.
        yy = s + hand * .702
        b.box("black", x, yy, z + .832, .145, .042, .106)
        b.box("globe" if hand == -d else "red", x, yy + hand * .023, z + .832, .060, .006, .028)
        for px in (-.091, .091):
            b.rod("nickel", (x + px, yy - hand * .011, z + .405),
                  (x + px, yy + hand * .006, z + .405), .006, 6)
        b.box("nickel", x, s + hand * .312, z + 1.028, .079, .107, .009)

    # The tap reader is raised above the brushed steel lid on the approach side.
    tap = s - d * .496
    _case(b, "black", x, tap, z, .214, .260, 1.021, 1.096, .023)
    b.box("teal", x, tap, z + 1.096, .162, .171, .008)
    b.box("blue", x, tap - d * .051, z + 1.101, .123, .010, .004)
    b.box("black", x, tap + d * .010, z + 1.101, .100, .065, .004)
    for i in (-1, 1):
        b.box("ivory", x, tap + d * (.011 + i * .018), z + 1.104, .050, .004, .005)
        b.box("ivory", x + i * .028, tap + d * .011, z + 1.104, .004, .035, .005)
    b.box("lamp", x, tap + d * .064, z + 1.102, .066, .009, .006)

    if not arms:
        return
    side = 1 if arms > 0 else -1
    bearing = (x + side * .132, s, z + .778)
    pivot = (x + side * .206, s, z + .752)
    b.rod("nickel", bearing, pivot, .094, 12)
    for dx, dy, dz in ((.789, 0, .752), (.391, -.352, .322), (.391, .352, .322)):
        tip = (x + side * dx, s + dy, z + dz)
        joint = tuple(p + .12 * (q - p) for p, q in zip(pivot, tip))
        b.rod("steel", pivot, joint, .037, 10)
        start = tuple(p + .045 * (q - p) for p, q in zip(pivot, tip))
        b.rod("running", start, tip, .024, 10)


def booth(b, x, s, z, d, poster):
    """Add a stainless-steel service booth and its public-facing notice."""
    b.box("plinth", x, s, z + .012, 1.252, 1.85, .024)
    b.box("silver", x, s - .920 * d, z + .520, 1.22, .075, .999)
    b.box("steel", x, s - .920 * d, z + 1.002, 1.23, .070, .073)

    for side in (-1, 1):
        px = x + side * .595
        b.box("silver", px, s, z + .520, .069, 1.84, .999)
        b.box("steel", px, s, z + 1.010, .066, 1.924, .075)
        for hand in (-1, 1):
            b.box("nickel", px, s + hand * .909, z + 1.625, .060, .065, 1.211)
        for dy in (-.466, 0, .466):
            b.box("steel", px, s + dy, z + 1.623, .047, .036, 1.166)
        b.rect("canopy", x + side * .600, s, z + 1.612, 1.820, 1.156, "E" if side > 0 else "W")
        for dy in (-.592, .572):
            b.box("nickel", x + side * .620, s + dy, z + .533, .015, .011, .793)
        for i in range(5):
            b.box("dark", x + side * .627, s - .295 + i * .046, z + .317, .012, .019, .159)

    front, back = s - .920 * d, s + .918 * d
    looking = "S" if d > 0 else "N"
    # Front ticket opening, split glazing, counter and speaker grille.
    for ox, width in ((-.440, .280), (-.240, .106), (.317, .554)):
        b.rect("canopy", x + ox, front, z + 1.621, width, 1.152, looking)
    b.rect("canopy", x - .086, front, z + 1.738, .194, .918, looking)
    for ox in (-.291, -.187, .025):
        b.box("steel", x + ox, front, z + 1.621, .038, .050, 1.182)
    b.box("nickel", x - .081, front, z + 1.279, .229, .049, .030)
    b.box("steel", x - .083, s - .948 * d, z + 1.030, .463, .097, .050)
    b.box("dark", x - .215, s - .946 * d, z + 1.414, .085, .013, .140)
    for i in range(3):
        b.box("nickel", x - .215, s - .955 * d, z + 1.386 + i * .027, .064, .009, .006)
    if poster:
        b.box("blackgreen", x + .324, s - .933 * d, z + 1.595, .330, .025, .468)
        b.rect(poster, x + .324, s - .949 * d, z + 1.595, .295, .431, looking)

    width, height = .80, 2.06
    for side in (-1, 1):
        b.box("nickel", x + side * .502, back, z + 1.098, .204, .072, 2.196)
    b.box("nickel", x, back, z + 2.133, 1.21, .075, .142)

    # The equipment is visible through the tinted panes.
    b.box("blackgreen", x, s - .662 * d, z + 1.109, 1.107, .445, .068)
    b.box("nickel", x + .377, s - .388 * d, z + 1.199, .321, .298, .386)
    b.box("black", x + .133, s - .561 * d, z + 1.356, .354, .090, .257)
    b.box("teal", x + .133, s - .509 * d, z + 1.356, .310, .020, .201)
    b.box("iron", x + .133, s - .546 * d, z + 1.193, .081, .075, .119)

    _case(b, "blackgreen", x, s, z, 1.33, 2.006, 2.190, 2.434, .040)
    _case(b, "steel", x, s, z, 1.317, 1.996, 2.426, 2.480, .038)
    for ax in (-.368, .368):
        b.box("lamp", x + ax, s, z + 2.198, .049, 1.503, .030)

    section = "North" if s > 20 else "South" if s < -20 else "Middle"
    service_rooms.leaf(b, f"SF_Booth_{section}", (x - width / 2, back, z),
                       0, -d, width, height, window=True)
