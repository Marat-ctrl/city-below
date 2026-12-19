"""Public R160 passenger saloon and visible driver-cab furnishing."""
import bpy

import r160_shell as s
from r160_mesh import box, cylinder, mesh, tube, uv_world


def seat_bays(kind):
    stations=sorted(s.DOORS[kind])
    result=[(a+s.DOOR_WIDTH*.5+.106,b-s.DOOR_WIDTH*.5-.106,6)
            for a,b in zip(stations,stations[1:])]
    result.insert(0,(-s.END+.463,stations[0]-s.DOOR_WIDTH*.5-.089,2))
    stop=s.CREW_PARTITION-.052 if kind=="A" else s.END-.463
    result.append((stations[-1]+s.DOOR_WIDTH*.5+.071,stop,1 if kind=="A" else 2))
    return result


def seat(name,flank,y0,y1,count,m,quality):
    profile=[(.796,.414),(.810,.394),(1.119,.390),(1.272,.466),
             (1.365,.708),(1.383,.876),(1.355,.916),(1.322,.893),
             (1.274,.669),(1.206,.482),(1.043,.451),(.822,.440)]
    points=[(flank*x,y,s.FLOOR+z) for y in (y0,y1) for x,z in profile]
    n=len(profile)
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n))
    if flank<0:
        faces=[f[::-1] for f in faces]
    mesh(name,points,faces,m["seat"],range(2,len(faces)),closed=True)
    mid=(y0+y1)*.5
    box(name+"_Cantilever",(flank*1.178,mid,s.FLOOR+.282),
        (.367,y1-y0-.047,.120),m["inner_metal"],.014)
    if quality=="high":
        for mark in range(1,count):
            y=y0+(y1-y0)*mark/count
            tube(name+"_Seat_Shallow_Rib",[(flank*x,y,s.FLOOR+z+.002)
                    for x,z in [(.851,.444),(1.050,.455),(1.182,.480),(1.281,.696),(1.326,.881)]],
                 .0035,m["seat_cut"],6)
        for y in (y0+.104,y1-.104):
            box(name+"_Underseat_Screen",(flank*1.092,y,s.FLOOR+.228),
                (.041,.187,.103),m["steel_trim"],.003)


def windscreen(name,flank,y,m,quality):
    d=flank
    z=s.FLOOR
    paths=[(d*.806,y,z+.442),(d*.795,y,z+.925),(d*.826,y,z+1.376),
           (d*.929,y,z+1.684),(d*1.082,y,z+1.853),(d*1.258,y,z+1.942)]
    tube(name+"_Curved_Windscreen_Frame",paths,.019,m["rails"],10 if quality=="high" else 7)
    for i,base in enumerate((.575,.709,.848,.991,1.133)):
        cylinder(name+f"_Horizontal_Grab_{i}",(d*.804,y,z+base),(d*1.358,y,z+base+.259),
                 .0127,m["rails"],8)
    cylinder(name+"_Wall_Return",(d*1.33,y,z+.62),(d*1.419,y,z+.62),.013,m["rails"],8)


def cab_partition(m,signs):
    y=s.CREW_PARTITION
    f=s.FLOOR
    for side in (-1,1):
        box("Crew_Stainless_Bulkhead",(side*.928,y,f+1.071),(.953,.062,2.142),m["inner_metal"],.02)
    box("Crew_Center_Door",(0,y,f+.887),(.894,.072,1.774),m["inner_metal"],.012)
    box("Crew_Upper_Transom",(0,y,f+1.959),(.902,.067,.381),m["inner_metal"],.013)
    box("Crew_Door_Compact_Dark_Window",(.016,y-.04,f+1.370),(.272,.020,.420),m["lens"],.042)
    signs.plate("Crew_Display","saloon-info",(0,y-.06,f+2.005),.626,.097,"rear",.65)
    box("Cab_Console_Main_Deck",(.843,8.666,f+.925),(1.018,.538,.127),m["console"],.027)
    box("Cab_Console_Left_Footwell",(.831,8.859,f+.454),(.858,.257,.809),m["inner_metal"],.016)
    box("Cab_Console_Keybed",(.843,8.550,f+1.020),(.798,.264,.039),m["graphite"],.013)
    panel=box("Cab_Status_Monitor",(.631,8.745,f+1.168),(.409,.045,.243),m["lens"],.019)
    panel.rotation_euler.x=.12
    box("Cab_Driver_Seat",(.879,7.925,f+.469),(.497,.438,.104),m["console"],.032)
    box("Cab_Driver_Seat_Back",(.879,7.727,f+.737),(.504,.105,.474),m["console"],.028)
    cylinder("Cab_Driver_Seat_Pedestal",(.879,7.912,f+.04),(.879,7.912,f+.472),
             .076,m["inner_metal"],14)
    cylinder("Cab_Controller_Grip",(.931,8.430,f+1.063),(.994,8.426,f+1.157),.026,m["console"],12)
    for row in (-1,1):
        for i in range(5):
            color=("lamp_dim" if i in (0,3) else "graphite")
            box("Cab_Console_Indicator",(.744+.068*i,8.550+.062*row,f+1.043),
                (.030,.026,.008),m[color],.004)
    tube("Cab_Windscreen_Grip",[(.435,8.951,f+1.137),(.435,8.946,f+1.535)],
         .014,m["rails"],8)


