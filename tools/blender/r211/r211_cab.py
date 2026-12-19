"""R211A end faces. X lateral; Y toward the A cab; Z from railhead."""

import math

import bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt


SHELL_END = 8.97
EDGE = 1.492
OUTLINE = [
    (-EDGE, 1.09), (EDGE, 1.09), (EDGE, 3.255), (1.485, 3.36),
    (1.427, 3.50), (1.30, 3.592), (1.05, 3.642), (.65, 3.661),
    (0, 3.6652), (-.65, 3.661), (-1.05, 3.642), (-1.30, 3.592),
    (-1.427, 3.50), (-1.485, 3.36), (-EDGE, 3.255),
]
MASK = [
    (-.70, 1.29), (.70, 1.29), (.85, 1.52), (1.24, 1.94),
    (1.36, 2.19), (1.382, 3.27), (1.344, 3.416), (1.19, 3.527),
    (.83, 3.600), (.41, 3.626), (0, 3.631), (-.41, 3.626),
    (-.83, 3.600), (-1.19, 3.527), (-1.344, 3.416), (-1.382, 3.27),
    (-1.36, 2.19), (-1.24, 1.94), (-.85, 1.52),
]
GLASS_CAB_LEFT = [
    (.433, 2.228), (.480, 2.163), (1.107, 2.163), (1.218, 2.229),
    (1.257, 3.279), (1.234, 3.381), (1.157, 3.458), (.967, 3.527),
    (.551, 3.552), (.461, 3.522), (.436, 3.443),
]
FONT = {
    "2": ("01110", "10001", "00001", "00010", "00100", "01000", "11111"),
    "0": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "01000", "01000", "01000"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
}


def rounded(cx, cz, width, height, radius):
    out = []
    for dx, dz, angle in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(5):
            phi = math.radians(angle + 22.5 * k)
            out.append((cx + dx * (width / 2 - radius) + radius * math.cos(phi),
                        cz + dz * (height / 2 - radius) + radius * math.sin(phi)))
    return out


def circle(cx, cz, radius, sides=32):
    return [(cx + radius * math.cos(math.tau * i / sides),
             cz + radius * math.sin(math.tau * i / sides)) for i in range(sides)]


def scaled(poly, amount):
    x = sum(v[0] for v in poly) / len(poly)
    z = sum(v[1] for v in poly) / len(poly)
    return [(x + (px - x) * amount, z + (pz - z) * amount) for px, pz in poly]


def inside(x, z, polygon):
    hit = False
    for (ax, az), (bx, bz) in zip(polygon, polygon[1:] + polygon[:1]):
        if (az > z) != (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az):
            hit = not hit
    return hit


def mesh(name, verts, faces, material):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    return obj


def sheet(name, outer, holes, depth, side, material, thickness=0):
    # The constrained edges preserve rounded apertures without covering the glass.
    points, boundary = [], []
    for loop in [outer, *holes]:
        start = len(points)
        points += [Vector(p) for p in loop]
        boundary += [(start + i, start + (i + 1) % len(loop)) for i in range(len(loop))]
    verts, _, triangles, _, _, _ = delaunay_2d_cdt(points, boundary, [], 0, 1e-6)
    coords = [(v.x, side * depth(v.x, v.y), v.y) for v in verts]
    faces = []
    for tr in triangles:
        x = sum(verts[i].x for i in tr) / len(tr)
        z = sum(verts[i].y for i in tr) / len(tr)
        if not inside(x, z, outer) or any(inside(x, z, hole) for hole in holes):
            continue
        a, b, c = [verts[i] for i in tr[:3]]
        signed_area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        faces.append(tuple(reversed(tr)) if signed_area * side > 0 else tuple(tr))
    if thickness:
        n = len(coords)
        coords += [(x, y - side * thickness, z) for x, y, z in coords]
        top_faces = faces[:]
        faces += [tuple(i + n for i in reversed(tr)) for tr in top_faces]
        edge_count = {}
        for face in top_faces:
            for a, b in zip(face, face[1:] + face[:1]):
                key = (min(a, b), max(a, b))
                if key in edge_count:
                    edge_count[key] = None
                else:
                    edge_count[key] = (a, b)
        faces += [(b, a, a+n, b+n) for edge in edge_count.values() if edge for a, b in [edge]]
    return mesh(name, coords, faces, material)


