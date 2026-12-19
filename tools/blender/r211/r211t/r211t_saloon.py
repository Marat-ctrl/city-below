"""R211T open-gangway passenger fittings (metres; X lateral, +Y cab).

MTA/Marc A. Hermann's R211T demonstration photos and 4300streetcar's
August 2025 soft-shell service photo inform the trim. Shared R211 seating
geometry is adapted for the open approach. No signage artwork is modeled.
"""
from math import cos, pi, sin

FLOOR = 1.1557
CEILING = 3.30
INNER_WALL = 1.42
SEAT_MOUNT_FACE = 1.326
GRAB_RADIUS = .03175 / 2.0
POLE_RADIUS = .0381 / 2.0
END = 8.97
CAB_BULKHEAD = 7.20
DOOR_HALF = 1.4732 / 2.0
DOOR_TOP = FLOOR + 1.905


def _mesh(name, coords, faces, material, smooth=False):
    import bpy
    import bmesh

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(coords, [], faces)
    editable = bmesh.new()
    editable.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(editable, faces=list(editable.faces))
    editable.to_mesh(mesh)
    editable.free()
    mesh.update()
    if smooth:
        for face in mesh.polygons:
            face.use_smooth = len(face.vertices) == 4
    mesh.materials.append(material)
    fitting = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(fitting)
    return fitting


def _tube(name, points, radius, material, normal=(0, 1, 0), closed=False, sides=8):
    from mathutils import Vector

    points = [Vector(co) for co in points]
    fixed = Vector(normal)
    count = len(points)
    coords = []
    faces = []
    for i, point in enumerate(points):
        if closed or 0 < i < count-1:
            tangent = ((point-points[i-1]).normalized() +
                       (points[(i+1) % count]-point).normalized()).normalized()
        elif i == 0:
            tangent = (points[1]-point).normalized()
        else:
            tangent = (point-points[-2]).normalized()
        across = fixed.cross(tangent).normalized()
        up = tangent.cross(across)
        for side in range(sides):
            angle = side * 2.0 * pi / sides
            coords.append(point + radius * (cos(angle)*across + sin(angle)*up))
    for ring in range(count if closed else count-1):
        first = ring*sides
        second = ((ring+1) % count)*sides
        for i in range(sides):
            j = (i+1) % sides
            faces.append((first+i,first+j,second+j,second+i))
    if not closed:
        faces.extend((tuple(reversed(range(sides))), tuple(range((count-1)*sides,count*sides))))
    return _mesh(name,coords,faces,material,smooth=True)


def _bench_pan(name, side, mid, width, material):
    # The return follows the seat, rolled front lip, sitting hollow and molded back.
    profile = [(.027,.382),(.065,.392),(.078,.565),(.041,.808),(.065,.854),(.109,.854),
               (.131,.819),(.154,.623),(.186,.510),(.244,.479),(.389,.451),(.494,.463),
               (.531,.493),(.561,.483),(.574,.451),(.555,.419),(.495,.393),(.354,.372),(.133,.363)]
    span = width*.5
    rings = [(-span,.008),(-span+.015,0),(span-.015,0),(span,.008)]
    count = len(profile)
    coords = [(side*(SEAT_MOUNT_FACE-depth-inset),mid+y,FLOOR+height-inset)
              for y,inset in rings for depth,height in profile]
    faces = [tuple(reversed(range(count)))]
    for ring in range(len(rings)-1):
        for i in range(count):
            j = (i+1) % count
            faces.append((ring*count+i,ring*count+j,(ring+1)*count+j,(ring+1)*count+i))
    faces.append(tuple(range((len(rings)-1)*count,len(rings)*count)))
    return _mesh(name,coords,faces,material,smooth=True)


def _seat_intervals(doors, saloon_min, saloon_max):
    gaps = []
    cursor = saloon_min + .095
    for door in sorted(doors):
        near = max(saloon_min,door-DOOR_HALF-.103)
        far = min(saloon_max,door+DOOR_HALF+.103)
        if near-cursor >= .65:
            gaps.append((cursor,near))
        cursor = max(cursor,far)
    if saloon_max-.10-cursor >= .65:
        gaps.append((cursor,saloon_max-.10))
    return gaps


