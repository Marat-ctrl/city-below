"""Blender 5.3, background factory startup. Local +Y towards uptown, Z=0 at top of rail.
Never execute in an interactive session: factory reset for each station.
"""

import itertools
import math as m
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
BASE = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE))
import architecture
import south_seals
import rector_seals
import vertical_profile as levels

DST = BASE.parent / "assets" / "stations"
DST.mkdir(exist_ok=True, parents=True)
GAUGE = 1.435
HEAD = 0.06985
FT = 0.3048
INCH = 0.0254
BOTH = (-1, 1)
COLORS = {
    "globe": "008846",
    "canopy": "5b99ae",
    "rubber": "29282a",
    "steel": "a7a9a7",
    "running": "b8b7b0",
    "aluminium": "c7c7c3",
    "third": "827e76",
    "yellow": "ffbd1a",
    "burgundy": "823726",
    "dark": "242428",
    "black": "13151a",
    "silver": "c6c5b9",
    "stone": "87776d",
    "nickel": "807f79",
    "blue": "36bffa",
    "lamp": "fff5dd",
    "red": "fe2320",
    "glass": "354f57",
    "plinth": "44423f",
    "blackgreen": "293635",
    "railseat": "635f59",
    "woodtrim": "644030",
    "mud": "4a4640",
    "riser": "514842",
    "teal": "274f54",
    "lined": "8c8984",
    "gasket": "33383f",
    "ivory": "e3e1d8",
    "bronze": "836951",
    "pad": "393638",
    "signal": "dc552b",
}
METALS = {
    "steel": (0.78, 0.28),
    "aluminium": (0.55, 0.35),
    "running": (0.77, 0.21),
    "third": (0.7, 0.44),
    "nickel": (0.63, 0.32),
    "glass": (0.49, 0.16),
    "iron": (0.45, 0.54),
    "oxide": (0.27, 0.69),
    "paint": (0.19, 0.34),
    "railseat": (0.53, 0.58),
    "silver": (0.59, 0.32),
}
TILE = {
    "paving": (4.8, 4.8),
    "rose": (1.2192, 1.2192),
    "porcelain": (1.8288, 1.8288),
    "enamel": (2.4384, 1.2192),
    "edge": (0.6096, 0.6096),
    "china": (1.2192, 1.2192),
    "sage": (1.2192, 1.2192),
    "wood": (0.5, 1.75),
    "oxide": (0.6, 2.0),
    "concrete": (2.0, 2.0),
    "charcoal": (1.8288, 1.8288),
}


def material(key):
    if key in palette:
        return palette[key]
    ma = bpy.data.materials.new("CB_" + key)
    palette[key] = ma
    ma.use_nodes = True
    ma.use_backface_culling = True
    ns = ma.node_tree.nodes
    link = ma.node_tree.links.new
    bs = ns.get("Principled BSDF")
    inp = bs.inputs
    metallic, rough = METALS.get(
        key,
        (
            0,
            0.34
            if key in ("enamel", "china", "sage", "rose", "south", "tablet", "trim", "monogram", "stripe")
            else 0.68,
        ),
    )
    inp["Metallic"].default_value = metallic
    inp["Roughness"].default_value = rough
    if key in COLORS:
        rgb = tuple((v / 255.0) ** 2.2 for v in bytes.fromhex(COLORS[key])) + (1.0,)
        inp["Base Color"].default_value = rgb
        ma.diffuse_color = rgb
        if key == "canopy":
            inp["Alpha"].default_value = 0.30
            ma.surface_render_method = 'BLENDED'
            ma.use_backface_culling = False
        if key in ("blue", "lamp", "red", "globe"):
            inp["Emission Color"].default_value = rgb
            inp["Emission Strength"].default_value = {"globe": 0.62, "lamp": 2.3}.get(key,4.0)
    else:

        def img(name, loc):
            t = ns.new("ShaderNodeTexImage")
            t.location = loc
            t.image = bpy.data.images.load(str(BASE / "maps" / (name + ".png")))
            return t

        link(img(key, (-630, 360)).outputs[0], inp["Base Color"])
        if (BASE / "maps" / (key + "_n.png")).exists():
            tex = img(key + "_n", (-680, 20))
            tex.image.colorspace_settings.name = "Non-Color"
            nn = ns.new("ShaderNodeNormalMap")
            nn.location = (-350, 10)
            link(tex.outputs[0], nn.inputs["Color"])
            link(nn.outputs[0], inp["Normal"])
    return ma


# A continuous centre line parameterized by arc length. Offset tracks share its normals.
def axis(s):
    pivot, radius = (44.0, 224.0) if s >= 0 else (-32.0, 455.0)
    run = max(0.0, s - pivot) if s >= 0 else min(0.0, s - pivot)
    if not sf or not run:
        return 0.0, s, 0.0
    a = run / radius
    return radius * (1 - m.cos(a)), pivot + radius * m.sin(a), a


def world(x, s, z):
    dx, y, a = axis(s)
    return (dx + x * m.cos(a), y - x * m.sin(a), z)


def layer(name):
    global group
    if name not in groups:
        groups[name] = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(groups[name])
    group = groups[name]


def flush(name, warp=True, origin=None):
    if not faces:
        return
    loc = origin or (0, 0, 0)
    if warp:
        points = [world(*v) for v in verts]
    else:
        points = verts
    if origin:
        points = [(x - loc[0], y - loc[1], z - loc[2]) for x, y, z in points]
    me = bpy.data.meshes.new(name)
    me.from_pydata(points, [], faces)
    keys = list(dict.fromkeys(mats))
    for k in keys:
        me.materials.append(material(k))
    me.polygons.foreach_set("material_index", np.array([keys.index(k) for k in mats], dtype="i"))
    me.uv_layers.new(name="Surface").data.foreach_set("uv", np.asarray(uvs, dtype="f").ravel())
    me.update()
    ob = bpy.data.objects.new("GEO-" + name, me)
    ob.location = loc
    group.objects.link(ob)
    for lst in [verts, faces, uvs, mats]:
        lst.clear()
    return ob


def face(k, pts, w=1, h=1, u=0, v=0, reverse=False):
    idx = len(verts)
    verts.extend(pts)
    mats.append(k)
    fc = list(range(idx, idx + len(pts)))
    tex = [(u, v), (u + w, v), (u + w, v + h), (u, v + h)] if len(pts) == 4 else [(0, 0)] * len(pts)
    if len(pts) != 4:
        # Project rod and rail end caps onto their own plane.
        root = Vector(pts[0])
        tangent = (Vector(pts[1])-root).normalized()
        across = tangent.cross(Vector(pts[2])-root).cross(tangent).normalized()
        tex = [((Vector(pt)-root).dot(tangent), (Vector(pt)-root).dot(across)) for pt in pts]
    if reverse:
        fc.reverse()
        tex.reverse()
    faces.append(fc)
    uvs.extend(tex)


