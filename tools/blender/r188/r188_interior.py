"""R188 blue longitudinal benches, closed storm bulkheads and cab supports."""
import math
from mathutils import Vector

from build_r211 import box,cyl,mesh
from r142_geometry import Panels,rounded,solidify,quad,panel
from r188_art import side_quad
from r188_body import BASE,END,INNER,FLOOR,CEILING,CAB_WALL,DOORS,door_hole,flank_windows


def floor(tier,p):
    cargo=box("R188 Continuous Full-Length Anti-Slip Floor",(0,0,FLOOR-.053),
              (2*INNER+.049,2*END-.156,.106),p["floor"],.004 if tier!="far" else 0)
    if tier!="far":
        raster_uv=cargo.data.uv_layers.new(name="UVMap")
        for polygon in cargo.data.polygons:
            for index in polygon.loop_indices:
                co=cargo.data.vertices[cargo.data.loops[index].vertex_index].co
                raster_uv.data[index].uv=(co.x*1.21,co.y*.940)
    return cargo


def liner(role,tier,p):
    for side in (-1,1):
        steps=5 if tier=="near" else 2
        lining=Panels()
        holes=[door_hole(y,steps) for y in DOORS[role][side]]
        holes.extend(rounded(y,z,w+.030,h+.033,.11,steps) for y,z,w,h,_ in flank_windows(role,side))
        outline=[(-END+.085,FLOOR-.028),(END-.088,FLOOR-.028),
                 (END-.088,3.141),(-END+.085,3.141)]
        lining.cut(outline,holes,lambda y,z:(side*INNER,y,z),"Sheet")
        solidify(lining.make("R188 Continuous Ivory Passenger Liner",[p["wall"]]),.011,0)
        box("R188 Warm Interior Panel Base Sweep",(side*(INNER-.019),0,FLOOR+.110),
            (.021,2*END-.170,.014),p["warm_trim"],.002)
        runs=[(-END+.106, END-.106)]
        for center in DOORS[role][side]:
            runs=[fragment for lo,hi in runs for fragment in
                  [(lo,min(hi,center-.703)),(max(lo,center+.703),hi)] if fragment[1]-fragment[0]>.079]
        for lo,hi in runs:
            box("R188 Low Floor Kick Plate",(side*(INNER-.016),.5*(lo+hi),FLOOR+.063),
                (.021,hi-lo,.119),p["dark"],.004)
            box("R188 Wall and Vestibule Breaker Bead",(side*(INNER-.012),.5*(lo+hi),2.02),
                (.024,hi-lo,.018),p["warm_trim"],.004)


def bench(side,y,size,tier,p):
    # The molded blue seat/back is one cross-section sweep, with rolled edges.
    profile=[(.691,1.561),(.742,1.533),(.977,1.545),(1.095,1.641),
             (1.134,1.843),(1.177,2.104),(1.219,2.111),
             (1.230,2.052),(1.195,1.788),(1.141,1.565),
             (1.051,1.484),(.803,1.469),(.720,1.498)]
    if tier=="mid":
        profile=profile[::2]
    rings=[(-size*.5,.962),(-size*.5+.060,1.0),(size*.5-.060,1.0),(size*.5,.962)]
    count=len(profile)
    vertices=[(side*(x+(1-scale)*.303),y+along,1.753+(z-1.753)*scale)
              for along,scale in rings for x,z in profile]
    faces=[tuple(range(count)),tuple(3*count+j for j in reversed(range(count)))]
    for i in range(len(rings)-1):
        for j in range(count):
            next_j=(j+1)%count
            faces.append((i*count+j,i*count+next_j,(i+1)*count+next_j,(i+1)*count+j))
    seat=mesh("R188 Kawasaki Molded Powder Blue Bench",vertices,faces,p["seat"])
    for polygon in seat.data.polygons[2:]:
        polygon.use_smooth=True
    box("R188 Under-Seat Stainless Equipment Housing",(side*.980,y,1.322),
        (.422,size-.083,.326),p["satin"],.028 if tier=="near" else 0)
    if tier=="near":
        for local in (-size*.27,0.0,size*.27):
            for lo,hi in ((.782,.943),(.942,1.053)):
                za=1.543+(lo-.782)*.105
                zb=1.543+(hi-.782)*.145
                cyl("R188 Bench Formed Segmentation Seam",(side*lo,y+local,za),
                    (side*hi,y+local,zb),.0042,p["seat"],7)