def _divider(box, cyl, name, side, y, steel):
    def at(depth, height):
        return (side*(SEAT_MOUNT_FACE-depth),y,FLOOR+height)

    outline = [(.044,.54),(.047,.45),(.10,.409),(.49,.409),(.554,.448),(.58,.516),
               (.58,1.065),(.568,1.146),(.532,1.196),(.130,1.394),(.087,1.399),(.054,1.369)]
    _tube(name+"_loop", [at(depth,height) for depth,height in outline], GRAB_RADIUS, steel, closed=True, sides=8)
    for index in range(4):
        low = .54+index*.128
        cyl(name+f"_rail_{index+1}",at(.044,low+.204),at(.58,low),.011,steel,vertices=8)
    for height in (.57,1.25):
        box(name+f"_mount_{height:.2f}",(side*(SEAT_MOUNT_FACE-.022),y,FLOOR+height),(.043,.079,.065),steel)


def _bench(box, cyl, name, side, low, high, doors, palette, is_priority, is_flip_up):
    blue, yellow, steel, support = palette
    length = high-low
    center = (low+high)*.5
    seats = max(1,round((length-.09)/.465))
    pitch = (length-.080)/seats
    stand = (side*(SEAT_MOUNT_FACE-.202),center,FLOOR+(.398 if is_flip_up else .263))
    box(name+"_bracket",stand,(.398,length-.075,.083 if is_flip_up else .365),support,.012)
    if not is_flip_up:
        box(name+"_wall_mount",(side*(SEAT_MOUNT_FACE-.026),center,FLOOR+.481),(.051,length-.055,.202),steel,.008)
    if length>.76 and all(abs(center-door)>1.65 for door in doors):
        box(name+"_cantilever_mount",(side*(SEAT_MOUNT_FACE+.046),center,FLOOR+.318),
            (.109,.270,.133),support,.008)
    for i in range(seats):
        is_yellow = is_flip_up or (is_priority and i >= seats-2)
        mid = low+.04+(i+.50)*pitch
        _bench_pan(name+f"_seat_{i+1}",side,mid,pitch-.0015,yellow if is_yellow else blue)
        if is_flip_up:
            cyl(name+f"_hinge_{i+1}",
                (side*(SEAT_MOUNT_FACE-.102),mid-pitch*.42,FLOOR+.434),
                (side*(SEAT_MOUNT_FACE-.102),mid+pitch*.42,FLOOR+.434),.022,steel,vertices=8)
    for end, y in (("near",low+.024),("far",high-.024)):
        _divider(box,cyl,name+"_"+end,side,y,steel)


def _saloon_rails(box, cyl, bays, steel, bright, add_end_grabs=True):
    for i,(low,high) in enumerate(bays,1):
        length = high-low
        if length < 1.70:
            continue
        center = (low+high)*.50
        for side, flank in ((-1,"L"),(1,"R")):
            name = f"Saloon_grab_{flank}{i}"
            start = low+.18
            end = high-.18
            cyl(name+"_rack",(side*.86,start,FLOOR+1.7526),(side*.86,end,FLOOR+1.7526),GRAB_RADIUS,steel,vertices=10)
            for j,y in enumerate((start,end),1):
                _tube(name+f"_curve_{j}",[(side*.88,y,3.291),(side*.88,y,3.18),
                      (side*.874,y,3.073),(side*.860,y,FLOOR+1.7526),(side*.832,y,2.752),
                      (side*.796,y,2.631),(side*.763,y,2.503)],GRAB_RADIUS,steel,sides=10)
                cyl(name+f"_mount_{j}",(side*.88,y,3.259),(side*.88,y,3.30),.031,steel,vertices=10)
        name = f"Saloon_aisle_pole_{i}"
        cyl(name,(0,center,FLOOR+.026),(0,center,CEILING-.008),POLE_RADIUS,steel,vertices=12)
        cyl(name+"_flange",(0,center,FLOOR),(0,center,FLOOR+.046),.039,steel,vertices=12)
        cyl(name+"_ceiling_mount",(0,center,CEILING-.044),(0,center,CEILING),.028,steel,vertices=12)
        if i % 2 == 0:
            for side in (-1,1):
                _tube(name+f"_loop_{side:+d}",[(0,center,FLOOR+.82),
                      (0,center+side*.075,FLOOR+.87),(0,center+side*.123,FLOOR+.96),
                      (0,center+side*.123,FLOOR+1.56),(0,center+side*.075,FLOOR+1.65),
                      (0,center,FLOOR+1.70)],.013,steel,normal=(1,0,0),sides=8)
    # Short contrast grips at the end walls sit outside any passenger doorway.
    if not add_end_grabs or not bays:
        return
    for side in (-1,1):
        y = bays[0][0]+.15
        _tube(f"Saloon_end_grab_{side:+d}",[(side*1.417,y,FLOOR+.965),(side*1.329,y,FLOOR+.965),
              (side*1.305,y,FLOOR+1.004),(side*1.305,y,FLOOR+1.414),
              (side*1.329,y,FLOOR+1.448),(side*1.417,y,FLOOR+1.448)],.015,bright,sides=8)