def front(x, z):
    lateral = max(0.0, 1.0 - (x / EDGE) ** 2)
    crown = max(0.0, min(1.0, (3.6652 - z) / .16))
    return SHELL_END + .026 * lateral * crown


def inset(depth, delta):
    return lambda x, z: depth(x, z) + delta


def glaze(prefix, aperture, depth, side, gasket, glass):
    rim_inside = scaled(aperture, .88)
    sheet(prefix + "_Gasket", aperture, [rim_inside], inset(depth, .002),
          side, gasket, .013)
    sheet(prefix + "_Glass", rim_inside, [], inset(depth, -.010),
          side, glass)


def slot(p, q, thickness):
    dx, dz = q[0] - p[0], q[1] - p[1]
    h = math.hypot(dx, dz)
    u, v = -dz * thickness / (2 * h), dx * thickness / (2 * h)
    return [(p[0] - u, p[1] - v), (q[0] - u, q[1] - v),
            (q[0] + u, q[1] + v), (p[0] + u, p[1] + v)]


def destination(light):
    text = "207 ST"
    s = .012
    width = (len(text)*6 - 1)*s
    verts, polys = [], []
    for j, char in enumerate(text):
        for row, pattern in enumerate(FONT.get(char, ())):
            for col, value in enumerate(pattern):
                if value != "1":
                    continue
                x = width*.5 - (j*6+col)*s
                z = 3.437 + (3-row)*s
                w = .8*s
                start = len(verts)
                verts += [(x, 9.011, z), (x-w, 9.011, z),
                          (x-w, 9.011, z+w), (x, 9.011, z+w)]
                polys.append(tuple(range(start, start+4)))
    mesh("Cab_Destination_207_ST", verts, polys, light)


def front_end(box, cyl, materials):
    steel, navy, rubber, glass, black, light, route, sign = materials
    glass_left = GLASS_CAB_LEFT
    glass_right = [(-x, z) for x, z in reversed(glass_left)]
    door = rounded(0, 2.273, .772, 1.902, .063)
    center_glass = rounded(0, 2.682, .530, .930, .090)
    sheet("Cab_Silver_Perimeter", OUTLINE, [MASK], front, 1, steel, .023)
    sheet("Cab_Navy_Mask", MASK, [glass_left, glass_right, door], front, 1, navy, .026)
    sheet("Cab_Storm_Door_Seal", door, [scaled(door, .963)], inset(front, -.002), 1, rubber, .026)
    sheet("Cab_Storm_Door", scaled(door, .963), [center_glass], inset(front, -.005),
          1, navy, .020)
    glaze("Cab_Storm_Window", center_glass, inset(front, -.004), 1, rubber, glass)
    glaze("Cab_Left_Windscreen", glass_left, front, 1, rubber, glass)
    glaze("Cab_Right_Windscreen", glass_right, front, 1, rubber, glass)

    # The round route sign sits in front of the right-hand window as seen from outside.
    sheet("Cab_Route_Recess", circle(-.945, 2.87, .210), [], lambda x, z: 8.992, 1, black, .012)
    sheet("Cab_Route_Blue", circle(-.945, 2.87, .188), [], lambda x, z: 9.007, 1, route)
    for i, poly in enumerate((
        slot((-1.026, 2.758), (-.945, 2.987), .026),
        slot((-.864, 2.758), (-.945, 2.987), .026),
        slot((-.998, 2.842), (-.891, 2.842), .027),
    )):
        sheet(f"Cab_Route_A_{i}", poly, [], lambda x, z: 9.011 + i*.0002, 1, light)
    sheet("Cab_Destination_Housing", rounded(0,3.44,.69,.19,.031), [],
          lambda x, z: 9.004, 1, black, .010)
    destination(sign)

    for side in (-1, 1):
        p, q = (side*.812, 1.495), (side*1.249, 2.051)
        sheet(f"Cab_Headlight_Bezel_{side}", slot(p,q,.112), [], inset(front,.007), 1, rubber,.006)
        for t in (.11,.26,.41,.56,.71,.86):
            x = p[0] + (q[0] - p[0])*t
            z = p[1] + (q[1] - p[1])*t
            sheet(f"Cab_LED_{side}_{round(t*100)}",circle(x,z,.021,10),[],
                  inset(front,.011),1,light)
    for a,b,name in ((.845,.697,"Arm"),(.697,.628,"Blade")):
        z1,z2 = (2.244,3.035) if name=="Arm" else (3.019,3.470)
        cyl("Cab_Wiper_"+name,(a,front(a,z1)+.010,z1),(b,front(b,z2)+.010,z2),
            .006 if name=="Arm" else .008,rubber,8)
    cyl("Cab_Storm_Grab",(.262,9.004,1.81),(.262,9.004,2.035),.010,steel,10)
    box("Cab_Storm_Hinge_Upper",(-.337,8.998,2.985),(.044,.014,.077),steel,.004)
    box("Cab_Storm_Hinge_Lower",(-.337,8.998,1.480),(.044,.014,.077),steel,.004)
    bumper(box,1,steel,rubber)


