"""R211T 4040/4043 saloon surfaces and passenger fittings.

The ceiling joints and grabs follow Tdorante10's 4040 and 4043 service
photographs; the seat shell follows Marc A. Hermann / MTA's G-line release
close-up. Measured train envelope, door and gangway apertures are unchanged.
This module adds no signage.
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


def _extruded_profile(name, side, rings, material, smooth=False):
    count = len(rings[0][1])
    coords = [(side*(SEAT_MOUNT_FACE-depth),y,FLOOR+height)
              for y, section in rings for depth,height in section]
    faces = [tuple(reversed(range(count)))]
    for ring in range(len(rings)-1):
        for i in range(count):
            j = (i+1) % count
            faces.append((ring*count+i,ring*count+j,(ring+1)*count+j,(ring+1)*count+i))
    faces.append(tuple(range((len(rings)-1)*count,len(rings)*count)))
    return _mesh(name,coords,faces,material,smooth=smooth)


# Sitting side first: curved back, lumbar return, valley, rolled front,
# then the shallow underside. Offsets in the last columns shape each place.
_SEAT_PROFILE = (
    (.048,.793,0,0),(.055,.820,0,0),(.073,.841,.004,0),(.100,.844,.009,0),
    (.122,.832,.012,0),(.136,.806,.014,0),(.146,.758,.017,0),(.155,.698,.016,0),
    (.168,.631,.011,0),(.186,.565,.006,-.003),(.216,.511,0,-.008),
    (.255,.479,0,-.017),(.315,.462,0,-.025),(.385,.460,0,-.024),
    (.457,.471,0,-.018),(.514,.478,0,-.009),(.546,.477,0,0),
    (.566,.468,0,0),(.574,.451,0,0),(.571,.434,0,0),(.554,.415,0,0),
    (.519,.404,0,0),(.156,.385,0,0),(.101,.400,0,0),
    (.076,.462,0,0),(.057,.603,0,0),
)


def _bench_shell(name, side, low, high, places, material, flip=False):
    depth_mid, height_mid = .290, .609
    width = high-low
    pitch = width/places
    samples = [(low,.938,0),(low+.008,.983,0),(low+.023,1,0)]
    for i in range(places):
        start = low+i*pitch
        samples.extend((start+pitch*f,1,v) for f,v in ((.17,.54),(.36,.98),(.64,.98),(.83,.54)))
        if i+1 < places:
            samples.append((start+pitch,1,0))
    samples.extend(((high-.023,1,0),(high-.008,.983,0),(high,.938,0)))
    rings = []
    for y, t, contour in samples:
        section = []
        for depth,height,y_depth,y_height in _SEAT_PROFILE:
            d = depth_mid+(depth-depth_mid)*t+contour*y_depth
            h = height_mid+(height-height_mid)*t+contour*y_height
            if flip:
                d = .096+(d-.096)*.92
                h = .46+(h-.46)*.88
            section.append((d,h))
        rings.append((y,section))
    return _extruded_profile(name,side,rings,material,smooth=True)


def _bench_undercroft(name, side, low, high, material):
    outline = [(.052,.149),(.319,.149),(.354,.168),(.416,.286),(.429,.393),
               (.403,.411),(.052,.411)]
    return _extruded_profile(name,side,[(low,outline),(high,outline)],material)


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

    outline = [(.049,.54),(.053,.475),(.087,.422),(.118,.410),(.474,.410),
               (.541,.439),(.575,.493),(.584,.534),(.584,1.060),
               (.570,1.126),(.535,1.182),(.511,1.203),(.137,1.397),
               (.099,1.408),(.070,1.398),(.051,1.378)]
    _tube(name+"_loop",[at(depth,height) for depth,height in outline],
          GRAB_RADIUS,steel,closed=True,sides=8)
    for i in range(4):
        low = .543+i*.135
        cyl(name+f"_rail_{i+1}",at(.052,low+.216),at(.584,low),.0118,steel,vertices=8)
    for h in (.56,1.31):
        box(name+f"_saddle_{h:.2f}",(side*(SEAT_MOUNT_FACE-.028),y,FLOOR+h),
            (.050,.070,.075),steel)


def _bench(box, cyl, name, side, low, high, palette, is_priority, is_flip_up):
    blue, yellow, steel, support = palette
    length = high-low
    center = (low+high)*.5
    seat_count = max(1,round((length-.09)/.465))
    pan_min, pan_max = low+.025,high-.025
    if is_flip_up:
        pitch = (pan_max-pan_min)/seat_count
        box(name+"_hinge_rail",(side*(SEAT_MOUNT_FACE-.064),center,FLOOR+.411),
            (.107,length-.090,.078),support,.010)
        for i in range(seat_count):
            start = pan_min+pitch*i
            stop = start+pitch
            _bench_shell(name+f"_flip_pan_{i+1}",side,start+.009,stop-.009,1,yellow,flip=True)
            cyl(name+f"_hinge_{i+1}",(side*(SEAT_MOUNT_FACE-.093),start+.027,FLOOR+.432),
                (side*(SEAT_MOUNT_FACE-.093),stop-.027,FLOOR+.432),.023,steel,vertices=10)
    else:
        _bench_undercroft(name+"_recessed_plinth",side,low+.048,high-.048,support)
        if is_priority and seat_count > 2:
            split = pan_max-(pan_max-pan_min)*2/seat_count
            _bench_shell(name+"_blue_molding",side,pan_min,split-.002,seat_count-2,blue)
            _bench_shell(name+"_priority_molding",side,split+.002,pan_max,2,yellow)
        else:
            _bench_shell(name+"_continuous_molding",side,pan_min,pan_max,seat_count,
                         yellow if is_priority else blue)
    for end,y in (("near",low+.026),("far",high-.026)):
        _divider(box,cyl,name+"_"+end,side,y,steel)


def _capsule_pole(name, cyl, y, steel):
    radius = .131
    lower, upper = FLOOR+.665,FLOOR+1.691
    outline = [(0,y+radius*cos(i*pi/8),upper+radius*sin(i*pi/8)) for i in range(9)]
    outline += [(0,y+radius*cos(pi+i*pi/8),lower+radius*sin(pi+i*pi/8)) for i in range(9)]
    _tube(name+"_capsule",outline,.0175,steel,normal=(1,0,0),closed=True,sides=10)
    cyl(name+"_lower_stem",(0,y,FLOOR+.018),(0,y,lower-radius),POLE_RADIUS,steel,vertices=12)
    cyl(name+"_upper_stem",(0,y,upper+radius),(0,y,CEILING-.008),POLE_RADIUS,steel,vertices=12)
    cyl(name+"_foot",(0,y,FLOOR+.001),(0,y,FLOOR+.028),.039,steel,vertices=12)
    cyl(name+"_ceiling_mount",(0,y,CEILING-.034),(0,y,CEILING),.030,steel,vertices=12)


def _saloon_rails(cyl, bays, steel):
    long_bays = [(low,high) for low,high in bays if high-low > 1.65]
    for i,(low,high) in enumerate(long_bays,1):
        center = (low+high)*.50
        for side, flank in ((-1,"L"),(1,"R")):
            name = f"Saloon_grab_{flank}{i}"
            start,end = low+.16,high-.16
            rail_height = FLOOR+1.745
            cyl(name+"_longitudinal",(side*.855,start,rail_height),
                (side*.855,end,rail_height),GRAB_RADIUS,steel,vertices=12)
            for j,y in enumerate((start,end),1):
                # The overhead branch and downturned reach are continuous.
                path = [(side*.881,y,3.291),(side*.881,y,3.149),(side*.875,y,3.080),
                        (side*.867,y,3.019),(side*.862,y,2.964),(side*.855,y,2.901),
                        (side*.822,y,2.829),(side*.773,y,2.748),(side*.747,y,2.659),
                        (side*.739,y,2.569),(side*.739,y,2.503)]
                _tube(name+f"_droop_{j}",path,GRAB_RADIUS,steel,sides=12)
                cyl(name+f"_ceiling_escutcheon_{j}",(side*.881,y,3.272),
                    (side*.881,y,3.300),.028,steel,vertices=12)
            # A small central drop connects the bar to the ceiling without blocking a doorway.
            cyl(name+"_rod",(side*.855,center,rail_height),(side*.855,center,3.281),
                .013,steel,vertices=10)
            cyl(name+"_center_escutcheon",(side*.855,center,3.277),
                (side*.855,center,3.300),.023,steel,vertices=10)
        _capsule_pole(f"Saloon_aisle_pole_{i}",cyl,center,steel)


def _planar_uv(part, horizontal, vertical, repeat=(1.0,1.0)):
    uv = part.data.uv_layers.get("UVMap") or part.data.uv_layers.new(name="UVMap")
    coords = [vertex.co for vertex in part.data.vertices]
    u0,v0 = min(p[horizontal] for p in coords),min(p[vertical] for p in coords)
    du = max(p[horizontal] for p in coords)-u0
    dv = max(p[vertical] for p in coords)-v0
    for loop in part.data.loops:
        point = coords[loop.vertex_index]
        uv.data[loop.index].uv = ((point[horizontal]-u0)/du*repeat[0],
                                  (point[vertical]-v0)/dv*repeat[1])
    return part


def _texture(material, name, size, pixel, *, color_space="sRGB"):
    from array import array
    import bpy
    tree = material.node_tree
    if tree.nodes.get(name):
        return tree.nodes[name]
    image = bpy.data.images.get(name)
    if image is None:
        image = bpy.data.images.new(name,width=size[0],height=size[1],alpha=False)
        image.colorspace_settings.name = color_space
        values = array("f")
        for y in range(size[1]):
            for x in range(size[0]):
                depth = pixel(x,y,size[0],size[1])
                values.extend((depth,depth,depth,1))
        image.pixels.foreach_set(values)
        image.pack()
    sample = tree.nodes.new("ShaderNodeTexImage")
    sample.name = name
    sample.label = name
    sample.image = image
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "UVMap"
    tree.links.new(uv.outputs["UV"],sample.inputs["Vector"])
    return sample


def brushed_stainless(mat):
    material = mat("R211T Cabinet Brushed Stainless",(.70,.72,.74,1),metal=1,rough=.33)
    def grain(x,y,w,h):
        # Variation runs along the vertical brushed stroke, not printed gray stripes.
        line = ((x*1151+x*x*1543)%251)/250-.5
        wave = sin(2*pi*(2*x/w+y/h))*sin(2*pi*y/h)
        return .335+.062*line+.026*wave
    sample = _texture(material,"T Vertical Steel Roughness",(128,128),grain,color_space="Non-Color")
    tree = material.node_tree
    if not tree.nodes["Principled BSDF"].inputs["Roughness"].is_linked:
        split = tree.nodes.new("ShaderNodeSeparateColor")
        tree.links.new(sample.outputs["Color"],split.inputs["Color"])
        tree.links.new(split.outputs["Green"],tree.nodes["Principled BSDF"].inputs["Roughness"])
    return material


def finish_stainless_panel(part, mat):
    """Apply the shared cabinet finish to a panel with local X/Z front coordinates."""
    part.data.materials[0] = brushed_stainless(mat)
    return _planar_uv(part,0,2)


def _speaker_enamel(mat):
    material = mat("R211T Perforated Speaker Enamel",(.49,.50,.48,1),rough=.64)
    def holes(x,y,w,h):
        u,v = (x+.5)/w-.50,(y+.5)/h-.50
        if u*u+v*v > .31*.31:
            return .68
        row = int(y/7)
        dx,dy = (x+(row%2)*3.5)%7-3,(y%7)-3
        return .26 if dx*dx+dy*dy <= 1.65 else .67
    sample = _texture(material,"T Flush Speaker Perforations",(128,128),holes)
    tree = material.node_tree
    if not tree.nodes["Principled BSDF"].inputs["Base Color"].is_linked:
        tree.links.new(sample.outputs["Color"],tree.nodes["Principled BSDF"].inputs["Base Color"])
    return material


def _ceiling_fittings(box, cyl, min_y, max_y, diffuser, ceiling, ivory, vent, enameled):
    length = max_y-min_y-.15
    middle = (min_y+max_y)*.50
    sections = max(1,round(length/1.49))
    pitch = length/sections
    for side, flank in ((-1,"L"),(1,"R")):
        x = side*1.012
        box(f"Saloon_LED_{flank}_cove",(x,middle,3.272),(.251,length,.058),ivory,.012)
        for i in range(sections):
            y = middle-length*.50+(i+.5)*pitch
            box(f"Saloon_LED_{flank}_{i+1:02d}_frame",(x,y,3.244),
                (.207,pitch-.090,.012),ceiling)
            box(f"Saloon_LED_{flank}_{i+1:02d}",(x,y,3.236),
                (.176,pitch-.118,.008),diffuser)
        for j in range(2):
            x = side*(.241+j*.026)
            box(f"Saloon_air_slot_{flank}{j+1}",(x,middle,3.296),(.009,length,.011),vent)
        box(f"T_Ceiling_{flank}_air_return",(side*.283,middle,3.294),
            (.020,length,.014),ceiling,.002)
        box(f"T_Ceiling_{flank}_cove_seam",(side*.872,middle,3.298),(.006,length,.007),vent)

    # Recessed outlines, flush infills and small printed perforations.
    centers = [min_y+.62,max_y-.62]
    centers.extend(min_y+(max_y-min_y)*fraction for fraction in (.24,.48,.72))
    for i,y in enumerate(sorted(centers),1):
        half_x = .778 if i in (1,len(centers)) else .730
        half_y = .436 if i in (1,len(centers)) else .385
        width,depth = 2*half_x,2*half_y
        # The long air rails run into the centre panels; the gasket is just a fine line.
        for side in (-1,1):
            box(f"T_Ceiling_hatch_{i}_side_{side:+d}",(side*half_x,y,3.296),
                (.0046,depth,.010),vent)
            box(f"T_Ceiling_hatch_{i}_cross_{side:+d}",(0,y+side*half_y,3.2955),
                (width,.005,.011),vent)
        if i not in (2,4):
            x = (-1 if i%2 else 1)*.517
            screen = cyl(f"T_Ceiling_speaker_{i}_flush",(x,y,3.292),(x,y,3.301),
                         .071,enameled,vertices=18)
            _planar_uv(screen,0,1)


def _cab_partition(box, cyl, ivory, steel, dark, sheet):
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
    _planar_uv(box("Saloon_cab_access_door",(0,y-.021,middle),(.784,.051,top-bottom-.024),sheet,.014),0,2)
    box("Saloon_cab_access_window_seal",(0,y-.049,2.435),(.267,.017,.552),dark,.008)
    box("Saloon_cab_access_window",(0,y-.060,2.435),(.224,.008,.503),dark,.003)
    for z in (1.866,2.075):
        cyl(f"Saloon_cab_grip_mount_{z:.2f}",(.295,y-.046,z),(.295,y-.104,z),.012,steel,vertices=8)
    cyl("Saloon_cab_grip",(.295,y-.104,1.866),(.295,y-.104,2.075),.016,steel,vertices=10)



def _gangway_approach(box, cyl, end, steel, edging, diffuser, sheet):
    portal_y = end*(END-.052)
    front_y = end*(END-.242)
    for side, flank in ((-1,"L"),(1,"R")):
        name = f"T_Connection_{end:+d}_{flank}"
        x = side*1.081
        box(name+"_return",(x,end*(END-.134),2.225),(.322,.211,2.139),steel,.008)
        box(name+"_edge",(side*.907,end*(END-.138),2.225),(.027,.225,2.131),edging,.003)
        _planar_uv(box(name+"_panel",(x,front_y,2.214),(.265,.014,1.971),sheet,.005),0,2)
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


def build(kind, doors, box, cyl, mat):
    """Fit the saloon; the builder owns the doors, shell, floor and route-sign planes."""
    is_cab_car = str(kind).strip().upper() in {"A", "R211T_A", "A_CAR", "CAB"}
    saloon_min = -END+.60
    saloon_max = CAB_BULKHEAD-.028 if is_cab_car else END-.60
    ceiling_min = -END+.19
    ceiling_max = saloon_max if is_cab_car else END-.19
    doors = sorted(float(y) for y in doors)
    blue = mat("R211T Navy Molded Fiberglass",(.009,.025,.113,1),rough=.25)
    priority = mat("R211T Priority Yellow Fiberglass",(.93,.590,.021,1),rough=.29)
    steel = mat("R211T Polished Grab Stainless",(.674,.690,.711,1),metal=1,rough=.255)
    support = mat("R211T Recessed Seat Plinth",(.20,.218,.221,1),metal=0,rough=.51)
    gray = mat("R211T Ceiling Lens Frame",(.489,.504,.517,1),metal=0,rough=.44)
    diffuser = mat("R211 LED Diffuser",(.96,.961,.934,1),rough=.38,emission=2.4)
    vent = mat("R211T Ceil Gasket",(.14,.150,.153,1),rough=.64)
    trim = mat("R211T Trim Ivory",(.65,.664,.667,1),metal=0,rough=.46)
    dark = mat("R211T Cab Partition Smoke",(.006,.011,.018,1),metal=0,rough=.27)
    sheet, speaker = brushed_stainless(mat),_speaker_enamel(mat)
    bays = _seat_intervals(doors,saloon_min,saloon_max)
    access_y = min(range(len(bays)),key=lambda i: abs((bays[i][0]+bays[i][1])*.50+4.5)) if bays else -1
    for side,flank in ((-1,"L"),(1,"R")):
        for i,(low,high) in enumerate(bays):
            name = f"T_Saloon_bench_{flank}{i+1}"
            is_priority = i == access_y
            if side < 0 and is_priority and high-low >= 1.55:
                split = max(low+.68,high-1.10)
                _bench(box,cyl,name+"_fixed",side,low,split-.008,(blue,priority,steel,support),False,False)
                _bench(box,cyl,name+"_flip",side,split+.008,high,(blue,priority,steel,support),True,True)
            else:
                _bench(box,cyl,name,side,low,high,(blue,priority,steel,support),side>0 and is_priority,False)
    _saloon_rails(cyl,bays,steel)
    _ceiling_fittings(box,cyl,ceiling_min,ceiling_max,diffuser,gray,trim,vent,speaker)
    _gangway_approach(box,cyl,-1,steel,trim,diffuser,sheet)
    if is_cab_car:
        _cab_partition(box,cyl,trim,steel,dark,sheet)
    else:
        _gangway_approach(box,cyl,1,steel,trim,diffuser,sheet)