def _ceiling_fittings(box, min_y, max_y, gray, white, vent, trim):
    length = max_y-min_y-.19
    middle = (min_y+max_y)*.50
    sections = max(1,round(length/1.49))
    pitch = length/sections
    for side, flank in ((-1,"L"),(1,"R")):
        x = side*1.012
        box(f"Saloon_LED_{flank}_cove",(x,middle,3.271),(.246,length,.058),trim,.007)
        for i in range(sections):
            y = middle-length*.50+(i+.5)*pitch
            box(f"Saloon_LED_{flank}_{i+1:02d}",(x,y,3.242),(.179,pitch-.020,.009),white)
        for j in range(2):
            x = side*(.229+j*.048)
            box(f"Saloon_air_slot_{flank}{j+1}",(x,middle,3.283),(.023,length,.025),vent)
    for i, fraction in enumerate((.11,.50,.89),1):
        y = min_y+(max_y-min_y)*fraction
        box(f"Saloon_return_air_{i}_rim",(0,y,3.286),(.525,.688,.022),gray)
        box(f"Saloon_return_air_{i}_recess",(0,y,3.273),(.475,.630,.009),vent)
        for j in range(10):
            yy = y-.270+j*.060
            box(f"Saloon_return_air_{i}_louvre_{j+1:02d}",(0,yy,3.263),(.442,.017,.007),gray)


def _cab_partition(box, cyl, ivory, steel, dark):
    y = CAB_BULKHEAD
    outer = SEAT_MOUNT_FACE
    jamb = .43
    bottom = FLOOR+.004
    top = 3.124
    middle = (bottom+top)*.50
    for side in (-1,1):
        box(f"Saloon_cab_bulkhead_{side:+d}",(side*(outer+jamb)*.50,y,middle),
            (outer-jamb,.086,top-bottom),ivory,.012)
        box(f"Saloon_cab_kickplate_{side:+d}",(side*(outer+jamb)*.50,y-.045,FLOOR+.088),
            (outer-jamb-.008,.012,.16),steel,.005)
        box(f"Saloon_cab_door_jamb_{side:+d}",(side*.414,y-.016,middle),(.044,.094,top-bottom),steel,.007)
    box("Saloon_cab_bulkhead_header",(0,y,(CEILING+top)*.50),(2.84,.086,CEILING-top),ivory,.009)
    box("Saloon_cab_access_door",(0,y-.021,middle),(.784,.051,top-bottom-.024),steel,.014)
    box("Saloon_cab_access_window_seal",(0,y-.049,2.435),(.267,.017,.552),dark,.008)
    box("Saloon_cab_access_window",(0,y-.060,2.435),(.224,.008,.503),dark,.003)
    for z in (1.866,2.075):
        cyl(f"Saloon_cab_grip_mount_{z:.2f}",(.295,y-.046,z),(.295,y-.104,z),.012,steel,vertices=8)
    cyl("Saloon_cab_grip",(.295,y-.104,1.866),(.295,y-.104,2.075),.016,steel,vertices=10)



def _gangway_approach(box, cyl, end, steel, edging, diffuser):
    portal_y = end*(END-.052)
    front_y = end*(END-.242)
    for side, flank in ((-1,"L"),(1,"R")):
        name = f"T_Connection_{end:+d}_{flank}"
        x = side*1.081
        box(name+"_return",(x,end*(END-.134),2.225),(.322,.211,2.139),steel,.008)
        box(name+"_edge",(side*.907,end*(END-.138),2.225),(.027,.225,2.131),edging,.003)
        box(name+"_panel",(x,front_y,2.214),(.265,.014,1.971),steel,.005)
        box(name+"_foot",(x,front_y,1.216),(.337,.023,.083),edging,.004)
        # The short approach pull and the longer side grab both stay outside the throat.
        for hx, yy, low, high in ((side*.840,portal_y-end*.045,FLOOR+.70,FLOOR+1.53),
                                   (side*1.060,front_y-end*.073,FLOOR+.55,FLOOR+1.66)):
            _tube(name+f"_grab_{abs(hx):.2f}",[
                (hx,yy+end*.073,low),(hx,yy+end*.024,low),(hx,yy,low+.027),
                (hx,yy,high-.027),(hx,yy+end*.024,high),(hx,yy+end*.073,high),
            ],GRAB_RADIUS,steel,normal=(1,0,0),sides=10)
            if abs(hx)<.90:
                for height in (low,high):
                    mount_y = yy+end*.073
                    box(name+f"_grab_bracket_{height:.2f}",(side*.874,mount_y,height),
                        (.085,.026,.037),steel)
        for y in (portal_y,front_y):
            box(name+f"_seat_end_trim_{abs(y):.2f}",(side*1.253,y,FLOOR+.165),
                (.040,.026,.228),steel,.004)
    box(f"T_Connection_{end:+d}_lamp_housing",(0,end*(END-.137),3.266),
        (1.486,.196,.059),edging,.006)
    box(f"T_Connection_{end:+d}_lamp",(0,end*(END-.150),3.230),
        (1.205,.122,.016),diffuser)