def box(k, x, y, z, w, l, h, rot=None):
    # Local centre and full dimensions, with metric repeat per surface.
    a = w * 0.5
    b = l * 0.5
    c = h * 0.5
    vs = [
        (-a, -b, -c),
        (a, -b, -c),
        (a, b, -c),
        (-a, b, -c),
        (-a, -b, c),
        (a, -b, c),
        (a, b, c),
        (-a, b, c),
    ]
    if rot:
        vs = [rot @ Vector(p) for p in vs]
    vs = [(x + i, y + j, z + t) for i, j, t in vs]
    sx, sy = TILE.get(k, (1.0, 1.0))
    for ph, fw, fh in [
        ((0, 3, 2, 1), l, w),
        ((4, 5, 6, 7), w, l),
        ((0, 1, 5, 4), w, h),
        ((1, 2, 6, 5), l, h),
        ((2, 3, 7, 6), w, h),
        ((3, 0, 4, 7), l, h),
    ]:
        face(k, [vs[i] for i in ph], fw / sx, fh / sy)


def beam(k, p, q, w, h):
    a = Vector(p)
    b = Vector(q)
    d = b - a
    box(k, *((a + b) * 0.5), w, h, d.length, d.to_track_quat("Z", "Y").to_matrix())


def rod(k, p, q, r, n=10):
    a = Vector(p)
    b = Vector(q)
    d = b - a
    t = d.normalized().orthogonal().normalized() * r
    v = d.normalized().cross(t)
    off = [t * m.cos(i * m.tau / n) + v * m.sin(i * m.tau / n) for i in range(n)]
    face(k, [tuple(a + o) for o in reversed(off)])
    face(k, [tuple(b + o) for o in off])
    for i in range(n):
        face(k, [tuple(u + off[j]) for u, j in ((a, i - 1), (a, i), (b, i), (b, i - 1))], 0.15, d.length)


def rect(k, x, y, z, w, h, look, repeat=(1.0, 1.0), start=(0.0, 0.0)):
    # Vertical printed rectangle, oriented outwards along +X/-X/+Y/-Y.
    dx, dy = {"W": (0, -1), "E": (0, 1), "N": (-1, 0), "S": (1, 0)}[look]
    face(
        k,
        [
            (x + dx * a * w / 2, y + dy * a * w / 2, z + b * h / 2)
            for a, b in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ],
        *repeat,
        *start,
    )


def strip(k, x, a, b, z, w, l, h, top=None):
    # Sweep a closed x-z profile through a straight or curved section.
    p = [(x - w / 2, z - h / 2), (x + w / 2, z - h / 2), (x + w / 2, z + h / 2), (x - w / 2, z + h / 2)]
    sweep(k, p, a, b, l, top)


def sweep(k, p, a, b, period, top=None):
    cuts = [a] + ([t for t in range(m.floor(a) + 1, m.ceil(b)) if t <= -32 or t >= 44] if sf else []) + [b]
    face(k, [(x, a, z) for x, z in p])
    face(k, [(x, b, z) for x, z in p], reverse=True)
    for y0, y1 in itertools.pairwise(cuts):
        for j, (x, z) in enumerate(p):
            x1, z1 = p[(j + 1) % len(p)]
            mat = top if top and z == z1 == max(v[1] for v in p) else k
            rep = TILE.get(mat, (1.0, 1.0))[0]
            face(
                mat,
                [(x, y0, z), (x, y1, z), (x1, y1, z1), (x1, y0, z1)],
                (y1 - y0) / period,
                m.hypot(x1 - x, z1 - z) / rep,
                (y0 - a) / period,
            )


def deck(k, x1, x2, a, b, z, pitch=None):
    sx, sy = pitch or TILE.get(k, (1.0, 1.0))
    cuts = [a] + ([t for t in range(m.floor(a) + 1, m.ceil(b)) if t <= -32 or t >= 44] if sf else []) + [b]
    for u, v in itertools.pairwise(cuts):
        face(
            k,
            [(x1, u, z), (x2, u, z), (x2, v, z), (x1, v, z)],
            (x2 - x1) / sx,
            (v - u) / sy,
            0,
            (u - a) / sy,
        )


def instance(prototype, x, y, z=0.0, flip=False):
    ob = bpy.data.objects.new(prototype.name, prototype.data)
    group.objects.link(ob)
    ob.location = world(x, y, z)
    ob.rotation_euler.z = -axis(y)[2] + (m.pi if flip else 0)
    return ob


def prototype(name):
    obj = flush(name, False)
    group.objects.unlink(obj)
    return obj


def set_track():
    global track, level, half, edge, board, throat, well, wall, outer, offset
    half = 300 * FT if sf else 257.5 * FT
    level = (43 if sf else 42.375) * INCH
    board = (4.5 if sf else 3.5) * INCH
    offset = GAUGE / 2 + (27 if sf else 28) * INCH
    track = 12.5 * FT + offset if sf else 6.25 * FT
    edge = track - offset if sf else track + offset
    wall = track + 1.94 if sf else edge + 140 * INCH
    outer = wall + 0.24
    throat = half + (5 if sf else 2)
    well = -0.45


