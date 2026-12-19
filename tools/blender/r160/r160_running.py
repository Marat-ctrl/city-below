"""Visible Kawasaki truck and underbody envelopes from the R160 side elevation."""
import math

import r160_shell as s
from r160_mesh import box, cylinder, mesh, tube


def wheel(name,side,y,m,quality):
    radius=s.RADIUS
    profile=[
        (0,radius-.033),(.011,radius+.021),(.028,radius+.019),
        (.046,radius),(.132,radius),(.151,radius-.018),
        (.155,radius-.041),(.135,radius-.112),(.155,.153),
    ] if quality=="high" else [
        (0,radius+.021),(.030,radius+.021),(.044,radius),
        (.140,radius),(.155,radius-.025),
    ]
    n=28 if quality=="high" else 16 if quality=="mid" else 12
    offset=(53.375*.0254)*.5
    pts=[(side*(offset+x),y+r*math.cos(math.tau*i/n),radius+r*math.sin(math.tau*i/n))
         for x,r in profile for i in range(n)]
    last=(len(profile)-1)*n
    faces=[tuple(range(n-1,-1,-1)),tuple(range(last,last+n))]
    for j in range(len(profile)-1):
        for i in range(n):
            a=j*n+i
            b=j*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    if side<0:
        faces=[face[::-1] for face in faces]
    obj=mesh(name,pts,faces,m["wheel"],range(2,len(faces)),closed=True)
    obj.data.materials.append(m["truck"])
    obj.data.polygons[0].material_index=1
    obj.data.polygons[1].material_index=1
    obj["nominal_tread_diameter_m"]=.8636


def side_frame(name,side,center,m):
    profile=[(-1.29,.50),(-1.239,.667),(-.768,.709),(-.564,.818),(.558,.818),
             (.771,.711),(1.235,.671),(1.29,.50),(1.085,.464),(.688,.545),
             (-.710,.543),(-1.062,.464)]
    pts=[(side*x,center+y,z) for x in (.831,1.119) for y,z in profile]
    n=len(profile)
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n))
    if side<0:
        faces=[face[::-1] for face in faces]
    return mesh(name,pts,faces,m["truck"],closed=True)


def trucks(m,quality):
    for name,y in (("Front",s.TRUCK),("Rear",-s.TRUCK)):
        truck=f"Truck_{name}"
        box(truck+"_Cross_Bolster",(0,y,.765),(1.96,.367,.184),m["truck"],.021 if quality=="high" else 0)
        for side in (-1,1):
            tag=f"{truck}_Left" if side<0 else f"{truck}_Right"
            side_frame(tag+"_SideFrame",side,y,m)
            if quality!="far":
                cylinder(tag+"_Secondary_Air_Spring",(side*.72,y,.813),
                         (side*.72,y,1.010),.224,m["rubber"],20 if quality=="high" else 12)
                box(tag+"_Third_Rail_Shoe_Beam",(side*1.168,y,.308),(.125,1.286,.076),
                    m["graphite"],.012 if quality=="high" else 0)
            for i,axis in enumerate((y-s.AXLE*.5,y+s.AXLE*.5),1):
                prefix=f"{tag}_Axle{i}"
                wheel(prefix+"_Wheel",side,axis,m,quality)
                if side<0:
                    cylinder(truck+f"_Axle_{i}",(-1.037,axis,s.RADIUS),(1.037,axis,s.RADIUS),
                             .082,m["truck"],12)
                box(prefix+"_Bearing",(side*1.036,axis,.467),(.228,.304,.286),m["truck"],
                    .018 if quality=="high" else 0)
                if quality=="high":
                    cylinder(prefix+"_Journal_Cover",(side*1.135,axis,.447),
                             (side*1.166,axis,.447),.110,m["steel_trim"],16)
                    center=(side*.999,axis+(y-axis)*.134,.634)
                    line=[(center[0]+math.cos(i*math.tau/8)*.054,
                           center[1]+math.sin(i*math.tau/8)*.054,center[2]+.135*i/25) for i in range(26)]
                    tube(prefix+"_Primary_Spring",line,.013,m["truck"],7)
                    box(prefix+"_Brake_Block",(side*.876,axis-.229,.595),(.154,.095,.135),
                        m["graphite"],.009)
        if quality=="high":
            for y2 in (y-.60,y+.64):
                box(truck+"_Traction_Motor_Housing",(.186,y2,.415),(.583,.371,.244),
                    m["sill"],.023)


def underfloor(m,quality):
    box("R160_Underfloor_Structural_Center_Sill",(0,0,.987),(1.762,17.83,.166),m["sill"])
    components=(("Ventilated_Converter",1,-3.094,1.961,.423),("Auxiliary_Unit",1,1.788,1.214,.379),
                ("Battery_Case",-1,-.971,1.620,.398),("Electrical_Cabinet",-1,3.117,1.197,.356),
                ("Air_Equipment",-1,-3.743,1.912,.392))
    for label,side,y,length,height in components:
        box("Underfloor_"+label,(side*.915,y,.976-height*.5),(.716,length,height),m["graphite"],
            .024 if quality=="high" else 0)
        if quality!="far":
            box("Underfloor_"+label+"_Access_Cover",(side*1.277,y,.968-height*.48),
                (.041,length-.143,height-.113),m["sill"],.011)
        if quality=="high":
            for j in range(6):
                box("Underfloor_"+label+"_Slots",(side*1.301,y,.827-.023*j),
                    (.011,length*.60,.012),m["truck"],.001)
    for end in (-1,1):
        box("R160_Coupler_Mount",(0,end*8.878,.836),(.678,.321,.194),m["truck"],.016)
        cylinder("R160_Coupler_Shank",(0,end*8.855,.768),(0,end*9.101,.768),.080,m["truck"],12)
        box("R160_Coupler_Head",(0,end*(s.PITCH*.5-.075),.763),(.275,.150,.166),m["sill"],
            .017 if quality=="high" else 0)


def build(m,quality):
    underfloor(m,quality)
    trucks(m,quality)
