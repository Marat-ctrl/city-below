"""Public R211T cab fascia and passenger doorway trim. No structural body or glyphs."""

import math

import bmesh
import bpy
import r211_cab as cab


SHELL_EDGE_Y = 8.970
FASCIA_SEED = (
    (-.70,1.255),(.70,1.255),(.835,1.385),(1.095,1.672),
    (1.295,1.945),(1.414,2.185),(1.419,2.98),(1.412,3.291),
    (1.345,3.449),(1.188,3.552),(.878,3.613),(.451,3.643),(0,3.648),
    (-.451,3.643),(-.878,3.613),(-1.188,3.552),(-1.345,3.449),
    (-1.412,3.291),(-1.419,2.98),(-1.414,2.185),(-1.295,1.945),
    (-1.095,1.672),(-.835,1.385),
)
WINDSCREEN_SEED = (
    (.440,2.286),(.485,2.172),(.642,2.127),(1.034,2.143),
    (1.133,2.209),(1.198,2.374),(1.226,3.100),(1.229,3.314),
    (1.171,3.430),(.946,3.512),(.599,3.540),(.478,3.520),
    (.440,3.423),
)


def spline(points, steps):
    """Catmull-Rom outline with each coordinate clamped to its local segment."""
    output=[]
    n=len(points)
    for i, current in enumerate(points):
        prev, following, after=points[(i-1)%n],points[(i+1)%n],points[(i+2)%n]
        for j in range(steps):
            t=j/steps
            xy=[]
            for a,b,c,d in zip(prev,current,following,after):
                p=.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)
                xy.append(max(min(b,c),min(max(b,c),p)))
            output.append(tuple(xy))
    return output


# CCW X/Z profile, also used as the A+ hole in the welded body-end surround.
FASCIA_OUTLINE = spline(FASCIA_SEED, 4)
MASK_OUTLINE = [(x*.977,2.445+(z-2.445)*.974) for x,z in FASCIA_OUTLINE]


def face_y(x,z):
    return 8.999-.007*(abs(x)/1.43)**1.68


def off(depth, delta):
    return lambda x,z: depth(x,z)+delta


def loft(name, boundaries, material, positive_y=True):
    n=len(boundaries[0])
    faces=[]
    for level in range(len(boundaries)-1):
        for i in range(n):
            a=level*n+i
            b=level*n+(i+1)%n
            loop=(a,b,b+n,a+n)
            faces.append(loop[::-1] if positive_y else loop)
    result=cab.mesh(name,[point for ring in boundaries for point in ring],faces,material)
    for polygon in result.data.polygons:
        polygon.use_smooth=True
    return result


def rolled_fascia(metal):
    sections=[]
    for weight, advance in ((0,0),(.23,.41),(.49,.74),(.76,.94),(1,1)):
        ring=[]
        for (xo,zo),(xi,zi) in zip(FASCIA_OUTLINE,MASK_OUTLINE):
            x=xo+(xi-xo)*weight
            z=zo+(zi-zo)*weight
            y=SHELL_EDGE_Y+(face_y(x,z)-SHELL_EDGE_Y)*advance
            ring.append((x,y,z))
        sections.append(ring)
    return loft("Cab_Rolled_Stainless_Fascia",sections,metal)


def scale_window(loop, sx, sz):
    xs,zs=zip(*loop)
    cx=(min(xs)+max(xs))*.5
    cz=(min(zs)+max(zs))*.5
    return [(cx+(x-cx)*sx,cz+(z-cz)*sz) for x,z in loop]


def glass_panel(prefix, aperture, depth, gasket, smoked):
    inner=scale_window(aperture,.952,.969)
    cab.sheet(prefix+"_Gasket",aperture,[inner],off(depth,.002),1,gasket,.012)
    pane=cab.sheet(prefix+"_Glass",inner,[],off(depth,-.008),1,smoked)
    for face in pane.data.polygons:
        face.use_smooth=True