def trackwork():
    layer("01 | Invert and drains")
    base = "concrete" if sf else "invert"
    width = outer if sf else edge + 0.3
    strip("invert", 0, -throat, throat, -0.57, width * 2, 2, 0.24)
    for sign in BOTH:
        center = sign * track
        strip(base, center, -throat, throat, -0.387, 2.88, 2, 0.126)
        for side in BOTH:
            strip("dark", center + side * 1.25, -throat, throat, -0.321, 0.155, 1, 0.012)
            for x in (-0.045, 0, 0.045):
                strip("railseat", center + side * 1.25 + x, -throat, throat, -0.31, 0.014, 1, 0.018)
        if sf:
            strip("invert", sign * (wall - 0.15), -throat, throat, -0.2, 0.35, 1, 0.52)
    flush("Track bed")
    layer("02 | Running rails • 1435 mm")
    for sign in BOTH:
        for side in BOTH:
            x = sign * track + side * (GAUGE + HEAD) / 2
            # Dedicated head top and vertical gauge faces, not centre-to-centre gauge.
            w = HEAD / 2
            profile = [
                (-0.071, -0.156),
                (0.071, -0.156),
                (0.071, -0.142),
                (0.012, -0.129),
                (0.009, -0.052),
                (w, -0.041),
                (w, -0.006),
                (w - 0.006, 0),
                (-w + 0.006, 0),
                (-w, -0.006),
                (-w, -0.041),
                (-0.009, -0.052),
                (-0.012, -0.129),
                (-0.071, -0.142),
            ]
            sweep("oxide", [(x + u, z) for u, z in profile], -throat, throat, 1.0, "running")
            flush(("Up" if sign == 1 else "Down") + " rail " + ("right" if side > 0 else "left"))
    layer("03 | Sleepers and fastenings")
    for side in BOTH:
        rx = side * (GAUGE + HEAD) / 2
        box("concrete" if sf else "iron", rx, 0, -0.257, 0.86, 0.236, 0.142)
        box("pad", rx, 0, -0.182, 0.36, 0.21, 0.022)
        box("railseat", rx, 0, -0.164, 0.32, 0.196, 0.016)
        for way in BOTH:
            xx = rx + 0.105 * way
            box("iron", xx, 0, -0.142, 0.068, 0.094, 0.035)
            rod("nickel", (xx, 0, -0.129), (xx, 0, -0.101), 0.025, 6)
            box("oxide", xx - 0.029 * way, 0, -0.122, 0.048, 0.045, 0.02)
    tie = prototype("Direct fastening")
    layer("04 | Third rail and guard")
    box("iron", 0, 0, -0.296, 0.33, 0.32, 0.068)
    rod("blackgreen", (0, 0, -0.265), (0, 0, 0.003), 0.086, 10)
    for j in range(3):
        rod("railseat", (0, 0, -0.219 + j * 0.074), (0, 0, -0.196 + j * 0.074), 0.109, 10)
    box("iron", 0.138, 0, 0.098, 0.029, 0.052, 0.489)
    box("railseat", 0.036, 0, 0.324, 0.255, 0.057, 0.032)
    bracket = prototype("Insulator")
    for sign in BOTH:
        center = sign * track
        outside = sign if sf else -sign
        supply = center + outside * 1.35
        a = -throat + (8.8 if sf else 0)
        b = throat
        strip("iron", supply, a, b, 0.059, 0.074, 1, 0.122)
        strip("third", supply, a, b, 0.127, 0.123, 1, 0.028)
        strip("lined" if sf else "railseat", supply, a, b, 0.36, 0.24, 1, 0.04)
        for j in range(m.floor(throat / 0.6096) * 2):
            s = -throat + 0.6096 * (j + 1)
            if s >= a and j % 5 == 1:
                layer("04 | Third rail and guard")
                instance(bracket, supply, s, 0, outside < 0)
            layer("03 | Sleepers and fastenings")
            instance(tie, center, s)
        layer("04 | Third rail and guard")
        flush("Contact rail")
    if not sf:
        layer("05 | Inter-track steelwork")
        # Open web centre screen and separate heavy supporting columns.
        box("iron", 0, 0, -0.232, 0.38, throat * 2, 0.46)
        for z in [2.26, 2.46, 2.7, 3.54]:
            box("iron", 0, 0, z, 0.14, throat * 2, 0.091)
        for sign in BOTH:
            box("nickel", sign * 0.087, 0, 2.23, 0.038, throat * 2, 0.12)
        for i in range(-130, 131):
            s = i * 0.6096
            box("iron", 0, s, 1.16, 0.104, 0.072, 2.39)
        for i in range(-6, 7):
            s = i * 12.8
            box("iron", 0, s, 1.91, 0.261, 0.13, 3.9)
            for side in BOTH:
                box("iron", 0, s + side * 0.104, 1.91, 0.31, 0.078, 3.9)
            box("railseat", 0, s, 0.16, 0.34, 0.36, 0.32)
        flush("Centre screen")


def slabs():
    layer("06 | Platforms")
    for sign in [1] if sf else BOTH:
        lo, hi = (-edge + board, edge - board) if sf else (edge + board, outer)
        dx = 0 if sf else sign * (lo + hi) / 2
        strip("invert", dx, -half, half, 0.201, hi - lo - 0.42, 1.4, 1.29)
        strip("concrete", dx, -half, half, level - 0.16, hi - lo, 1.7, 0.302)
        pad = 0.6096
        if sf:
            deck("rose", lo + pad, hi - pad, -half, half, level)
        else:
            deck("porcelain", *sorted([sign * (lo + pad), sign * wall]), -half, half, level)
            deck(
                "charcoal",
                *sorted([sign * (lo + pad), sign * (lo + pad + 0.22)]),
                -half,
                half,
                level + 0.002,
            )
            for j in range(-16, 17):
                s = 15 * FT * j
                deck(
                    "charcoal",
                    *sorted([sign * (lo + pad + 0.22), sign * wall]),
                    s - 0.22,
                    s + 0.22,
                    level + 0.002,
                )
    for sign in BOTH:
        into = -sign if sf else sign
        board_x = sign * edge + into * board * 0.5
        strip("rubber", board_x, -half, half, level - 0.09, board, 1, 0.18, "yellow")
        x = sign * edge + into * board
        deck("edge", *sorted([x, x + into * 0.6096]), -half, half, level)
        strip("plinth", sign * edge + into * (board + 0.02), -half, half, level - 0.249, 0.052, 1, 0.078)
        for i in range(-int(half / 1.524), int(half / 1.524) + 1):
            s = i * 1.524
            rect(
                "nickel",
                sign * edge + into * (board - 0.008),
                s,
                level - 0.249,
                0.056,
                0.046,
                "E" if into < 0 else "W",
            )
    flush("Platform structure and warning tiles")


def wayfinding(x, y, sign, key, w=1.79, h=0.39):
    z = level + 2.42
    box("black", x, y, z, w, 0.071, h)
    box("aluminium", x, y, z + h * 0.5 + 0.008, w + 0.018, 0.086, 0.017)
    rect(key, x, y - sign * 0.037, z, w - 0.009, h - 0.009, "S" if sign == 1 else "N")
    for d in BOTH:
        box("steel", x + d * (w / 2 - 0.055), y, z + h * 0.5 + 0.038, 0.047, 0.085, 0.091)