def bumper(box, side, steel, rubber):
    box(f"End_Sill_{side}", (0,side*8.985,1.131),(2.83,.061,.092),rubber,.014)
    for z in (1.110,1.136,1.162):
        box(f"End_Anticlimber_{side}_{int(z*1000)}",(0,side*9.004,z),
            (2.75,.024,.012),steel,.003)


def closed_end_apertures():
    door_frame = rounded(0,2.237,.871,2.130,.092)
    windows = [
        rounded(-.749,2.674,.235,.760,.098),
        rounded(.749,2.674,.235,.760,.098),
    ]
    return [door_frame, *windows]


def closed_end(side, box, cyl, materials, add_steel=True):
    steel, navy, rubber, glass, black, light, route, sign = materials
    depth = lambda x, z: SHELL_END
    door_frame, *windows = closed_end_apertures()
    leaf = scaled(door_frame,.965)
    door_glass = rounded(0,2.681,.306,.805,.11)
    prefix = f"Closed_End_{side}"
    if add_steel:
        sheet(prefix+"_Steel", OUTLINE, [door_frame,*windows], depth, side, steel,.061)
    sheet(prefix+"_Door_Gasket",door_frame,[leaf],inset(depth,-.004),side,rubber,.035)
    sheet(prefix+"_Door",leaf,[door_glass],inset(depth,-.015),side,steel,.033)
    glaze(prefix+"_Door_Window", door_glass,inset(depth,-.015),side,rubber,glass)
    for j, win in enumerate(windows):
        glaze(prefix+f"_Side_Window_{j}",win,depth,side,rubber,glass)
    for x in (-.566,.566):
        cyl(prefix+"_Grab",(x,side*8.995,1.771),(x,side*8.995,2.198),.015,steel,10)
    box(prefix+"_Door_Latch",(.351,side*8.969,1.975),(.063,.029,.087),steel,.006)
    bumper(box,side,steel,rubber)


def build(kind, box, cyl, mat):
    if kind not in {"A", "B"}:
        raise ValueError(f"Unknown R211A car kind: {kind!r}")
    steel = bpy.data.materials.get("Stainless")
    if steel is None:
        steel = mat("Stainless",(.56,.59,.63,1),metal=.71,rough=.33)
    materials = (
        steel,
        mat("Cab_Deep_Blue",(.017,.041,.105,1),metal=.16,rough=.31),
        mat("End_Rubber",(.018,.021,.024,1),rough=.70),
        mat("End_Glass",(.046,.070,.093,.37),rough=.15),
        mat("Cab_Display_Housing",(.014,.019,.027,1),metal=.10,rough=.39),
        mat("Cab_White_LED",(.83,.91,1,1),rough=.25,emission=1.2),
        mat("Cab_Route_Blue_LED",(.018,.22,.85,1),rough=.33,emission=.8),
        mat("Cab_Text_LED",(.16,.76,.98,1),rough=.33,emission=.8),
    )
    if kind == "A":
        front_end(box,cyl,materials)
    else:
        closed_end(1,box,cyl,materials)
    closed_end(-1,box,cyl,materials)
