"""R211T underframe in meters; X lateral, +Y cab, Z railhead."""

import math


TRUCK_CENTERS = (("Front", 6.7945), ("Rear", -6.7945))
GAUGE = 1.435
BODY_END = 8.97
COUPLER_FACE = 9.2202

# NYCT R34211 Technical Specification §§11.4.1.4 and 11.4.5.4.
AXLE_SPACING = 82 * .0254
WHEEL_BACK_TO_BACK = 53.375 * .0254

# The nominal visual radius and component envelopes are modeled estimates.
WHEEL_RADIUS = .41
COUPLER_Z = 0.79


def _mesh(name, vertices, faces, material, smooth=()):
    import bpy

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.materials.append(material)
    for face_index in smooth:
        mesh.polygons[face_index].use_smooth = True
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    return part


def _extrude_profile(name, x_low, x_high, outline, material):
    vertices = [(x, y, z) for x in (x_low, x_high) for y, z in outline]
    count = len(outline)
    faces = [tuple(range(count)), tuple(reversed(range(count, 2 * count)))]
    for index in range(count):
        following = (index + 1) % count
        faces.append((following, index, index + count, following + count))
    return _mesh(name, vertices, faces, material)


def _side_frame(name, side, center_y, material):
    outline = (
        (-1.20, .58), (-1.07, .72), (-.70, .72), (-.48, .82),
        (.48, .82), (.70, .72), (1.07, .72), (1.20, .58),
        (.97, .55), (.70, .60), (.47, .63), (-.47, .63),
        (-.70, .60), (-.97, .55),
    )
    near_x, far_x = sorted((side * .89, side * 1.13))
    return _extrude_profile(name, near_x, far_x, [(center_y + y, z) for y, z in outline], material)