def stairs(x, start, sign, width, steps, z=None, rise=0.172, landing=True):
    tread = 0.286
    if z is None:
        z = level
    flush("Stair fixtures")
    end = start + sign * steps * tread
    # The capsule rides one plane instead of catching each individual nosing.
    # Start slightly before the bottom riser, finish on the last tread.
    a, b = start - sign * .235, end - sign * .235
    left, right = x - width / 2, x + width / 2
    top = z + rise * steps
    face("dark", [(left,a,z),(right,a,z),(right,b,top),(left,b,top)], reverse=sign<0)
    proxy = flush("Walk slope")
    proxy.hide_render = True
    proxy.display_type = "WIRE"
    for j in range(steps):
        cy = start + sign * (j + 0.5) * tread
        top = z + rise * (j + 1)
        box("riser", x, cy, top - .092, width-.012, tread - .014, .124 if sf else rise-.017)
        box("nickel" if sf else "concrete", x, cy, top - 0.012, width, tread-.001, 0.026)
        box(
            "yellow" if j in (0, steps - 1) else "rubber",
            x,
            cy - sign * 0.12,
            top + 0.001,
            width-.026,
            0.042,
            0.006,
        )
        for t in (0, 0.021, 0.042):
            box("plinth", x, cy - sign * (0.066 - t), top + 0.002, width-.03, 0.009, 0.006)
    flush("Visual treads")
    box("iron", x, end - .118 * sign, top - .050, width-.008, .236, .098)
    for s in BOTH:
        xx = x + s * (width * 0.5 - 0.045)
        beam("iron", (xx, start, z - 0.05), (xx, end, z + steps * rise - 0.05), 0.104, 0.197)
        for j in (0, 4, 8, 12, steps - 1):
            t = start + sign * (j + 0.45) * tread
            bottom = z + rise * j
            rod("steel", (xx, t, bottom), (xx, t, bottom + 1.073), 0.033)
        if sf:
            for j in range(1, steps * 3):
                if j % 12 == 1:
                    continue
                yy = start + sign * (j / 3) * tread
                zz = z + j / 3 * rise
                rod("steel", (xx, yy, zz + 0.032), (xx, yy, zz + 0.828), 0.013, 6)
            rod("aluminium", (xx, start, z + 0.842), (xx, end, z + steps * rise + 0.842), 0.043)
        for h in (0.126, 1.02) if sf else (0.28, 0.43, 0.58, 0.73, 1.02):
            rod("steel", (xx, start, z + h), (xx, end, z + steps * rise + h), 0.032 if h > 1 else 0.014)
        rod("steel", (xx, start, z + 1.02), (xx, start - 0.29 * sign, z + 1.02), 0.032)
        if not landing:
            continue
        rod(
            "steel",
            (xx, end, z + steps * rise + 1.02),
            (xx, end + 0.72 * sign, z + steps * rise + 1.02),
            0.033,
        )
        rod(
            "steel",
            (xx, end + 0.72 * sign, z + steps * rise),
            (xx, end + 0.72 * sign, z + steps * rise + 1.02),
            0.032,
        )
        if not sf:
            beam("paint", (xx, start, z + 0.31), (xx, end, z + steps * rise + 0.31), 0.12, 0.91)
        box("iron", xx, end + 0.56 * sign, z + steps * rise * 0.5, 0.135, 0.17, steps * rise)
    flush("Stair railings")


def door(x, y, sign, w=1.03):
    look = "W" if sign == 1 else "E"
    z = level
    box("dark", x - sign * 0.022, y, z + 1.082, 0.054, w + 0.064, 2.164)
    box("silver" if sf else "ivory", x - sign * 0.055, y, z + 1.054, 0.031, w, 2.108)
    box("rubber", x - sign * 0.075, y, z + 0.415, 0.018, w * 0.73, 0.405)
    for i in range(9):
        box("nickel", x - sign * 0.087, y, z + 0.235 + 0.044 * i, 0.024, w * 0.699, 0.019)
    box("steel", x - sign * 0.079, y - w * 0.39, z + 1.038, 0.052, 0.095, 0.302)
    rod(
        "steel",
        (x - sign * 0.146, y - w * 0.38, z + 1.052),
        (x - sign * 0.146, y - w * 0.23, z + 1.052),
        0.021,
    )
    box("steel", x - sign * 0.119, y - w * 0.37, z + 1.052, 0.07, 0.044, 0.052)
    rect("burgundy", x - sign * 0.075, y, z + 1.642, 0.244, 0.082, look)
    rect("ivory", x - sign * 0.077, y, z + 1.64, 0.188, 0.012, look)


def bench(x, y, sign):
    z = level
    for f in (-1.14, 0, 1.14):
        box("iron", x, y + f, z + 0.209, 0.24, 0.14, 0.407)
        box("railseat", x, y + f, z + 0.031, 0.441, 0.239, 0.062)
        box("nickel", x, y + f, z + 0.395, 0.51, 0.079, 0.087)
    if sf:
        for i in range(9):
            box("steel", x + (i - 4) * 0.058, y, z + 0.467 + abs(i - 4) ** 2 * 0.0015, 0.048, 2.97, 0.055)
        for i in range(-2, 3):
            s = y + i * 0.612
            for j in BOTH:
                rod("aluminium", (x + j * 0.22, s, z + 0.461), (x + j * 0.18, s, z + 0.68), 0.018)
            rod("aluminium", (x - 0.18, s, z + 0.68), (x + 0.18, s, z + 0.68), 0.018)
    else:
        for i in range(6):
            box("wood", x + (i - 2.5) * 0.084, y, z + 0.447, 0.082, 3.04, 0.086)
        for i in range(3):
            box("wood", x + sign * (0.234 + i * 0.018), y, z + 0.57 + i * 0.123, 0.065, 3.04, 0.12)
        for i in range(6):
            s = y + (i - 2.5) * 0.6
            box("woodtrim", x, s, z + 0.553, 0.485, 0.045, 0.18)
            box("wood", x, s, z + 0.661, 0.512, 0.061, 0.041)
            box("iron", x, s, z + 0.391, 0.527, 0.032, 0.039)


def bin_at(x, y):
    z = level
    for r, h, a, key in [
        (0.225, 0.054, 0, "iron"),
        (0.251, 0.735, 0.056, "blackgreen"),
        (0.266, 0.05, 0.79, "iron"),
        (0.236, 0.21, 0.835, "black"),
        (0.264, 0.047, 1.04, "iron"),
        (0.23, 0.023, 1.08, "blackgreen"),
    ]:
        rod(key, (x, y, z + a), (x, y, z + a + h), r, 16)
    for i in range(12):
        a = i * m.pi / 6
        xx = x + 0.242 * m.cos(a)
        yy = y + 0.242 * m.sin(a)
        rod("iron", (xx, yy, z + 0.124), (xx, yy, z + 0.749), 0.012, 6)
    for side in BOTH:
        rect("trash", x, y + 0.262 * side, z + 0.543, 0.216, 0.28, "N" if side > 0 else "S")