def capsule(p,q,width,steps=6):
    dx,dz=q[0]-p[0],q[1]-p[1]
    angle=math.atan2(dz,dx)
    arc=[(q[0]+width*.5*math.cos(angle-math.pi*.5+math.pi*i/steps),
          q[1]+width*.5*math.sin(angle-math.pi*.5+math.pi*i/steps)) for i in range(steps+1)]
    arc.extend((p[0]+width*.5*math.cos(angle+math.pi*.5+math.pi*i/steps),
                p[1]+width*.5*math.sin(angle+math.pi*.5+math.pi*i/steps)) for i in range(steps+1))
    return arc


def light_cluster(sign, metal, gasket, lamp):
    p,q=(sign*.862,1.513),(sign*1.257,2.012)
    outer=capsule(p,q,.128)
    inner=scale_window(outer,.885,.915)
    cab.sheet(f"Cab_Headlight_Bezel_{sign}",outer,[inner],off(face_y,.008),1,metal,.007)
    cab.sheet(f"Cab_Headlight_Black_Lens_{sign}",inner,[],off(face_y,.004),1,gasket,.006)
    verts,faces=[],[]
    for t in (.100,.252,.405,.558,.711,.864):
        x=p[0]+(q[0]-p[0])*t
        z=p[1]+(q[1]-p[1])*t
        lens=cab.circle(x,z,.021,12)
        start=len(verts)
        verts.extend((a,face_y(a,b)+.011,b) for a,b in lens)
        faces.append(tuple(reversed(range(start,start+len(lens)))))
    cab.mesh(f"Cab_LED_{sign}_Six_Recessed_Elements",verts,faces,lamp)


def anticlimber(shell_trim, dark):
    half=1.421
    n=21
    for label,z,height,projection,material in (
        ("Backing",1.130,.094,.035,dark),("Upper",1.176,.014,.047,shell_trim),
        ("Middle",1.141,.012,.047,dark),("Lower",1.108,.015,.045,shell_trim),
    ):
        coords=[]
        for i in range(n):
            x=-half+2*half*i/(n-1)
            y=8.973+projection*(1-(abs(x)/half)**2)
            coords.extend(((x,y-.025,z-height*.5),(x,y,z-height*.5),
                           (x,y,z+height*.5),(x,y-.025,z+height*.5)))
        faces=[(3,2,1,0),(4*n-4,4*n-3,4*n-2,4*n-1)]
        for band in range(n-1):
            for i in range(4):
                a=4*band+i
                b=4*band+(i+1)%4
                faces.append((a,b,b+4,a+4))
        obj=cab.mesh("End_Anticlimber_1_"+label,coords,faces,material)
        for face in obj.data.polygons[2:]:
            face.use_smooth=len(face.vertices)==4 and abs(face.normal.z)<.43


def satin_surface(skin):
    # Keep the broad curved panel smooth across triangles, but stop normals at
    # the tight returns around the glass. This keeps reflected strips straight.
    converted=bmesh.new()
    converted.from_mesh(skin.data)
    for face in converted.faces:
        face.smooth=True
    for edge in converted.edges:
        edge.smooth=edge.is_manifold and edge.calc_face_angle(0.0)<math.radians(26)
    converted.to_mesh(skin.data)
    converted.free()
    skin.data.update()

