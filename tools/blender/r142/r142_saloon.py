"""Passenger fittings for the Bombardier R142. Coordinates are metres from railhead.

References: NYCT equipment sheet (nycsubway.org/img/cars/sheet-r142.jpg); Antenna
Design, R142/R142A; MTA 20-Year Needs Assessment, PDF p. 27; Commons files
R142_interior.jpg and R142NYCSubwayCarInterior.JPG. Photos are references only.
The interior fit, cab part detailing and individual bench widths are approximations.
"""

from math import cos,pi,sin
from mathutils import Vector

from r142_geometry import Panels


def _molded_bank(name,side,begin,end,material):
    # The unbucketed R142 bench rolls through its lip and back in one shell.
    profile = [
        (.809,.377),(.779,.387),(.761,.406),(.756,.429),(.765,.452),
        (.783,.465),(.824,.468),(.908,.448),(.988,.453),(1.064,.486),
        (1.108,.530),(1.147,.610),(1.171,.716),(1.183,.819),
        (1.196,.881),(1.221,.891),(1.235,.876),(1.232,.814),
        (1.219,.688),(1.195,.546),(1.155,.467),(1.088,.414),(1.020,.383),
    ]
    notch = .014
    strips = [(begin,.91),(begin+.006,.972),(begin+notch,1.0),
              (end-notch,1.0),(end-.006,.972),(end,.91)]
    rings = [[(side*(.995+(x-.995)*t),y,FLOOR+.606+(z-.606)*t) for x,z in profile]
             for y,t in strips]
    shell = Panels()
    shell.add(list(reversed(rings[0])),"Seal")
    for first,second in zip(rings,rings[1:]):
        for i in range(len(profile)):
            j=(i+1)%len(profile)
            shell.add([first[i],first[j],second[j],second[i]],"Molding")
    shell.add(rings[-1],"Seal")
    result = shell.make(name,[material],make_outer=True)
    for polygon in result.data.polygons:
        polygon.use_smooth = len(polygon.vertices)==4
    return result