def iron_gate(x, y):
    z = level
    # Full-height rotary turnstile mounted at the stair throat.
    for side in BOTH:
        box("iron", x + side * 0.66, y, z + 1.14, 0.083, 0.32, 2.28)
        for j in range(7):
            a = m.pi * (j / 7 - 0.42)
            xx = x + side * (0.29 + 0.347 * m.cos(a))
            yy = y + 0.48 * m.sin(a)
            rod("steel", (xx, yy, z), (xx, yy, z + 2.15), 0.015, 6)
    box("blackgreen", x, y, z + 2.19, 1.41, 0.84, 0.209)
    box("steel", x, y, z + 2.127, 1.435, 0.862, 0.049)
    rod("iron", (x, y, z), (x, y, z + 2.15), 0.069)
    for j in range(9):
        tz = z + 0.17 + 0.214 * j
        for a in range(3):
            rod(
                "steel",
                (x, y, tz),
                (x + 0.553 * m.cos(a * m.tau / 3), y + 0.553 * m.sin(a * m.tau / 3), tz),
                0.025,
                7,
            )
    box("nickel", x + 0.629, y - 0.177, z + 1.06, 0.165, 0.29, 0.298)
    box("teal", x + 0.629, y - 0.33, z + 1.09, 0.106, 0.019, 0.136)


def rector():
    z = level
    bay = 15 * FT
    tile = 0.1524
    layer("07 | Dual Contracts tilework")
    for sign in BOTH:
        look = "W" if sign > 0 else "E"
        xx = sign * wall
        box("concrete", xx + 0.12 * sign, 0, z + 1.51, 0.24, 2 * half, 3.056)
        rect("china", xx - sign * 0.004, 0, z + 1.524, 2 * half, 3.048, look, (half / (4 * tile), 2.5))
        box("charcoal", xx - 0.019 * sign, 0, z + 0.128, 0.044, 2 * half, 0.256)
        box("woodtrim", xx - 0.029 * sign, 0, z + 0.26, 0.045, 2 * half, 0.014)
        # 15' bays, original frieze, intermittent name and monogram tablets.
        for d in BOTH:
            rect(
                "trim",
                xx - sign * 0.011,
                d * (half + 16.5 * bay) / 2,
                z + 2.756,
                half - 16.5 * bay,
                0.48,
                look,
            )
        for j in range(-16, 17):
            y = bay * j
            rect("monogram" if j % 2 == 0 else "trim", xx - sign * 0.011, y, z + 2.756, bay, 0.48, look)
            if j % 2 == 0 and j % 3 != 1:
                rect("sage", xx - sign * 0.009, y, z + 1.38, 0.9144, 2.273, look, (0.75, 1.86))
            if j % 3 == 1:
                rect("tablet", xx - sign * 0.019, y, z + 1.89, 3.3528, 0.762, look)
        box("iron", xx - 0.017 * sign, 0, z + 3.022, 0.08, 2 * half, 0.065)
        flush("Glazed tile and mosaic " + ("uptown" if sign > 0 else "downtown"))
    layer("08 | Painted posts")
    box("paint", 0, 0, 1.476, 0.352, 0.35, 2.952)
    for d in BOTH:
        box("paint", 0, d * 0.171, 1.473, 0.385, 0.021, 2.946)
        box("blackgreen", d * 0.177, 0, 1.391, 0.006, 0.009, 2.78)
        for j in range(3):
            for f in BOTH:
                rod(
                    "paint",
                    (f * 0.123, d * 0.178, 2.643 + j * 0.069),
                    (f * 0.123, d * 0.194, 2.643 + j * 0.069),
                    0.018,
                    7,
                )
        rect("rc", 0, d * 0.185, 1.918, 0.338, 0.343, "N" if d > 0 else "S")
    box("railseat", 0, 0, 0.022, 0.395, 0.396, 0.044)
    box("paint", 0, 0, 2.91, 0.488, 0.476, 0.095)
    box("iron", 0, 0, 3.005, 0.48, 0.578, 0.096)
    col = prototype("Riveted post")
    for sign in BOTH:
        cx = (edge + 1.187) * sign
        layer("08 | Painted posts")
        for j in range(-16, 17):
            if (sign == 1 and j in [16, -16]) or (sign == -1 and abs(j) == 16):
                continue
            instance(col, cx, j * bay, z)
        box("paint", cx, 0, z + 2.92, 0.293, half * 2, 0.24)
        box("blackgreen", cx, 0, z + 3.045, 0.424, half * 2, 0.039)
        box("paint", cx, 0, z + 2.8, 0.388, half * 2, 0.042)
        # Surface mounted services and twin tube fixtures follow the colonnade.
        for j in range(3):
            box("iron", cx + sign * (0.31 + j * 0.091), 0, z + 2.956, 0.044, 2 * half, 0.065)
        box("burgundy", cx - 0.296 * sign, 0, z + 2.91, 0.088, half * 2, 0.088)
        for j in range(-16, 17):
            y = j * bay
            box("iron", cx + 0.361 * sign, y, z + 2.74, 0.374, 0.076, 0.059)
            box("iron", cx - 0.287 * sign, y, z + 2.92, 0.154, 0.059, 0.14)
            for k in BOTH:
                yy = y + 1.14 * k
                xx = cx + 0.373 * sign
                box("silver", xx, yy, z + 2.805, 0.237, 2.215, 0.137)
                for d in BOTH:
                    box("lamp", xx + d * 0.05, yy, z + 2.719, 0.037, 2.166, 0.041)
                    box("nickel", xx, yy + d * 1.092, z + 2.751, 0.239, 0.051, 0.157)
        flush("Rector lintel and fixtures")
        layer("09 | Seating")
        for j in [-11, -5, 1, 7, 13] if sign > 0 else [-11, -5, 7, 13]:
            y = j * bay
            bench(sign * (wall - 0.357), y, sign)
            bin_at(sign * (wall - 0.391), y + 1.99)
        flush("Oak benches and litter bins")
        layer("10 | Street stairs and control areas")
        for d in BOTH:
            y = d * bay * 14
            xx = sign * (wall - 1.11)
            box("iron", xx, y, z + 2.691, 2.245, 0.071, 0.047)
            wayfinding(xx, y, d, "rector" if d > 0 else "edgar")
            # Platform level control areas at both southern ends and at the NW end.
            if d < 0 or sign < 0:
                iron_gate(sign * (edge + 1.72), d * 67.54)
                # Adjacent walk-through exit lane, clear of the rotor.
                box("blackgreen", sign * (wall - .57), d * 67.54, z + 2.19, 1.14, .21, .19)
                box("globe", sign * (wall - .56), d * 67.54, z + 2.092, .29, .16, .025)
            stairs(sign * (wall - 1.025), (66.42 if d > 0 and sign > 0 else d * 68.93), d, 1.902, 21)
            if sign > 0 and d > 0:
                # The north end neck beside utility rooms is only 38 inches.
                x = sign * (edge + 38 * INCH)
                box("charcoal", (x + xx + 1.11) * 0.5, 75.63, z + 1.501, wall - x, 5.678, 3.0)
                for sy in [74.9, 77.24]:
                    door(x, sy, 1)
            else:
                for side in BOTH:
                    box(
                        "paint",
                        sign * (wall - 1.025) + side * 0.925,
                        d * 74.41,
                        z + 1.436,
                        0.147,
                        0.165,
                        2.872,
                    )
            for k in range(10):
                box(
                    "iron",
                    sign * (edge + 0.07 + k * 0.108),
                    d * (half - 0.04),
                    z + 0.574,
                    0.038,
                    0.06,
                    1.148,
                )
            box("iron", sign * (edge + 0.55), d * (half - 0.04), z + 1.149, 1.13, 0.061, 0.076)
        if sign < 0:
            # Pair facing each other at the downtown-only central exit.
            for d in BOTH:
                stairs(-wall + 0.831, 9.144 - d * 7.406, d, 1.53, 21, landing=False)
                wayfinding(-wall + 1.11, 9.144 - d * 8.52, d, "rector" if d > 0 else "edgar")
                box("iron", -wall + 1.11, 9.144 - d * 8.52, z + 2.69, 2.24, 0.088, 0.117)
        flush("Stairways and full height gates")