def _wheel(name, side, axle_y, steel, plate):
    profile = (
        (0.0, .289), (0.0, .423), (.019, .437), (.034, .436),
        (.048, WHEEL_RADIUS), (.145, WHEEL_RADIUS), (.155, .398),
        (.155, .349), (.119, .333), (.099, .300), (.099, .170),
        (.125, .141), (.132, .111),
    )
    steps = 32
    vertices = []
    for lateral, radius in profile:
        x = side * (WHEEL_BACK_TO_BACK / 2 + lateral)
        for step in range(steps):
            angle = 2 * math.pi * step / steps
            vertices.append((x, axle_y + radius * math.cos(angle), WHEEL_RADIUS + radius * math.sin(angle)))
    last = steps * (len(profile) - 1)
    faces = [tuple(reversed(range(steps))), tuple(range(last, last + steps))]
    for ring in range(len(profile) - 1):
        for step in range(steps):
            current = steps * ring + step
            following = steps * ring + (step + 1) % steps
            faces.append((current, following, following + steps, current + steps))
    if side < 0:
        faces = [face[::-1] for face in faces]
    part = _mesh(name, vertices, faces, steel, range(2, len(faces)))
    part.data.materials.append(plate)
    for polygon in part.data.polygons[2 + 7 * steps:]:
        polygon.material_index = 1
    part.data.polygons[1].material_index = 1

    # Split the profiles across tread and rim shoulders, never around the wheel.
    shoulder_rings = {4, 5, 7, 9, 10}
    for edge in part.data.edges:
        first, second = (vertex // steps for vertex in edge.vertices)
        if first == second and first in shoulder_rings:
            edge.use_edge_sharp = True


def _coil(name, center, material):
    # Continuous helix, with the ends tucked into the spring pads.
    x, y, z = center
    turns, steps, sides = 4, 28, 6
    height, radius, wire = .152, .064, .0105
    vertices = []
    for step in range(steps + 1):
        along = step / steps
        angle = 2 * math.pi * turns * along
        for spoke in range(sides):
            section = 2 * math.pi * spoke / sides
            radial = radius + wire * math.cos(section)
            vertices.append((x + radial * math.cos(angle),
                             y + radial * math.sin(angle),
                             z + height * along + wire * math.sin(section)))
    faces = [tuple(reversed(range(sides))), tuple(range(steps * sides, (steps + 1) * sides))]
    for step in range(steps):
        for spoke in range(sides):
            current = step * sides + spoke
            following = step * sides + (spoke + 1) % sides
            faces.append((current, following, following + sides, current + sides))
    _mesh(name, vertices, [face[::-1] for face in faces], material, range(2, len(faces)))


def _tread_brake(name, side, axle_y, center_y, box, cyl, materials):
    frame, dark, black, _, iron, _ = materials
    angle = math.radians(38 if axle_y < center_y else 142)

    def point(radius, theta):
        return axle_y + radius * math.cos(theta), WHEEL_RADIUS + radius * math.sin(theta)

    angles = [angle + (segment - 3) * .075 for segment in range(7)]
    outline = [point(WHEEL_RADIUS + .004, theta) for theta in angles]
    outline.extend(point(WHEEL_RADIUS + .052, theta) for theta in reversed(angles))
    x_low, x_high = sorted((side * (GAUGE / 2 + .020), side * (GAUGE / 2 + .098)))
    _extrude_profile(f"{name}_BrakeShoe", x_low, x_high, outline, iron)

    y, z = point(WHEEL_RADIUS + .096, angle)
    box(f"{name}_TreadBrakeUnit", (side * .848, y, z), (.217, .168, .174), dark, .018)
    box(f"{name}_BrakeHanger", (side * .918, y, .747), (.17, .14, .137), frame, .012)
    cyl(f"{name}_BrakeHose", (side * .884, y, .791), (side * .940, y + .14, .82), .015, black, 8)


def _truck(label, center_y, box, cyl, materials):
    frame, dark, black, steel, iron, hose = materials
    prefix = f"Truck_{label}"
    box(f"{prefix}_Bolster", (0, center_y, .74), (1.94, .36, .18), frame, .025)
    cyl(f"{prefix}_KingpinSeat", (0, center_y, .84), (0, center_y, 1.015), .205, dark, 20)

    for side, side_label in ((-1, "Left"), (1, "Right")):
        name = f"{prefix}_{side_label}"
        x = side * .99
        _side_frame(f"{name}_SideFrame", side, center_y, frame)
        box(f"{name}_FrameCap", (side * 1.015, center_y, .77), (.24, .69, .11), frame, .015)
        cyl(f"{name}_AirSpringBase", (side * .72, center_y, .79),
            (side * .72, center_y, .84), .231, frame, 20)
        cyl(f"{name}_AirSpringBellows", (side * .72, center_y, .831),
            (side * .72, center_y, .971), .208, black, 24)
        cyl(f"{name}_AirSpringRim", (side * .72, center_y, .874),
            (side * .72, center_y, .888), .217, black, 24)
        cyl(f"{name}_AirSpringTop", (side * .72, center_y, .961),
            (side * .72, center_y, 1.019), .227, frame, 20)
        cyl(f"{name}_DamperBody", (side * 1.12, center_y - .31, .62),
            (side * 1.12, center_y - .15, .81), .039, iron, 12)
        cyl(f"{name}_DamperRod", (side * 1.12, center_y - .16, .80),
            (side * 1.12, center_y - .05, .93), .019, steel, 10)
        box(f"{name}_DamperHanger", (side * 1.12, center_y - .04, .952),
            (.11, .13, .13), dark, .008)

        for axle_number, axle_y in enumerate((center_y - AXLE_SPACING / 2,
                                               center_y + AXLE_SPACING / 2), 1):
            axle = f"{prefix}_Axle{axle_number}"
            journal = f"{axle}_{side_label}"
            if side > 0:
                cyl(axle, (-1.035, axle_y, WHEEL_RADIUS), (1.035, axle_y, WHEEL_RADIUS), .083, iron, 16)
                box(f"{axle}_Motor", (-.155, axle_y + .19, .40), (.48, .46, .33), dark, .035)
                cyl(f"{axle}_Gearcase", (.15, axle_y, .42), (.47, axle_y, .42), .224, iron, 16)
            _wheel(f"{journal}_Wheel", side, axle_y, steel, iron)
            _tread_brake(journal, side, axle_y, center_y, box, cyl, materials)
            box(f"{journal}_BearingHousing", (x, axle_y, .441), (.27, .33, .304), frame, .027)
            cyl(f"{journal}_AxleCap", (side * 1.103, axle_y, .431),
                (side * 1.154, axle_y, .431), .106, iron, 16)
            cyl(f"{journal}_InspectionPlug", (side * 1.147, axle_y, .431),
                (side * 1.169, axle_y, .431), .030, steel, 10)
            spring_y = axle_y + math.copysign(.13, center_y - axle_y)
            cyl(f"{journal}_SpringPad", (x, spring_y, .476),
                (x, spring_y, .500), .084, dark, 12)
            _coil(f"{journal}_PrimarySpring", (x, spring_y, .497), iron)
            cyl(f"{journal}_SpringSeat", (x, spring_y, .640),
                (x, spring_y, .670), .083, dark, 12)
        box(f"{name}_ShoeBeam", (side * 1.145, center_y, .279), (.19, 1.41, .085), black, .014)
        for end in (-1, 1):
            y = center_y + end * .56
            box(f"{name}_ShoeHanger_{end:+}", (side * 1.09, y, .43),
                (.14, .115, .29), dark, .012)
            box(f"{name}_PickupShoe_{end:+}", (side * 1.26, y, .215),
                (.19, .25, .079), iron, .016)
        cyl(f"{name}_ShoeCable", (side * 1.14, center_y - .23, .392),
            (side * 1.14, center_y - .52, .31), .015, hose, 8)


def _cabinet(name, side, y, width, length, height, box, materials, louvres=0):
    frame, dark, black, _, iron, _ = materials
    x = side * .89
    z = 1.035 - height / 2
    box(f"Underfloor_{name}", (x, y, z), (width, length, height), dark, .025)
    outward = side * (.89 + width / 2)
    box(f"Underfloor_{name}_Cover", (outward - side * .006, y, z),
        (.029, length - .085, height - .088), frame, .011)
    for edge in (-1, 1):
        box(f"Underfloor_{name}_Latch_{edge:+}", (outward + side * .012, y + edge * (length / 2 - .16), z),
            (.035, .031, .067), iron, .006)
        box(f"Underfloor_{name}_Hanger_{edge:+}", (x, y + edge * (length / 2 - .09), 1.043),
            (width * .67, .105, .13), frame, .01)
    if louvres:
        grille_x = outward + side * .015
        box(f"Underfloor_{name}_Grille", (grille_x, y, z),
            (.020, length * .56, .141), black, .008)
        for slot in range(louvres):
            z_slot = z + (slot - (louvres - 1) / 2) * .023
            box(f"Underfloor_{name}_Louvre{slot + 1}", (grille_x + side * .010, y, z_slot),
                (.019, length * .52, .009), iron, .003)


def _underfloor(box, cyl, materials):
    frame, dark, black, _, iron, hose = materials
    box("Underfloor_CenterSill", (0, 0, 1.00), (1.04, 17.70, .17), dark, .02)
    for side in (-1, 1):
        box(f"Underfloor_SideSill_{side:+}", (side * 1.155, 0, 1.047),
            (.16, 17.73, .105), frame, .009)
        cyl(f"Underfloor_Conduit_{side:+}", (side * .49, -5.10, .80),
            (side * .49, 5.10, .80), .022, hose, 8)
    for y in (-7.05, -5.07, -2.52, 0.0, 2.52, 5.07, 7.05):
        box(f"Underfloor_CrossMember_{y:+.2f}", (0, y, 1.024), (2.43, .143, .108), dark, .012)

    _cabinet("AuxiliaryInverter", 1, -3.64, .70, 2.12, .43, box, materials, 5)
    _cabinet("BatteryChest", 1, -.62, .76, 1.53, .42, box, materials)
    _cabinet("ControlBox", 1, 1.81, .61, 1.21, .29, box, materials)
    _cabinet("AirDryer", 1, 3.90, .60, .98, .36, box, materials, 4)
    _cabinet("LineBreaker", -1, -3.73, .66, 1.48, .32, box, materials)
    _cabinet("TractionInverter", -1, -.79, .77, 2.52, .43, box, materials, 5)
    _cabinet("CompressorCover", -1, 3.75, .70, 1.47, .37, box, materials, 5)

    for number, (x, y, size) in enumerate(((-1.04, 1.70, 1.06), (-.74, 1.63, .93)), 1):
        radius = .131 if number == 1 else .115
        z = .777
        name = f"Underfloor_AirReservoir{number}"
        cyl(name, (x, y - size / 2, z), (x, y + size / 2, z), radius, iron, 20)
        for end in (-1, 1):
            belt_y = y + end * size * .29
            cyl(f"{name}_Band_{end:+}", (x, belt_y - .026, z), (x, belt_y + .026, z),
                radius + .009, black, 16)
            box(f"{name}_Mount_{end:+}", (x, belt_y, .948), (.13, .071, .164), dark, .012)
        cyl(f"{name}_EndPipe", (x, y + size / 2 - .004, z),
            (x + .10, y + size / 2 + .14, z + .077), .021, hose, 8)


def _couplers(kind, box, cyl, materials):
    frame, dark, black, steel, iron, hose = materials
    has_cab = str(kind).strip().lower() in {"a", "a1", "a2", "cab", "r211a", "r211a_cab"}
    for side, label in ((1, "Front"), (-1, "Rear")):
        name = f"Coupler_{label}"
        is_automatic = has_cab and side > 0
        box(f"{name}_CrossBeam", (0, side * (BODY_END - .15), .923), (2.28, .25, .19), frame, .022)
        box(f"{name}_DraftGear", (0, side * (BODY_END - .27), COUPLER_Z), (.50, .64, .25), dark, .034)
        cyl(f"{name}_Shank", (0, side * (BODY_END - .12), COUPLER_Z),
            (0, side * (COUPLER_FACE - .075), COUPLER_Z), .086, iron, 16)
        depth = .198 if is_automatic else .117
        box(f"{name}_Head", (0, side * (COUPLER_FACE - depth / 2), COUPLER_Z),
            (.295 if is_automatic else .228, depth, .207 if is_automatic else .14), iron, .018)
        if is_automatic:
            box(f"{name}_Knuckle", (-.075, side * (COUPLER_FACE - .04), COUPLER_Z + .015),
                (.13, .067, .144), steel, .015)
            box(f"{name}_ElectricPort", (.119, side * (COUPLER_FACE - .063), COUPLER_Z + .111),
                (.191, .120, .127), dark, .018)
        else:
            cyl(f"{name}_DrawbarPin", (0, side * (COUPLER_FACE - .070), COUPLER_Z - .09),
                (0, side * (COUPLER_FACE - .070), COUPLER_Z + .091), .051, steel, 12)
        box(f"{name}_CarrierPad", (0, side * (BODY_END + .005), .666), (.38, .20, .075), dark, .012)
        for x_side in (-1, 1):
            x = x_side * .25
            mouth = (x, side * (COUPLER_FACE - .104), .675)
            bend = (x_side * .37, side * (BODY_END + .061), .594)
            shoulder = (x_side * .53, side * (BODY_END - .125), .781)
            cyl(f"{name}_Jumper_{x_side:+}_Lead", shoulder, bend, .025, hose, 8)
            cyl(f"{name}_Jumper_{x_side:+}_Loop", bend, mouth, .025, hose, 8)
            cyl(f"{name}_Jumper_{x_side:+}_Socket", (x, mouth[1] - side * .042, mouth[2]),
                (x, mouth[1] + side * .039, mouth[2]), .039, black, 10)


def _chamfered_box(box):
    def draw(name, loc, dimensions, material, bevel=0):
        keep_cover_edge = name.startswith("Underfloor_") and name.endswith("_Cover")
        chamfer = bevel if bevel >= .015 or keep_cover_edge else 0
        part = box(name, loc, dimensions, material, chamfer)
        if chamfer:
            for modifier in part.modifiers:
                if modifier.type == "BEVEL":
                    modifier.segments = 1
        return part

    return draw


def _round_part(cyl):
    def draw(name, a, b, radius, material, vertices=12):
        if radius >= .20:
            sides = 16
        elif radius >= .08:
            sides = 12
        elif radius >= .03:
            sides = 8
        else:
            sides = 6
        return cyl(name, a, b, radius, material, min(vertices, sides))

    return draw


def build(kind, box, cyl, mat):
    box = _chamfered_box(box)
    cyl = _round_part(cyl)
    materials = (
        mat("Truck Frame Paint", (.058, .064, .067, 1), .43, .53),
        mat("Underframe Graphite", (.035, .042, .046, 1), .36, .59),
        mat("Suspension Rubber", (.026, .028, .027, 1), .01, .78),
        mat("Wheel Tread Steel", (.29, .31, .33, 1), .74, .40),
        mat("Dark Cast Steel", (.114, .115, .105, 1), .60, .58),
        mat("Jumper Rubber", (.041, .045, .049, 1), .05, .67),
    )
    _underfloor(box, cyl, materials)
    for label, center_y in TRUCK_CENTERS:
        _truck(label, center_y, box, cyl, materials)
    _couplers(kind, box, cyl, materials)