def _continuous_tube(name,coords,radius,material):
    original = [Vector(p) for p in coords]
    points = [original[0]]
    for i in range(1,len(original)-1):
        a,b,c = original[i-1:i+2]
        cut = min((b-a).length,(c-b).length,.091)*.32
        p = b+(a-b).normalized()*cut
        q = b+(c-b).normalized()*cut
        points.extend((p,(p+2*b+q)*.25,q))
    points.append(original[-1])
    rounds = []
    basis = None
    for i,point in enumerate(points):
        tangent = (points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
        if basis is None:
            base = Vector((0,0,1)) if abs(tangent.z)<.90 else Vector((1,0,0))
            basis = tangent.cross(base).normalized()
        basis = (basis-tangent*basis.dot(tangent)).normalized()
        along = tangent.cross(basis).normalized()
        rounds.append([point+radius*(basis*cos(2*pi*j/12)+along*sin(2*pi*j/12)) for j in range(12)])
    pipe = Panels()
    pipe.add(list(reversed(rounds[0])),"Cap")
    for first,second in zip(rounds,rounds[1:]):
        for i in range(12):
            j = (i+1)%12
            pipe.add([first[i],first[j],second[j],second[i]],"Tube")
    pipe.add(rounds[-1],"Cap")
    result = pipe.make(name,[material],make_outer=True)
    for polygon in result.data.polygons:
        polygon.use_smooth = len(polygon.vertices)==4
    return result


FLOOR = 1.13665
HIGH = 3.28295
LOW = 3.15595
CAB = 6.28
DOOR_HALF = 1.3716 / 2
WALL = 1.245
RODS = 12


def build(kind, tier, doors, box, cyl, mat):
    """Add seats, rails, ceiling fittings and the A-car cab partition."""
    tier = str(tier).lower()
    if tier == "far":
        return
    near = tier == "near"
    a_car = str(kind).upper() == "A"
    seat_color = (.187,.276,.384,1) if near else (.241,.348,.449,1)
    seats = mat("R142 pale blue molded bench", seat_color, rough=.30 if near else .36)
    under = mat("R142 bench undershell", (.092, .106, .115, 1), rough=.53)
    steel = mat("R142 satin stainless grabs", (.58, .60, .61, 1), metal=.72, rough=.30)
    trim = mat("R142 ivory interior fittings", (.69, .69, .62, 1), rough=.47)
    seam = mat("R142 recess and ventilation dark", (.049, .053, .055, 1), rough=.69)
    lens = mat("R142 opal cove diffuser", (.91, .88, .75, 1), rough=.40, emission=.62)
    rod_vertices = RODS if near else 8

    def tube(name, points, radius, material=steel):
        if near and len(points)>2:
            _continuous_tube(name,points,radius,material)
            return
        for i, (start, end) in enumerate(zip(points, points[1:]), 1):
            cyl(f"{name} {i}", start, end, radius, material, vertices=rod_vertices)

    def bench(name, side, begin, end, folding=False):
        length = end - begin
        mid = (begin + end) / 2
        if folding:
            box(f"{name} hinge mounting", (side * 1.191, mid, FLOOR+.46),
                (.085, length, .22), under, bevel=.016)
            box(f"{name} fold-up panel", (side * 1.113, mid, FLOOR+.63),
                (.080, length-.024, .316), seats, bevel=.033)
            if near:
                tube(f"{name} hinge", [(side*1.107,begin+.031,FLOOR+.474),
                     (side*1.107,end-.031,FLOOR+.474)], .018)
            return
        box(f"{name} cantilever casing", (side * 1.073, mid, FLOOR+.305),
            (.282, length-.035, .200), under, bevel=.046 if near else .023)
        if near:
            _molded_bank(f"{name} smooth molded fiberglass",side,begin,end,seats)
            return
        pan = box(f"{name} one-piece seat pan", (side * .997, mid, FLOOR+.427),
                  (.472, length, .079), seats, bevel=.022)
        pan.rotation_euler.y = side*.042
        back = box(f"{name} continuous back", (side * 1.165, mid, FLOOR+.666),
                   (.103, length, .438), seats, bevel=.026)
        back.rotation_euler.y = side*.156

    def screen(name, side, y):
        # The steel ladder screen at the seat end slopes up toward the wall.
        inside = side*.766
        outside = side*1.207
        tube(f"{name} inner curved stanchion", [
            (side*.863,y,FLOOR+.379), (inside,y,FLOOR+.498), (inside,y,FLOOR+1.452),
            (side*.797,y,LOW-.23), (side*.892,y,LOW-.064),
        ] if near else [
            (side*.853,y,FLOOR+.389), (inside,y,FLOOR+.55), (inside,y,FLOOR+1.46),
            (side*.892,y,LOW-.064),
        ], .019)
        tube(f"{name} upper wrap", [(inside,y,FLOOR+1.114),
             (side*1.150,y,FLOOR+1.390), (outside,y,FLOOR+1.344)], .017)
        levels = (.556, .700, .845, .989) if near else (.577, .788, .999)
        for i, level in enumerate(levels, 1):
            tube(f"{name} raked rung {i}", [(inside,y,FLOOR+level),
                 (outside,y,FLOOR+level+.245)], .012)
        if near:
            box(f"{name} wall shoe", (outside, y, FLOOR+.847),
                (.040,.061,.477), steel, bevel=.016)

    passenger_min, passenger_max = -7.46, 6.19 if a_car else 7.46
    centers = {}
    for side in (-1, 1):
        ds = sorted(float(y) for y in doors[side])
        centers[side] = ds
        label = "left" if side < 0 else "right"
        for bay in range(len(ds)-1):
            begin = ds[bay] + DOOR_HALF + .095
            end = ds[bay+1] - DOOR_HALF - .095
            name = f"R142 {label} main bench {bay+1}"
            bench(name, side, begin, end)
            screen(f"{name} screen at rear",side,begin+.033)
            screen(f"{name} screen at front",side,end-.033)

        end_bays = [(passenger_min,ds[0]-DOOR_HALF-.11,False),
                    (ds[-1]+DOOR_HALF+.11,passenger_max,a_car)]
        for end_index, (begin,end,folding) in enumerate(end_bays):
            room = end - begin
            if room < .38:
                continue
            mid = (begin + end) / 2
            span = min(room, .625 if folding else (2.03 if room>1.72 else 1.085))
            if not folding:
                # Reserve the small end gap for the bulkhead, not by narrowing the door.
                begin, end = ((end-span,end) if end_index==0 else (begin,begin+span))
            else:
                begin, end = mid-span/2, mid+span/2
            label_end = "rear" if end_index==0 else "front"
            name = f"R142 {label} {label_end} {'flip-up seat' if folding else 'end bench'}"
            bench(name, side, begin, end, folding)
            if not folding:
                screen(f"{name} doorway screen",side,end-.032 if end_index==0 else begin+.032)

        y0, y1 = passenger_min+.16, passenger_max-.06
        tube(f"R142 {label} cove grab", [(side*.879,y0,LOW-.061),
             (side*.879,y1,LOW-.061)], .017)
        length = y1-y0
        count = round(length/1.26) if near else max(3,round(length/2.5))
        pitch = length / count
        for i in range(count):
            y = y0+(i+.5)*pitch
            box(f"R142 {label} cove hood {i+1}", (side*.992,y,LOW-.026),
                (.199,pitch-.027,.074), trim, bevel=.028 if near else .014)
            box(f"R142 {label} opal diffuser {i+1}", (side*.987,y,LOW-.069),
                (.152,pitch-.104,.026), lens, bevel=.011)
            if near and i%2==0:
                tube(f"R142 {label} cove grab hanger {i+1}", [
                    (side*.879,y,LOW-.061), (side*.879,y,HIGH-.05),
                ], .013)

    common_banks = [
        ((max(centers[-1][i],centers[1][i])+DOOR_HALF) +
         (min(centers[-1][i+1],centers[1][i+1])-DOOR_HALF))/2
        for i in range(2)
    ]
    tube("R142 longitudinal aisle grab", [(0,passenger_min+.35,HIGH-.152),
         (0,passenger_max-.36,HIGH-.152)], .016)
    for i, y in enumerate(common_banks,1):
        tube(f"R142 aisle pole {i}", [(0,y,FLOOR+.010),(0,y,HIGH-.152)], .019)
        if near:
            cyl(f"R142 pole floor ferrule {i}", (0,y,FLOOR+.002),(0,y,FLOOR+.033),
                .034, steel, vertices=12)
        for near_end in (-1,1):
            y_mount = y+near_end*.59
            tube(f"R142 central handrail stay {i} {near_end:+d}", [
                (0,y_mount,HIGH-.154),(0,y_mount,HIGH-.018),
            ], .014)
    for i,y in enumerate([passenger_min+1.23,*common_banks,passenger_max-1.11],1):
        cyl(f"R142 PA round housing {i}", (0,y,HIGH-.058),(0,y,HIGH-.013),
            .094, trim, vertices=16 if near else 10)
        if near:
            cyl(f"R142 PA grille face {i}", (0,y,HIGH-.062),(0,y,HIGH-.057),
                .071, seam, vertices=16)

    # The A-car operating cab spans the full width and is closed from the saloon.
    if a_car:
        door_half = .354
        side_w = WALL-door_half
        mid_z = (FLOOR+LOW)/2
        for side in (-1, 1):
            box(f"R142 cab bulkhead wing {side:+d}", (side*(door_half+side_w/2),CAB,mid_z),
                (side_w,.094,LOW-FLOOR), trim, bevel=.012 if near else .007)
        box("R142 cab top return",(0,CAB,(LOW+HIGH)/2),
            (WALL*2,.094,HIGH-LOW),trim,bevel=.008)
        box("R142 cab door reveal",(0,CAB-.008,mid_z),
            (door_half*2,.094,LOW-FLOOR),seam,bevel=.012)
        box("R142 closed cab door",(0,CAB-.064,FLOOR+.913),
            (.660,.046,1.805),steel,bevel=.021 if near else .010)
        box("R142 cab door header",(0,CAB-.04,LOW-.086),(.677,.068,.168),trim,bevel=.012)
        if near:
            box("R142 cab pull plate",(.255,CAB-.094,FLOOR+.952),
                (.095,.024,.193),under,bevel=.016)
            tube("R142 cab pull",[(.244,CAB-.121,FLOOR+.909),
                 (.244,CAB-.121,FLOOR+.998)],.014)