def escalator(x,s,d,count,total_rise):
    """Station escalator form: comb plates, channel treads and steel skirt."""
    width = 1.14
    tread = .286
    rise = total_rise/count
    end = s + d*count*tread
    top = level + rise*count
    left,right = x-width/2,x+width/2
    a,c = s-d*.18,end-d*.18
    face("dark",[(left,a,level),(right,a,level),(right,c,top),(left,c,top)],reverse=d<0)
    proxy = flush("Walk slope")
    proxy.hide_render = True
    for i in range(count):
        y = s+d*(i+.5)*tread
        z = level+(i+1)*rise
        box("iron",x,y,z-.071,width-.024,tread-.009,.142)
        box("dark",x,y,z-.006,width-.024,tread-.003,.014)
        for line in range(-5,6):
            box("nickel",x+line*.086,y,z+.002,.012,tread-.026,.004)
        box("yellow",x,y-d*.124,z+.003,width-.012,.026,.005)
    flush("Visual treads")
    def returns(y, z, outward):
        # The rubber belt dips back into the rounded newel at each landing.
        return [
            (y + outward*(.31 + .17*m.sin(k*m.pi/16)),
             z + .92 - .17*(1-m.cos(k*m.pi/16)), z+.04)
            for k in range(9)
        ]

    points = [*reversed(returns(s,level,-d)),(s,level+.92,level+.04),
              (end,top+.92,top+.04),*returns(end,top,d)]
    if d<0:
        points.reverse()
    for sign in BOTH:
        xx = x+sign*(width*.5+.045)
        left, right = xx-.043, xx+.043
        for (a,ha,lo_a),(c,hc,lo_c) in itertools.pairwise(points):
            za,zc = ha-.037,hc-.037
            for edge,flip in ((left,True),(right,False)):
                face("silver",[(edge,a,lo_a),(edge,c,lo_c),(edge,c,zc),(edge,a,za)],
                     abs(c-a), .84, reverse=flip)
            face("steel",[(left,a,za),(right,a,za),(right,c,zc),(left,c,zc)])
            face("iron",[(left,a,lo_a),(left,c,lo_c),(right,c,lo_c),(right,a,lo_a)])
            rod("rubber",(xx,a,ha),(xx,c,hc),.045,12)
        for (y,height,lo),flip in ((points[0],False),(points[-1],True)):
            face("silver",[(left,y,lo),(right,y,lo),(right,y,height-.026),(left,y,height-.026)],reverse=flip)
    for y,z in [(s-d*.21,level),(end+d*.12,top)]:
        box("nickel",x,y,z-.014,width-.016,.27,.028)
        for sign in BOTH:
            box("yellow",x+sign*width*.44,y,z+.004,.057,.27,.010)
    flush("Escalator skirts and landings")


