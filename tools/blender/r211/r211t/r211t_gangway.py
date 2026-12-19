"""OG1 open-gangway rear ends only, from NYCT public R211T references."""

import math

import bpy
from r211_cab import OUTLINE, sheet

SHELL_END = 8.97
COUPLING = 9.2202
DECK_EDGE = 8.9625
FLOOR = 1.1557
CLEAR_X = .44
HEAD_Z = FLOOR + 2.055

# The rubber casing reaches almost to the car sides. The pale inner liner is narrower.
OUTER = [
    (-1.23,1.10), (1.23,1.10), (1.37,1.17), (1.423,1.30),
    (1.423,3.246), (1.404,3.388), (1.323,3.502), (1.16,3.577),
    (.84,3.613), (.44,3.632), (0,3.636),
    (-.44,3.632), (-.84,3.613), (-1.16,3.577), (-1.323,3.502),
    (-1.404,3.388), (-1.423,3.246), (-1.423,1.30), (-1.37,1.17),
]


def mesh(name, verts, faces, materials, surface_ids=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    for material in materials:
        data.materials.append(material)
    if surface_ids is not None:
        for poly,material_index in zip(data.polygons,surface_ids):
            poly.material_index=material_index
    return obj


def aperture(half_width, top, spring=.063):
    return [(-half_width,FLOOR), (half_width,FLOOR),
            (half_width,top-spring), (half_width-.025,top-.021),
            (half_width-spring,top), (-half_width+spring,top),
            (-half_width+.025,top-.021),(-half_width,top-spring)]


def sweep(name, rings, end, materials, ids=None, inside=False, bottom=True):
    n=len(rings[0][1])
    points=[(x,end*y,z) for y,outline in rings for x,z in outline]
    faces, indices=[],[]
    for k in range(len(rings)-1):
        for i in range(0 if bottom else 1,n):
            a=k*n+i
            b=k*n+(i+1)%n
            ordered=(a,b,b+n,a+n)
            if (end<0) != inside:
                ordered=ordered[::-1]
            faces.append(ordered)
            indices.append(ids[k] if ids is not None else 0)
    return mesh(name,points,faces,materials,indices)


def bellows(prefix, end, rubber, recess):
    pitch=(COUPLING-SHELL_END)/5
    rings=[]
    ids=[]
    for i in range(5):
        for j,(phase,indent) in enumerate(((0,.024),(.23,.008),(.48,0),(.72,.006))):
            y=SHELL_END+(i+phase)*pitch
            rings.append((y,[(x*(1-indent),2.365+(z-2.365)*(1-indent*.73)) for x,z in OUTER]))
            if i or j:
                ids.append(1 if j in (0,1) else 0)
    rings.append((COUPLING,[(x*.976,2.365+(z-2.365)*.98248) for x,z in OUTER]))
    ids.append(1)
    sweep(prefix+"_Five_Outer_Folds",rings,end,[rubber,recess],ids)


def painted_warning(prefix, end, surface_y, yellow, dark):
    width, height, center_z = .847,.078,3.284
    left,right=-width*.5,width*.5
    bottom,top=center_z-height*.5,center_z+height*.5
    base=[(left,end*surface_y,bottom),(right,end*surface_y,bottom),
          (right,end*surface_y,top),(left,end*surface_y,top)]
    winding=(3,2,1,0) if end<0 else (0,1,2,3)
    mesh(prefix+"_Header_Warning_Field",base,[winding],[yellow])
    for i in range(9):
        x=left+.015+i*.088
        bar=[(x,end*(surface_y-.0014),bottom+.002),
             (x+.040,end*(surface_y-.0014),bottom+.002),
             (x+.005,end*(surface_y-.0014),top-.002),
             (x-.034,end*(surface_y-.0014),top-.002)]
        for j,(u,v,w) in enumerate(bar):
            bar[j]=(max(left,min(right,u)),v,w)
        mesh(prefix+"_Header_Diagonal_"+str(i),bar,[winding],[dark])


def bridge(prefix, end, box, tread, steel, brake):
    # Contact plane is exactly half the coupler pitch. No tread extends across it.
    start=DECK_EDGE
    points=[(-.461,end*start,FLOOR),(.461,end*start,FLOOR),
            (.461,end*COUPLING,FLOOR),(-.461,end*COUPLING,FLOOR),
            (-.461,end*start,FLOOR-.035),(.461,end*start,FLOOR-.035),
            (.461,end*COUPLING,FLOOR-.035),(-.461,end*COUPLING,FLOOR-.035)]
    faces=[(0,1,2,3),(7,6,5,4),(0,4,5,1),(3,7,4,0),(1,5,6,2)]
    if end<0:
        faces=[face[::-1] for face in faces]
    mesh(prefix+"_Continuous_Tread_Half",points,faces,[tread])
    for index,y in enumerate((8.904,8.925,8.949)):
        box(prefix+"_Entry_Brush_Strip_"+str(index),(0,end*y,FLOOR+.0017),
            (.915,.010,.0034),steel,.001)
    for index,y in enumerate((9.037,9.145)):
        run=.048
        verts=[(-.435,end*(y-.009),FLOOR+.0018),(.435,end*(y+run-.009),FLOOR+.0018),
               (.435,end*(y+run),FLOOR+.0018),(-.435,end*y,FLOOR+.0018)]
        mesh(prefix+"_Articulation_Plate_Seam_"+str(index),verts,
             [(0,1,2,3) if end>0 else (3,2,1,0)],[steel])
    # Small yellow literal-free caution patches sit on the entrance floor, not the threshold.
    for side in (-1,1):
        box(prefix+"_Entry_Caution_Patch_"+str(side),(side*.273,end*8.844,FLOOR+.0018),
            (.12,.058,.0036),brake,.003)


def end_portal(end, box, cyl, mat):
    suffix="Pos" if end>0 else "Neg"
    name="R211T_Gangway_"+suffix
    steel=bpy.data.materials.get("Stainless") or mat("Stainless",(.43,.48,.52,1),metal=.68,rough=.34)
    bright=mat("OG1_Brushed_Edges",(.51,.54,.56,1),metal=.72,rough=.37)
    rubber=mat("OG1_Outer_Rubber",(.043,.047,.048,1),metal=.04,rough=.76)
    recess=mat("OG1_Outer_Rubber_Fold",(.024,.028,.029,1),rough=.81)
    ivory=mat("OG1_Hardshell_Ivory",(.58,.61,.66,1),metal=.05,rough=.53)
    skirt=mat("OG1_Black_Skirting",(.026,.030,.037,1),rough=.70)
    tread=mat("OG1_Articulation_Tread",(.15,.16,.17,1),metal=.10,rough=.74)
    yellow=mat("OG1_Caution_Yellow",(.80,.59,.071,1),rough=.58)
    light=mat("OG1_Diffuser",(.82,.88,.90,1),rough=.43,emission=.48)

    # The steel car end and its pearlescent liner both contain a true through opening.
    sheet(name+"_Open_Steel_End",OUTLINE,[aperture(.501,HEAD_Z+.097)],
          lambda x,z:SHELL_END,end,steel,.045)
    bellows(name,end,rubber,recess)
    rings=[(8.835,aperture(.500,HEAD_Z+.051)),
           (8.903,aperture(.480,HEAD_Z+.025)),(8.986,aperture(CLEAR_X,HEAD_Z)),
           (9.127,aperture(CLEAR_X,HEAD_Z)),(COUPLING,aperture(CLEAR_X,HEAD_Z))]
    sweep(name+"_Molded_Through_Liner",rings,end,[ivory],inside=True,bottom=False)
    for side in (-1,1):
        liner=box(name+"_Floating_Side_Skirting_"+str(side),(side*(CLEAR_X+.013),end*9.101,FLOOR+.063),
                  (.024,.237,.126),skirt,.009)
        # Cabinet casings and round handgrips are outside the 0.88 m walking aperture.
        x=side*.955
        box(name+"_Stainless_Cabinet_"+str(side),(x,end*8.784,2.160),
            (.833,.291,1.995),steel,.034)
        box(name+"_Recessed_Panel_"+str(side),(side*.972,end*8.628,2.177),
            (.605,.022,1.771),bright,.020)
        box(name+"_Recessed_Latch_"+str(side),(side*.803,end*8.612,2.203),
            (.049,.019,.084),skirt,.008)
        for k,z in enumerate((1.768,2.365)):
            cyl(name+f"_Handle_Return_{side}_{k}",(side*.541,end*8.719,z),(side*.578,end*8.702,z),
                .013,bright,10)
        cyl(name+"_Portal_Grab_"+str(side),(side*.547,end*8.704,1.768),(side*.547,end*8.704,2.365),
            .015875,bright,12)

    # Visible luminous panel on the inside header. No dynamic lights are added.
    box(name+"_Inner_Light_Trim",(0,end*8.950,HEAD_Z+.018),(.769,.123,.039),bright,.010)
    box(name+"_Inner_Diffuser",(0,end*8.950,HEAD_Z+.002),(.686,.082,.011),light,.004)
    painted_warning(name,end,8.747,yellow,skirt)
    bridge(name,end,box,tread,bright,yellow)
    for flank in (-1,1):
        for tier,z in enumerate((1.52,1.87)):
            pts=[(flank*1.448,end*8.975,z),(flank*1.450,end*9.040,z-.032),
                 (flank*1.454,end*9.139,z-.054),(flank*1.454,end*(COUPLING-.004),z-.058)]
            for k,(a,b) in enumerate(zip(pts,pts[1:])):
                cyl(name+f"_Exterior_Fall_Guard_{flank}_{tier}_{k}",a,b,
                    .010 if k!=1 else .018,bright,8)


def build(kind, box, cyl, mat):
    if kind not in {"A","B"}:
        raise ValueError(f"Unknown R211T car kind: {kind!r}")
    if kind=="B":
        end_portal(1,box,cyl,mat)
    end_portal(-1,box,cyl,mat)