def grab_screen(side,along,tier,p):
    thick=.0185 if tier=="near" else .017
    quality=10 if tier=="near" else 7
    arc=[(side*.708,along,1.484),(side*.692,along,1.891),
         (side*.734,along,2.167),(side*.824,along,2.285),
         (side*.978,along,2.346),(side*1.194,along,2.335)]
    for a,b in zip(arc,arc[1:]):
        cyl("R188 Formed Diagonal Seat Guard",a,b,thick,p["trim"],quality)
    levels=[(1.615,1.805),(1.787,2.024),(1.959,2.231)] if tier=="near" else [(1.665,1.863),(1.920,2.174)]
    for a,b in levels:
        cyl("R188 Diagonal Guard Rail",(side*.711,along,a),(side*1.188,along,b),
            thick*.83,p["trim"],quality)
    if tier=="near":
        for z in (1.566,2.331):
            box("R188 Guard Rail Mounting Flange",(side*1.196,along,z),
                (.059,.062,.086),p["warm_trim"],.009)


def bench_zones(role,tier,p):
    for side in (-1,1):
        doors=sorted(DOORS[role][side])
        # Seat banks cannot intrude into the real door openings.
        spans=[(a+.824,b-.824) for a,b in zip(doors,doors[1:])]
        near_end=-END+.407
        far_end=CAB_WALL-.224 if role=="A" else END-.421
        spans+=[(near_end,doors[0]-.883),(doors[-1]+.892,far_end)]
        for lo,hi in spans:
            span=hi-lo
            if span<.529: continue
            bench(side,.5*(lo+hi),span,tier,p)
            screens=(lo+.045,hi-.048) if tier=="near" else (lo+.045,)
            for y in screens:
                grab_screen(side,y,tier,p)
        for y in doors:
            for local in ((-.805,.807) if tier=="near" else (.807,)):
                at=y+local
                cyl("R188 Vestibule Standing Pole",(side*.581,at,1.179),(side*.581,at,3.215),
                    .023,p["trim"],10 if tier=="near" else 7)
                if tier=="near":
                    for z,h in ((1.194,.045),(3.206,.056)):
                        cyl("R188 Pole Foot and Top Collar",(side*.581,at,z-h*.5),
                            (side*.581,at,z+h*.5),.041,p["warm_trim"],11)


def roof_climate(role,tier,p):
    if tier=="far":
        return
    upper=CAB_WALL-.009 if role=="A" else END-.116
    length=upper+END-.194
    centre=(upper-END+.194)*.5
    box("R188 Off-White Central Head Liner",(0,centre,CEILING+.015),(.866,length,.036),p["ceiling"],.007)
    for side in (-1,1):
        beam=box("R188 Stiffened Light Trough",(side*.912,centre,3.213),
                 (.259,length,.081),p["ceiling"],.016)
        if tier=="near":
            for y in (-6.10,-3.04,.0,3.12,6.20):
                if y+1.436>upper: continue
                box("R188 Frosted Fluorescent Diffuser",(side*.935,y,3.171),(.099,2.851,.036),
                    p["light"],.010)
                for k in (-1,1):
                    box("R188 Light Track Cap",(side*.935,y+k*1.451,3.173),(.121,.027,.037),
                        p["warm_trim"],.004)
            for x in (.384,.441,.535):
                box("R188 Longitudinal HVAC Grille",(side*x,centre,3.232),(.014,length,.020),
                    p["dark"],.003)
        else:
            box("R188 Continuous Fluorescent Batten",(side*.935,centre,3.174),(.103,length,.027),
                p["light"],.004)
        if tier=="near":
            for y in (-5.85,-1.95,1.96,5.83):
                if y+1.4>upper: continue
                cyl("R188 Ceiling Stainless Grab Rail",(side*.563,y-1.42,3.052),
                    (side*.563,y+1.42,3.052),.016,p["trim"],9)
                cyl("R188 Roof Rail Hanger",(side*.563,y,3.044),
                    (side*.603,y,3.238),.017,p["trim"],8)
            for y in (-4.65,.18,4.84):
                if y+.981>upper: continue
                # A shallow sloping LED strip between the window line and ceiling.
                quad("R188 Flushing Strip Above Vestibule",[
                    (side*1.174,y+side*.977,3.054),(side*1.174,y-side*.977,3.054),
                    (side*1.020,y-side*.977,3.146),(side*1.020,y+side*.977,3.146)],p["strip"])
    if tier=="near":
        for y in (-4.54,.08,4.73):
            if y+1.03>upper: continue
            box("R188 Ceiling Service Grille",(0,y,3.223),(.716,1.45,.031),p["warm_trim"],.008)
            verts=[]; faces=[]
            for j in range(28):
                at=y-.659+j*.049
                i=len(verts)
                verts += [(-.322,at,3.204),(.322,at,3.204),(.322,at+.013,3.204),(-.322,at+.013,3.204)]
                faces.append((i,i+1,i+2,i+3))
            mesh("R188 Ceiling Vent Stamped Dark Slits",verts,faces,p["dark"])


