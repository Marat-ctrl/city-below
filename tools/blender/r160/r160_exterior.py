"""R160B Siemens fascia, side glass, fixed details, and animated passenger doors."""
import math

import bpy
from mathutils import Matrix

import r160_shell as s
from r160_detail import cab_face, side_skin as close_side_skin
from r160_mesh import aperture_plate, box, cylinder, flat, frame_ring, tube, uv_world


def extent(loop):
    u,v=zip(*loop)
    return ((max(u)+min(u))*.5,(max(v)+min(v))*.5,max(u)-min(u),max(v)-min(v))


def ellipse(cx,cz,rx,rz,n=20):
    return [(cx+rx*math.cos(math.tau*i/n),cz+rz*math.sin(math.tau*i/n)) for i in range(n)]


def front_depth(x,z):
    return s.END+.023+.018*(1-(abs(x)/s.SKIN)**1.7)


def window_rim(name,outer,face,metal,glass,steps,flip=False,width=.035,plane_offset=None):
    a,b,w,h=extent(outer)
    inner=s.rounded(a,b,w-2*width,h-2*width,max(.026,.096-width),steps)
    frame_ring(name+"_Sash",outer,inner,face,metal,flip)
    flat(name+"_Glass",inner,plane_offset or face,glass,flip)


def bumper(end,quality,m):
    points=[]
    n=21 if quality=="high" else 11
    for i in range(n):
        x=-1.426+2*1.426*i/(n-1)
        y=s.ANTICLIMBER-.078*(abs(x)/1.426)**2
        points.append((x,end*y,1.085))
    for z,rad,media in ((1.081,.018,"sill"),(1.111,.020,"graphite"),(1.145,.017,"steel_trim")):
        row=[(x,end*(abs(y)-rad),z) for x,y,_ in points]
        tube(f"End_Buffing_Rib_{end}_{int(z*1000)}",row,rad,m[media],8 if quality!="far" else 6)


def cab_front(m,signs,quality,steps):
    driver,storm=s.end_holes(True,steps)
    # The upper crown is shared by the two dark cheeks; the stainless storm door interrupts it.
    mask=[(-1.398,1.475),(-1.293,1.377),(-.604,1.319),(-.452,1.400),
          (-.452,3.151),(-.375,3.232),(.375,3.232),(.452,3.151),
          (.452,1.400),(.604,1.319),(1.293,1.377),(1.398,1.475),
          (1.398,3.257),(1.283,3.403),(1.050,3.522),(.756,3.607),
          (.385,3.647),(0,3.654),(-.385,3.647),(-.756,3.607),
          (-1.050,3.522),(-1.283,3.403),(-1.398,3.257)]
    blend=lambda x,z:(x,front_depth(x,z),z)
    mask_obj=aperture_plate("Cab_Black_Fiberglass_Bonnet",mask,[driver],blend,
                            lambda x,z:(x,front_depth(x,z)-.028,z),m["mask"])
    for polygon in mask_obj.data.polygons:
        if polygon.normal.y>.65:
            polygon.use_smooth=True
    window_rim("Cab_Driver_Windscreen",driver,blend,m["rubber"],m["glass"],steps,
                width=.026,plane_offset=lambda x,z:(x,front_depth(x,z)-.008,z))
    door_outline=s.rounded(0,2.218,.865,1.984,.102,steps)
    door=aperture_plate("Cab_Stainless_Storm_Door",door_outline,[storm],
                        lambda x,z:(x,s.END+.033,z),lambda x,z:(x,s.END+.006,z),m["side"])
    uv_world(door,(0,2),(2.0,2.1))
    window_rim("Cab_Storm_Window",storm,lambda x,z:(x,s.END+.039,z),
                m["steel_trim"],m["glass"],steps,width=.014,
                plane_offset=lambda x,z:(x,s.END+.031,z))

    house=s.rounded(0,3.397,.419,.298,.047,steps)
    flat("Cab_Route_Electronic_Housing",house,lambda x,z:(x,s.END+.048,z),m["rubber"],True)
    signs.plate("Cab_Route_Print_F","route-f",(0,s.END+.050,3.399),.256,.256,"front",1.3)
    if quality!="far":
        signs.plate("Cab_US_Flag","flag",(-.900,s.END+.046,2.960),.423,.219,"front")
        for idx,(z,mid) in enumerate(((2.544,2.115),(2.261,1.814),(1.997,1.485))):
            points=[(-.411,s.END+.049,z),(-.215,s.END+.088,(z+mid)*.5),
                    (0,s.END+.094,mid),(.215,s.END+.088,(z+mid)*.5),(.411,s.END+.049,z)]
            tube("Cab_Storm_Sagging_Cable_"+str(idx),points,.016,m["graphite"],8)
        if quality=="mid":
            tube("Cab_Driver_Wiper",[(1.031,s.END+.051,2.280),(.949,s.END+.056,2.631),
                (.824,s.END+.056,3.095)],.010,m["graphite"],8)
        box("Cab_Storm_Handle",(.352,s.END+.048,2.083),(.034,.033,.162),m["steel_trim"],.009)

    for flank in (-1,1):
        for key,x,z,r,lit in (("Outer",1.082,1.612,.085,False),("Inner",.758,1.519,.083,True)):
            y=front_depth(flank*x,z)
            name=f"Cab_{key}_Lamp_{flank}"
            if quality!="far":
                cylinder(name+"_Retaining_Ring",(flank*x,y-.004,z),(flank*x,y+.017,z),r+.019,m["steel_trim"],20)
            cylinder(name+"_Lens",(flank*x,y+.013,z),(flank*x,y+.026,z),r,
                     m["white_lamp"] if lit else m["lens"],14 if quality=="far" else 24)
        c=flank*1.015
        flat(f"Cab_Lower_Fascia_Rebate_{flank}",ellipse(c,1.213,.310,.039),
             lambda x,z:(x,s.END+.024,z),m["sill"],True)
    if quality=="high":
        cab_face(m,front_depth)
    bumper(1,quality,m)