def build_front(kind, box, cyl, mat, sign, route="G", destination="COURT SQ"):
    if kind!="A":
        return
    pewter=mat("Cab_Fascia_Satin_Silver",(.52,.56,.58,1),metal=.67,rough=.34)
    navy=mat("Cab_Deep_Blue",(.017,.041,.105,1),metal=.20,rough=.38)
    door_paint=mat("Cab_Storm_Painted_Enamel",(.019,.046,.111,1),metal=.18,rough=.35)
    gasket=mat("Cab_Black_Seal",(.019,.023,.027,1),rough=.62)
    smoked=mat("Cab_Laminated_Smoke",(.061,.087,.109,.42),metal=.04,rough=.19)
    recess=mat("Cab_Display_Housing",(.014,.019,.027,1),metal=.10,rough=.39)
    lamp=mat("Cab_White_LED",(.83,.91,1,1),rough=.24,emission=1.15)
    rolled_fascia(pewter)
    left=spline(WINDSCREEN_SEED,3)
    right=[(-x,z) for x,z in reversed(left)]
    door=cab.rounded(0,2.272,.778,1.908,.072)
    door_leaf=scale_window(door,.970,.986)
    storm_glass=cab.rounded(.015,2.675,.519,.927,.106)
    skin=cab.sheet("Cab_Navy_Mask",MASK_OUTLINE,[left,right,door],face_y,1,navy,.020)
    satin_surface(skin)
    cab.sheet("Cab_Storm_Door_Seal",door,[door_leaf],off(face_y,-.001),1,gasket,.014)
    cab.sheet("Cab_Storm_Door",door_leaf,[storm_glass],off(face_y,-.005),1,door_paint,.018)
    glass_panel("Cab_Storm_Window",storm_glass,off(face_y,-.005),gasket,smoked)
    glass_panel("Cab_Left_Windscreen",left,face_y,gasket,smoked)
    glass_panel("Cab_Right_Windscreen",right,face_y,gasket,smoked)

    cab.sheet("Cab_Route_Recess",cab.circle(-.945,2.87,.209,40),[],lambda x,z:9.006,1,recess,.007)
    cab.sheet("Cab_Destination_Housing",cab.rounded(0,3.44,.658,.172,.030),[],
              lambda x,z:9.008,1,recess,.010)
    orientation=(math.pi/2,0,math.pi)
    sign("Cab_Route_Disc",route,(-.945,9.010,2.87),orientation,.378,.378,"route",True)
    sign("Cab_Destination",destination,(0,9.013,3.44),orientation,.613,.126,"led")

    for flank in (-1,1):
        light_cluster(flank,pewter,recess,lamp)
        # Shallow silver-cheek relief sits just above the anti-climber on the welded surround.
        cheek=[(flank*x,z) for x,z in ((.832,1.226),(.887,1.261),(.985,1.279),
                                      (1.128,1.271),(1.215,1.224))]
        cab.sheet(f"Cab_Lower_Cheek_Recess_{flank}",cheek,[],lambda x,z:8.975,1,recess)
    for (x,z),(q,w),rad,label in (
        ((1.002,2.205),(.837,2.722),.008,"Pivot_Arm"),
        ((.837,2.722),(.641,3.435),.010,"Wiper_Blade"),
    ):
        cyl("Cab_"+label,(x,face_y(x,z)+.006,z),(q,face_y(q,w)+.006,w),rad,gasket,9)
    box("Cab_Storm_Recessed_Handle",(.291,8.999,1.956),(.042,.015,.146),gasket,.012)
    anticlimber(pewter,gasket)


def refine_door_nosings(kind, car):
    scene=bpy.context.scene
    bad=("Rounded_Exterior_Door_Frame","Door_Frame_Rivet","Rubber_Door_Drain")
    for obj in [o for o in scene.objects if o.name.startswith(bad)]:
        bpy.data.objects.remove(obj,do_unlink=True)

    steel=car.mat("Door_Stainless_Return",(.43,.46,.49,1),metal=.67,rough=.39)
    inner=car.mat("Door_Black_Extrusion",(.032,.036,.041,1),rough=.64)
    center_z=(car.FLOOR+car.DOOR_TOP)*.5
    for flank in (-1,1):
        for index,y in enumerate(car.DOORS[kind],1):
            sections=[]
            for x,width,height,radius in (
                (1.494,1.550,1.982,.075),
                (1.486,1.523,1.956,.065),
                (1.473,1.490,1.925,.052),
                (1.447,1.4732,1.905,.035),
            ):
                sections.append([(flank*x,yy,zz) for yy,zz in cab.rounded(y,center_z,width,height,radius)])
            obj=loft(f"Door_Stainless_Nosing_{flank}_{index}",sections,steel,positive_y=flank<0)
            obj["clear_opening_m"]=car.DOOR_WIDTH
            # A dark gasket separates the moving leaves from the visible fixed sleeve.
            backs=[[(flank*x,yy,zz) for yy,zz in cab.rounded(y,center_z,1.4732,1.905,.035)]
                   for x in (1.447,1.424)]
            loft(f"Door_Nosing_Inset_Gasket_{flank}_{index}",backs,inner,positive_y=flank<0)