def build(kind,m,signs,quality):
    if quality=="far":
        return
    floor=s.FLOOR
    fore=s.CREW_PARTITION if kind=="A" else s.END-.025
    deck=box("Passenger_Speckled_Vinyl_Deck",(0,0,floor-.026),(2.854,17.966,.052),m["deck"])
    uv_world(deck,(0,1),(1.65,2.32))
    ymid=(fore-s.END)*.5
    length=fore+s.END-.054
    box("Passenger_Ceiling_The_Continuous_Plane",(0,ymid,3.319),(1.782,length,.061),m["ceiling"],.013)
    for flank in (-1,1):
        for span in (-1,1):
            box("Saloon_Linear_Light_Cove",(flank*1.04,ymid+span*length*.25,3.277),
                (.201,length*.5-.073,.052),m["ceiling"],.012)
            box("Saloon_Light_Diffuser",(flank*1.035,ymid+span*length*.25,3.244),
                (.158,length*.5-.097,.020),m["lamp"],.006)
        for air in (.232,.473):
            box("Saloon_Ceiling_Return_Air",(flank*air,ymid,3.279),
                (.032,length-.09,.020),m["graphite"],.003)
        for i,(start,end,count) in enumerate(seat_bays(kind)):
            assert end>start and end-start>.32,(kind,start,end)
            label=f"Saloon_Bench_{flank}_{i}"
            seat(label,flank,start,end,count,m,quality)
            if quality=="high":
                if i!=0:
                    windscreen(label+"_Near",flank,start-.016,m,quality)
                if i!=4:
                    windscreen(label+"_Far",flank,end+.016,m,quality)
                tube(label+"_Continuous_Grab",[(flank*x,y,z) for x,y,z in
                     ((1.205,start,3.215),(1.035,start+.107,3.050),
                      (1.035,end-.107,3.050),(1.205,end,3.215))],.0159,m["rails"],10)
        if quality=="high":
            for j,y in enumerate(s.DOORS[kind]):
                fore_panel=fore-.05
                if y+.688<fore_panel:
                    box(f"Cabin_Door_Header_{flank}_{j}",(flank*1.350,y,3.164),
                        (.131,.731,.122),m["inner_metal"],.008)
            facing="left" if flank>0 else "right"
            for y in (4.013,-4.732) if flank>0 else (.025,):
                signs.plate("Saloon_Flexible_Info_Display","find-f",
                            (flank*1.408,y,3.118),.965,.185,facing,.70)
            signs.plate("Saloon_Priority_Seat","priority",(flank*1.418,-7.898,2.164),
                        .284,.056,facing)
    if quality=="high":
        for y in s.DOORS[kind]:
            cylinder("Saloon_Central_Stanchion",(0,y,floor+.003),(0,y,3.298),
                     .018, m["rails"],14)
        for y in (-7.15,-3.15,1.32,5.75):
            if y>=fore-.22:
                continue
            box("Ceiling_Speaker_Recess",(0,y,3.286),(.228,.165,.010),m["inner_metal"],.006)
        signs.plate("Rear_Crosscar_VMS","saloon-info",(0,-s.END+.057,3.141),
                    .760,.094,"front",.72)
        if kind=="A":
            cab_partition(m,signs)