def passenger_end(end,m,quality,steps):
    holes=s.end_holes(False,steps)
    dot=round(end*s.END,3)
    transform=lambda x,z:(x,dot+end*.015,z)
    reverse=lambda x,z:(x,dot+end*.003,z)
    for k,flank in enumerate((-1,1)):
        aperture=holes[k+1]
        lid=s.rounded(flank*.218,2.236,.419,1.885,.056,steps)
        section=aperture_plate(f"End_{end}_Sliding_Safety_Door_{flank}",lid,[aperture],
                              transform,reverse,m["side"])
        uv_world(section,(0,2),(2.0,2.1))
    for i,window in enumerate(holes):
        window_rim(f"End_{end}_Window_{i}",window,
                   lambda x,z:(x,dot+end*.018,z),m["rubber"],m["glass"],steps,flip=end<0,width=.015)
    if quality!="far":
        for z,drop in ((2.259,.37),(1.981,.35),(1.679,.30)):
            tube("Coupling_Safety_Barrier",[(x,end*(s.END+.024+dy),z-d)
                 for x,dy,d in ((-.62,0,0),(-.35,.028,drop*.55),(0,.045,drop),
                                (.35,.028,drop*.55),(.62,0,0))],.012,m["graphite"],8)
    bumper(end,quality,m)


def side_skin(kind,m,signs,quality,steps):
    number=8843 if kind=="A" else 8844
    for flank in (-1,1):
        facing="right" if flank>0 else "left"
        for tag,hole in s.side_windows(kind,steps):
            side=lambda y,z:(flank*(s.SKIN+.003),y,z)
            pane=lambda y,z:(flank*(s.SKIN-.009),y,z)
            window_rim(f"Side_{tag}_Window",hole,side,m["steel_trim"],m["glass"],steps,
                      flip=flank<0,width=.035,plane_offset=pane)
            a,b,w,h=extent(hole)
            box("Side_Window_Horizontal_Sash",(flank*(s.SKIN+.005),a,b+.207),
                (.012,w-.07,.031),m["steel_trim"],.003 if quality=="high" else 0)
        if quality!="far":
            for y in (-7.92,7.26 if kind=="A" else 7.87):
                signs.plate("Car_Number",f"r160-number-{number}",
                            (flank*(s.SKIN+.008),y,2.973),.354,.140,facing)
            signs.plate("Side_Service_Display","side-destination",
                        (flank*(s.SKIN+.009),-.477,2.743),.578,.155,facing,.8)
            limits=[-s.END+.075]
            for door in sorted(s.DOORS[kind]):
                limits.extend((door-s.DOOR_WIDTH*.5-.027,door+s.DOOR_WIDTH*.5+.027))
            limits.append(s.END-.075)
            for low,high in zip(limits[::2],limits[1::2]):
                box("Side_Sill_Stainless_Seam",(flank*(s.SKIN+.001),(low+high)*.5,1.377),
                    (.014,high-low,.025),m["steel_trim"])
            for y in (-4.65,.252,4.008 if kind=="A" else 4.515):
                cylinder("Side_Inspection_Plug",(flank*s.SKIN,y,1.541),
                         (flank*(s.SKIN+.010),y,1.541),.056,m["sill"],12)
        for i,y in enumerate(s.DOORS[kind],1):
            box(f"Door_Threshold_{flank}_{i}",(flank*(s.THRESHOLD-.043),y,s.FLOOR-.035),
                (.086,s.DOOR_WIDTH,.074),m["steel_trim"],.005 if quality=="high" else 0)
            outer=s.rounded(y,s.DOOR_Z,s.DOOR_WIDTH+.069,s.DOOR_HEIGHT+.065,.100,steps)
            inner=s.rounded(y,s.DOOR_Z,s.DOOR_WIDTH-.006,s.DOOR_HEIGHT-.003,.077,steps)
            frame_ring(f"Door_Nosing_{flank}_{i}",outer,inner,
                       lambda yy,zz:(flank*(s.SKIN+.003),yy,zz),m["steel_trim"],flank<0)
            if quality=="high":
                # R160 has small side indicators, not the R211 door-jamb LED ladders.
                cylinder("Door_Status_Segment",(flank*(s.SKIN+.006),y+.731,2.994),
                         (flank*(s.SKIN+.012),y+.731,2.994),.017,m["lens"],12)
    if quality=="high":
        close_side_skin(kind,m)