def ferry():
    z = level
    layer("07 | Terminal cladding")
    for s in BOTH:
        look = "W" if s > 0 else "E"
        xx = wall * s
        # Gloss white modules with recessed black reveals and the red slash band.
        n = round(2 * throat / 1.2192)
        step = 2 * throat / n
        for i in range(n):
            y = (i + 0.5) * step - throat
            # The panel boxes follow chord endpoints, so use a separate face for print.
            x = xx - s * 0.002
            if i % 7 == 3:
                rect("south", x - s * 0.003, y, z + 1.22, step * 0.997, 0.56, look)
            rect("stripe", x - s * 0.003, y, z + 0.493, step, 0.222, look)
        strip("dark", xx + 0.123 * s, -throat, throat, 2.073, 0.245, 1, 5.02)
        for i in range(1, 7):
            mid = z + 1.22 + (i - 3) * 0.612
            strip("enamel", xx + 0.073 * s, -throat, throat, mid, 0.147, 1.2192, 0.578)
        flush("South Ferry panel wall")
    layer("08 | White piers")
    for s in BOTH:
        rect("sf", 0, 0.412 * s, 1.702, 0.349, 0.351, "N" if s > 0 else "S")
        rect("sf", s * 0.412, 0, 1.702, 0.349, 0.351, "E" if s > 0 else "W")
        box("nickel", 0, s * 0.457, 2.271, 0.398, 0.156, 0.072)
        box("lamp", 0, s * 0.466, 2.337, 0.38, 0.118, 0.049)
    box("china", 0, 0, 1.693, 0.815, 0.815, 3.386)
    box("rose", 0, 0, 0.082, 0.845, 0.845, 0.164)
    box("steel", 0, 0, 3.395, 0.828, 0.828, 0.044)
    pier = prototype("South Ferry ceramic pier")
    for i in range(-13, 14):
        y = i * 6.096
        if any(a <= y <= b for a, b in blocked):
            continue
        instance(pier, 0, y, z)
    layer("09 | Seating")
    for y in [-39.61, -15.24, 9.144, 27.43, 57.912]:
        bench(0, y, 1)
        bin_at(0, y + 2.035)
    flush("Stainless benches")
    layer("10 | Passenger circulation")
    for y, d, key in [(-45,-1,"plaza"),(-7,1,"middle"),(39,1,"battery")]:
        count, rise = levels.flight(key)
        stairs(0,y,d,2.334,count,rise=rise/count)
        paired = key!="middle"
        if paired:
            escalator(-2.035,y,d,count,rise)
        for side in BOTH:
            if paired and side < 0:
                continue
            x = side * 1.479
            box("china", x, y + d * 0.356, z + 1.617, 0.61, 0.725, 3.234)
            box("rose", x, y + d * 0.356, z + 0.086, 0.626, 0.747, 0.172)
            rect("sf", x, y - 0.012 * d, z + 1.727, 0.314, 0.322, "S" if d == 1 else "N")
            box("steel", x, y + 2.92 * d, z + 2.977, 0.105, 5.66, 0.102)
            box("steel", x, y + 5.68 * d, z + 1.506, 0.126, 0.132, 3.012)
            # Direction boards cantilever off the tiled jambs.
            box("nickel", side * 2.503, y + 0.32 * d, z + 2.686, 2.092, 0.075, 0.096)
            wayfinding(side * 2.661, y + 0.32 * d, d, "park" if d == 1 else "ferry")
    flush("Open riser stairs")
    # Lift shaft with brushed split doors.
    y = 19.81
    box("enamel", 0, y, z + 1.679, 2.56, 2.49, 3.358)
    for s in BOTH:
        box("steel", 0, y + s * 1.258, z + 1.151, 1.62, 0.078, 2.301)
        box("black", 0, y + s * 1.297, z + 1.075, 1.428, 0.034, 2.15)
        for d in BOTH:
            box("silver", d * 0.349, y + s * 1.316, z + 1.064, 0.685, 0.033, 2.128)
            box("nickel", d * 0.673, y + s * 1.341, z + 1.064, 0.021, 0.027, 2.128)
        box("black", 0, y + s * 1.302, z + 2.231, 0.392, 0.026, 0.107)
        box("signal", 0, y + s * 1.32, z + 2.231, 0.122, 0.021, 0.033)
        box("steel", 0.975, y + s * 1.262, z + 1.087, 0.161, 0.038, 0.39)
        rod("black", (0.975, y + s * 1.279, z + 1.088), (0.975, y + s * 1.292, z + 1.088), 0.037)
        box("rose", s * 1.28, y, z + 0.088, 0.046, 2.5, 0.176)
    flush("Lift")
    layer("11 | Operations")
    for sign in BOTH:
        xx = sign * (edge - 56 * INCH)
        room = abs(xx)
        # Split cladding at arc stations so the block follows the platform.
        for cy, length in [(-77.35, 21.8), (76.7, 16.0)]:
            a = cy - length / 2
            b = cy + length / 2
            if sign == 1:
                strip("enamel", 0, a, b, z + 1.65, room * 2, 1.2192, 3.3)
                for d in BOTH:
                    box("dark", 0, cy + d * (length * 0.5 + 0.021), z + 2.44, 2.02, 0.049, 0.54)
                    rect(
                        "uptown",
                        0,
                        cy + d * (length * 0.5 + 0.051),
                        z + 2.44,
                        2.0,
                        0.49,
                        "N" if d == 1 else "S",
                    )
            strip("rose", xx, a, b, z + 0.082, 0.042, 1.2192, 0.164)
            for sy in [a + 2.38, b - 3.1]:
                door(xx, sy, -sign)
            for sy in [a + 0.55, b - 0.55]:
                box("china", xx, sy, z + 1.645, 0.124, 0.502, 3.29)
            if cy > 0:
                for j in range(6):
                    sy = cy + (j - 2.5) * 1.193
                    box("steel", xx, sy, z + 1.737, 0.124, 1.2, 1.595)
                    box("glass", xx + sign * 0.068, sy, z + 1.738, 0.044, 1.121, 1.503)
                    box("aluminium", xx + sign * 0.097, sy, z + 2.193, 0.046, 1.124, 0.043)
        flush("Control room and services")
    layer("12 | Bumpers and stop lights")
    strip("enamel", 0, -throat - 0.2, -throat, 2.12, 2 * outer, 1.2, 5.046)
    for s in BOTH:
        cx = track * s
        y = -half - 2.51
        for side in BOTH:
            xx = cx + side * (GAUGE + HEAD) / 2
            box("iron", xx, y, 0.058, 0.176, 2.38, 0.115)
            for d in BOTH:
                beam("yellow", (xx, y + 1.06 * d, 0.095), (cx + side * 0.259, y, 0.864), 0.128, 0.168)
                box("railseat", xx, y + 1.005 * d, 0.15, 0.206, 0.206, 0.095)
            box("yellow", cx + side * 0.261, y, 0.867, 0.166, 0.478, 0.203)
        box("yellow", cx, y, 0.859, 0.701, 0.453, 0.245)
        box("iron", cx, y + 0.25, 0.84, 0.404, 0.102, 0.124)
        xx = s * (wall - 0.357)
        yy = -half + 4.3
        rod("nickel", (xx, yy, -0.05), (xx, yy, 1.853), 0.048)
        box("iron", xx, yy, 1.799, 0.288, 0.217, 0.55)
        for h in (1.686, 1.923):
            for k, rad, dy in [("black", 0.097, 0.174), ("red", 0.063, 0.19)]:
                rod(k, (xx, yy + 0.096, h), (xx, yy + dy, h), rad, 16)
        # Platform-end steel railing.
        for j in range(6):
            x = s * (0.098 + 0.72 * j)
            rod("steel", (x, -half, z), (x, -half, z + 1.18), 0.033)
        for h in (0.28, 0.72, 1.17):
            rod("steel", (0, -half, z + h), (s * 3.695, -half, z + h), 0.033)
        for j in range(4):
            x = s * (0.68 + j * 0.99)
            rod("steel", (x, half, z), (x, half, z + 1.16), 0.024)
        for h in (0.48, 1.16):
            rod("steel", (s * 0.68, half, z + h), (s * 3.67, half, z + h), 0.025)
    flush("End of line")


def poster(x, y, sign, key):
    # sign points from the walking surface towards its wall.
    z = level + 1.414
    look = "W" if sign == 1 else "E"
    box("iron", x - sign * 0.05, y, z, 0.082, 1.176, 1.59)
    box("aluminium", x - sign * 0.093, y, z, 0.017, 1.13, 1.55)
    rect(key, x - sign * 0.11, y, z, 1.084, 1.491, look)
    for d in BOTH:
        box("black", x - sign * 0.114, y + 0.551 * d, z, 0.013, 0.012, 1.534)
        box("black", x - sign * 0.114, y, z + 0.755 * d, 0.013, 1.112, 0.018)