def _ceiling_cove_trims(box, cyl, full_low, full_high, ivory, gray, vent):
    length = full_high-full_low-.19
    middle = (full_low+full_high)*.50
    for side,flank in ((-1,"L"),(1,"R")):
        box(f"T_Cove_{flank}_wall_wash",(side*1.109,middle,3.291),(.137,length,.018),ivory,.003)
        box(f"T_Cove_{flank}_air_return_edge",(side*.309,middle,3.287),(.028,length,.018),gray)
    for j,fraction in enumerate((.17,.37,.63,.83),1):
        y = full_low+(full_high-full_low)*fraction
        x = (-1 if j%2 else 1)*.579
        cyl(f"T_Ceiling_speaker_{j}_rim",(x,y,3.273),(x,y,3.30),.070,gray,vertices=18)
        cyl(f"T_Ceiling_speaker_{j}_screen",(x,y,3.267),(x,y,3.277),.050,vent,vertices=18)


def build(kind, doors, box, cyl, mat):
    """Fit the saloon; the builder owns the doors, shell, floor and route-sign planes."""
    is_cab_car = str(kind).strip().upper() in {"A", "R211T_A", "A_CAR", "CAB"}
    saloon_min = -END+.60
    saloon_max = CAB_BULKHEAD-.028 if is_cab_car else END-.60
    ceiling_min = -END+.19
    ceiling_max = saloon_max if is_cab_car else END-.19
    doors = sorted(float(y) for y in doors)
    blue = mat("R211 Fiberglass Blue",(.011,.040,.139,1),rough=.29)
    priority = mat("R211 Priority Gold",(.99,.48,.012,1),rough=.31)
    steel = mat("R211 Saloon Satin Steel",(.54,.57,.60,1),metal=.78,rough=.27)
    support = mat("R211 Seat Plinth",(.36,.39,.39,1),metal=.54,rough=.44)
    gray = mat("R211 Ceiling Gray",(.53,.54,.52,1),metal=.08,rough=.57)
    diffuser = mat("R211 LED Diffuser",(.89,.94,1,1),rough=.43,emission=2.6)
    vent = mat("R211 Air Slot",(.073,.080,.083,1),rough=.57)
    trim = mat("R211 Trim Ivory",(.65,.66,.62,1),metal=.16,rough=.49)
    dark = mat("R211 Cab Partition Smoke",(.006,.011,.018,1),metal=.14,rough=.27)
    bays = _seat_intervals(doors,saloon_min,saloon_max)
    access_y = min(range(len(bays)),key=lambda i: abs((bays[i][0]+bays[i][1])*.50+4.5)) if bays else -1
    for side,flank in ((-1,"L"),(1,"R")):
        for i,(low,high) in enumerate(bays):
            name = f"T_Saloon_bench_{flank}{i+1}"
            is_priority = i == access_y
            if side < 0 and is_priority and high-low >= 1.55:
                split = max(low+.68,high-1.10)
                _bench(box,cyl,name+"_fixed",side,low,split-.008,doors,(blue,priority,steel,support),False,False)
                _bench(box,cyl,name+"_flip",side,split+.008,high,doors,(blue,priority,steel,support),True,True)
            else:
                _bench(box,cyl,name,side,low,high,doors,(blue,priority,steel,support),side>0 and is_priority,False)
    _saloon_rails(box,cyl,bays,steel,priority,add_end_grabs=False)
    _ceiling_fittings(box,ceiling_min,ceiling_max,gray,diffuser,vent,trim)
    _ceiling_cove_trims(box,cyl,ceiling_min,ceiling_max,trim,gray,vent)
    _gangway_approach(box,cyl,-1,steel,trim,diffuser)
    if is_cab_car:
        _cab_partition(box,cyl,trim,steel,dark)
    else:
        _gangway_approach(box,cyl,1,steel,trim,diffuser)