def passenger_doors(kind,m,signs,quality,steps):
    leaf_w=s.DOOR_WIDTH*.5-.006
    for flank in (-1,1):
        side_letter="R" if flank>0 else "L"
        facing="left" if flank>0 else "right"
        for index,y in enumerate(s.DOORS[kind],1):
            for direction,code in ((1,"F"),(-1,"R")):
                center=y+direction*s.DOOR_WIDTH*.25
                pivot=None
                if quality=="high":
                    pivot=bpy.data.objects.new(f"Door_{side_letter}_{index:02d}_{code}",None)
                    bpy.context.collection.objects.link(pivot)
                    pivot.location=(0,center,0)
                    pivot["travel_m"]=s.DOOR_TRAVEL
                    pivot["godot_z_sign"]=-direction
                outline=s.rounded(center,s.DOOR_Z,leaf_w,s.DOOR_HEIGHT-.018,.050,steps)
                glass=s.rounded(center,2.517,.358,.825,.114,steps)
                shell=aperture_plate("Leaf_Panel",outline,[glass],
                                     lambda yy,zz:(flank*1.473,yy,zz),
                                     lambda yy,zz:(flank*1.442,yy,zz),m["side"])
                uv_world(shell)
                insert=[]
                gx,gy,gw,gh=extent(glass)
                inner=s.rounded(gx,gy,gw-.063,gh-.061,.084,steps)
                pane=flat("Leaf_Window_Glass",inner,lambda yy,zz:(flank*1.464,yy,zz),
                          m["glass"],flank<0)
                insert.extend([shell,pane])
                for name,x,flip in (("Outer",1.476,flank<0),("Inner",1.439,flank>0)):
                    insert.append(frame_ring("Leaf_Window_"+name,glass,inner,
                                  lambda yy,zz:(flank*x,yy,zz),m["rubber"],flip))
                insert.append(box("Leaf_Meeting_Seal",(flank*1.453,center-direction*leaf_w*.49,2.108),
                                  (.045,.012,1.895),m["rubber"]))
                if quality=="high":
                    insert.append(signs.plate("Leaf_Print_Lean","lean",(flank*1.439,center,2.005),
                                               .260,.045,facing))
                    insert.append(signs.plate("Leaf_Print_Hold","hold",(flank*1.439,center,2.981),
                                               .263,.045,facing))
                if pivot:
                    for part in insert:
                        part.parent=pivot
                        part.matrix_parent_inverse=Matrix.Translation((0,-center,0))


def roof_detail(m,quality):
    if quality=="far":
        return
    for row in (-1,1):
        for x,z in ((.943,3.572),(1.086,3.521),(1.171,3.487)):
            tube("R160_Roof_Longitudinal_Channel",[(row*x,y,z) for y in (-8.94,-8.81,8.81,8.94)],
                 .009,m["steel_trim"],8)
    for y in (-5.28,5.28):
        box("R160_HVAC_Flat_Top_Assembly",(0,y,3.635),(1.53,2.20,.055),m["roof"],.016)
        if quality=="high":
            for band in (-1,1):
                for i in range(13):
                    yc=y+(i-6)*.136
                    box("R160_HVAC_Vent_Opening",(band*.341,yc,3.663),(.405,.038,.004),m["graphite"])