def help_point(x, y, sign):
    z = level
    look = "E" if sign == 1 else "W"
    rod("aluminium", (x, y, z + 0.25), (x, y, z + 2.011), 0.134, 12)
    rod("blue", (x, y, z + 2.011), (x, y, z + 2.417), 0.136, 12)
    rod("steel", (x, y, z + 2.417), (x, y, z + 2.452), 0.137, 12)
    for ht in (0.615, 1.936, 2.284):
        box("nickel", x - 0.09 * sign, y, z + ht, 0.186, 0.139, 0.111)
    box("ivory", x + 0.087 * sign, y, z + 1.316, 0.11, 0.235, 0.555)
    rect("help", x + 0.145 * sign, y, z + 1.316, 0.228, 0.535, look)
    for ht, key in [(1.112, "teal"), (1.245, "burgundy")]:
        rod(key, (x + 0.144 * sign, y, z + ht), (x + 0.16 * sign, y, z + ht), 0.033, 12)


def details():
    layer("13 | Rider information")
    if sf:
        for j in [-5, 2, 9]:
            y = j * 6.096
            help_point(0.542, y, 1)
        for side in BOTH:
            for i, cy in enumerate((-80.1, -74.7)):
                poster(side * (edge - 56 * INCH), cy, -side, "diagram" if i == 0 else ("advert_1" if side<0 else "advert_2"))
        for d in BOTH:
            for y in [-49.8, -0.1, 36.3, 60.8]:
                x = (wall - 0.059) * d
                box("blackgreen", x, y, 1.998, 0.137, 0.073, 4.87)
                for z in (0.48, 2.35, 3.8):
                    box("iron", x, y, z, 0.174, 0.098, 0.067)
        flush("South Ferry information")
    else:
        for side in BOTH:
            for j in [-12, -6, 6, 12]:
                help_point(side * (edge + 1.492), j * 15 * FT, side)
            for i, j in enumerate([-13, -9, -7, -3, -1, 3, 5, 9, 11]):
                if side < 0 and j == 3:
                    continue
                if j % 3 != 1:
                    poster(side * wall, j * 15 * FT, side, "diagram" if i % 2 == 0 else f"advert_{((0 if side<0 else 3)+i//2)%6}")
            # Lateral fixings for conduit, weathered utility boxes and the sign band.
            for j in (-12, -6, 0, 6, 12):
                y = j * 15 * FT + 1.23
                x = side * wall
                box("railseat", x - side * 0.056, y, level + 1.46, 0.126, 0.305, 0.485)
                box("paint", x - side * 0.119, y, level + 1.46, 0.026, 0.29, 0.446)
                box("silver", x - side * 0.136, y, level + 1.46, 0.012, 0.162, 0.065)
                rod(
                    "nickel",
                    (x - side * 0.064, y, level + 1.69),
                    (x - side * 0.064, y, level + 3.03),
                    0.023,
                )
            for k in range(-16, 17):
                xx = (edge + 1.187) * side
                y = k * 15 * FT
                if abs(k) < 16:
                    # Post cap plates and exposed bolts.
                    for d in BOTH:
                        box("paint", xx, y + d * 0.191, level + 2.572, 0.342, 0.038, 0.306)
                        for sx in BOTH:
                            for h in (2.487, 2.636):
                                rod(
                                    "blackgreen",
                                    (xx + sx * 0.105, y + d * 0.205, level + h),
                                    (xx + sx * 0.105, y + d * 0.225, level + h),
                                    0.021,
                                    6,
                                )
            flush("Help points and frames")
        layer("05 | Inter-track steelwork")
        for i in range(-6, 7):
            y = i * 12.8
            for d in BOTH:
                beam("iron", (0, y, 2.754), (0, y + d * 0.845, 3.548), 0.097, 0.125)
                for h in (1.061, 1.257, 2.982):
                    rod("railseat", (0, y, h), (0.161 * d, y, h), 0.035, 6)
        flush("Riveted central braces")


def save_scene():
    bpy.context.view_layer.update()
    bpy.ops.file.pack_all()
    bpy.context.scene.name = title
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.length_unit = "METERS"
    bpy.context.scene["gauge_mm"] = 1435
    bpy.context.scene["rail_top_m"] = 0.0
    bpy.context.scene["station_length_m"] = 2 * half
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            sp = area.spaces.active
            sp.overlay.show_overlays = False
            sp.shading.type = "SOLID"
            sp.shading.color_type = "TEXTURE"
            sp.shading.show_cavity = True
            sp.shading.cavity_type = "BOTH"
            sp.region_3d.view_distance = 19
            sp.region_3d.view_location = (0, 0, 1.34)
            sp.region_3d.view_rotation = Vector((0.4, 1, -0.45)).to_track_quat("-Z", "Y")
    print(
        title, len(bpy.context.scene.objects), sum(len(o.data.polygons) for o in bpy.context.scene.objects)
    )
    for ob in bpy.context.scene.objects:
        assert all(abs(n - 1) < 1e-5 for n in ob.scale)
        assert not ob.data.validate(), ob.name
    if "BLENDER_SKILLS" in __import__("os").environ:
        skill_root = Path(__import__("os").environ["BLENDER_SKILLS"])
        sys.path.extend([str(skill_root / s / "scripts") for s in ("blender-asset-qa", "blender-game-optimization")])
        import mesh_stats, qa_check
        names = [obj.name for obj in bpy.context.scene.objects if obj.name.startswith("GEO-")]
        stats = mesh_stats.run(objects=names, budget="pc")
        unique = {obj.data: obj.name for obj in bpy.context.scene.objects}
        qa = qa_check.run(objects=list(unique.values()), profile="game", max_tris=300000, eps=.0002, tol=.022)
        print(title, stats["total_tris"], "triangles; QA", len(qa["errors"]), qa["errors"], qa["warnings"][:2])
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE / (title + ".blend")), compress=True)
    bpy.ops.export_scene.gltf(
        filepath=str(DST / (title + ".glb")),
        export_format="GLB",
        export_yup=True,
        export_animations=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_apply=False,
        export_cameras=False,
        export_lights=False,
        export_tangents=False,
    )


for title, sf in [("south_ferry", True), ("rector_st", False)]:
    if "--" in sys.argv and title not in sys.argv[sys.argv.index("--") + 1 :]:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    palette = {}
    groups = {}
    verts = []
    faces = []
    uvs = []
    mats = []
    blocked = [(-92, -43), (-8, 1), (18, 22), (38, 52), (67, 91)]
    set_track()
    trackwork()
    slabs()
    if sf:
        ferry()
    else:
        rector()
    details()
    architecture.build(sys.modules[__name__])
    south_seals.build(sys.modules[__name__])
    rector_seals.build(sys.modules[__name__])
    save_scene()