def bulkheads(role,tier,p):
    if tier=="far":
        return
    for end in (-1,1):
        if role=="A" and end>0:
            at=CAB_WALL
        else:
            at=end*(END-.143)
        # Clear center window in a closed bulkhead (not a fictitious open gangway).
        plate=[(-INNER,FLOOR),(INNER,FLOOR),(INNER,3.243),(-INNER,3.243)]
        hole=rounded(0,2.632,.459,.872,.109,5)
        panel("R188 Closed End Bulkhead",plate,[hole],lambda x,z:(x,at,z),p["wall"],.035)
        portal=rounded(0,2.181,.791,2.046,(.085,.085,.025,.025),5)
        panel("R188 Closed End Door Inner Stainless",portal,[hole],
              lambda x,z:(x,at-end*.028,z),p["satin"],.020)
        quad("R188 Closed Door Glass Viewport",[(-.210,at-end*.034,2.209),
             (.210,at-end*.034,2.209),(.210,at-end*.034,3.055),(-.210,at-end*.034,3.055)],p["cab_glass"])
        if tier=="near":
            box("R188 Emergency Release Housing",(.547,at-end*.028,2.234),
                (.186,.066,.291),p["warm_trim"],.014)
            cyl("R188 Emergency Release Plunger",(.545,at-end*.055,2.255),
                (.545,at-end*.083,2.255),.042,p["status"],12)
            cyl("R188 Intercar Inside Safety Grip",(.589,at-end*.069,1.486),
                (.589,at-end*.069,2.018),.019,p["trim"],10)
    if role=="A":
        box("R188 Kawasaki Driver Console",(-.736,7.166,1.973),(.834,.424,.129),
            p["dark"],.023 if tier=="near" else .008)
        box("R188 Black Operator Seat Base",(-.752,6.680,1.596),(.451,.400,.116),p["dark"],.039)
        box("R188 Black Operator Seat Back",(-.751,6.478,1.878),(.443,.121,.421),p["dark"],.038)
        cyl("R188 Adjustable Operator Seat Column",(-.751,6.681,FLOOR),(-.751,6.681,1.544),
            .048,p["satin"],11)
        if tier=="near":
            box("R188 Cab Radio Shelf",(.762,6.572,1.907),(.652,.243,.081),p["warm_trim"],.014)
            for x in (-1.007,-.948,-.895,-.835,-.778,-.702,-.621,-.545):
                box("R188 Cab Console Pushbutton",(x,7.217,2.045),(.032,.036,.012),
                   p["status"] if x<-.92 else p["warm_trim"],.004)


def build(role,tier,p):
    floor(tier,p)
    if tier=="far":
        return
    liner(role,tier,p)
    bench_zones(role,tier,p)
    roof_climate(role,tier,p)
    bulkheads(role,tier,p)
