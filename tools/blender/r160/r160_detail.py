"""Close fittings on the R160B fascia, door bays, and passenger saloon."""
import math

import r160_shell as s
from r160_mesh import aperture_plate, box, cylinder, frame_ring, tube


def ellipse(x, z, radius, sides=24):
    return [(x+radius*math.cos(math.tau*i/sides),z+radius*math.sin(math.tau*i/sides))
            for i in range(sides)]


def cab_face(m, depth):
    for side in (-1,1):
        for x,z,radius,lit in ((1.082,1.612,.085,False),(.758,1.519,.083,True)):
            x *= side
            y=depth(x,z)
            name="Cab_Headlamp" if lit else "Cab_Marker_Lamp"
            for outer,inner,lift,stock in ((radius+.014,radius-.003,.031,"rubber"),
                                           (radius-.004,radius-.014,.034,"steel_trim")):
                frame_ring(name+"_Seal",ellipse(x,z,outer),ellipse(x,z,inner),
                           lambda xx,zz:(xx,y+lift,zz),m[stock],True)
            if not lit:
                outer=ellipse(x,z,radius-.023)
                inner=ellipse(x,z,radius-.029)
                frame_ring("Marker_Inner_Reflection",outer,inner,
                           lambda xx,zz:(xx,y+.031,zz),m["lens"],True)
        for z in (1.956,2.469,2.983):
            x=side*1.287
            y=depth(x,z)
            box("Bonnet_Flange_Fastener",(x,y+.006,z),(.028,.014,.072),m["steel_trim"],.003)
            cylinder("Bonnet_Flange_Pin",(x,y+.012,z),(x,y+.018,z),.008,m["graphite"],8)

    storm_y=s.END+.033
    gasket=s.rounded(0,2.216,.901,2.015,.104,4)
    door=s.rounded(0,2.216,.865,1.979,.085,4)
    frame_ring("Storm_Door_Perimeter_Seal",gasket,door,
               lambda x,z:(x,storm_y+.005,z),m["rubber"],True)
    for z in (1.646,2.250,2.994):
        x=-.422
        box("Storm_Door_Hinge_Leaf",(x,storm_y+.012,z),(.065,.024,.044),m["steel_trim"],.004)
        cylinder("Storm_Door_Hinge_Pin",(x-.027,storm_y+.023,z-.026),
                 (x-.027,storm_y+.023,z+.026),.012,m["steel_trim"],12)
    start=(1.041,s.END+.047,2.170)
    tip=(.928,s.END+.062,2.799)
    cylinder("Windscreen_Wiper_Pivot",(start[0],start[1]-.015,start[2]),
             (start[0],start[1]+.016,start[2]),.039,m["rubber"],16)
    tube("Windscreen_Wiper_Bent_Arm",[start,(1.004,s.END+.066,2.359),tip],.009,m["graphite"],10)
    tube("Windscreen_Wiper_Blade",[(.886,s.END+.069,3.027),tip,(.970,s.END+.065,2.546)],
         .011,m["rubber"],10)
    tube("Windscreen_Lower_Grab",[(x,s.END+dy,z) for x,dy,z in
         ((.562,.040,1.996),(.619,.078,1.940),(1.073,.078,1.940),(1.132,.040,1.996))],
         .011,m["steel_trim"],8)


def side_skin(kind,m):
    for side in (-1,1):
        for y in (-4.65,.252,4.008 if kind=="A" else 4.515):
            z=1.541
            for outer,inner,depth,stock in ((.068,.056,.005,"reveal"),(.055,.047,.012,"rubber"),
                                           (.045,.038,.014,"steel_trim")):
                frame_ring("Flush_Inspection_Plug_Rim",ellipse(y,z,outer,16),ellipse(y,z,inner,16),
                           lambda yy,zz:(side*(s.SKIN+depth),yy,zz),m[stock],side<0)
            cylinder("Flush_Inspection_Plug_Latch",(side*(s.SKIN+.007),y,z),
                     (side*(s.SKIN+.017),y,z),.018,m["graphite"],10)
        for door in s.DOORS[kind]:
            for jamb in (-1,1):
                y=door+jamb*.683
                box("Door_Jamb_Fold",(side*(s.SKIN+.003),y,2.123),
                    (.013,.018,1.734),m["reveal"],.003)
                for z in (1.372,2.859):
                    cylinder("Door_Jamb_Fastener",(side*(s.SKIN+.009),y,z),
                             (side*(s.SKIN+.014),y,z),.007,m["steel_trim"],8)
            box("Threshold_Tread_Face",(side*(s.THRESHOLD-.011),door,s.FLOOR+.003),
                (.018,s.DOOR_WIDTH-.022,.003),m["sill"])
            for strip in (.016,.031):
                box("Threshold_Tuck_Rib",(side*(s.THRESHOLD-strip),door,s.FLOOR+.005),
                    (.003,s.DOOR_WIDTH-.037,.003),m["steel_trim"])


def finish_side_wall(kind,m,signs):
    for side in (-1,1):
        for _,hole in s.side_windows(kind):
            low=min(y for y,_ in hole)
            high=max(y for y,_ in hole)
            bottom=min(z for _,z in hole)
            top=max(z for _,z in hole)
            y,z=(low+high)*.5,(bottom+top)*.5
            width,height=high-low,top-bottom
            outer=s.rounded(y,z,width+.092,height+.084,.136,4)
            inner=s.rounded(y,z,width-.049,height-.040,.098,4)
            aperture_plate("Saloon_Stainless_Window_Shroud",outer,[inner],
                           lambda yy,zz:(side*1.418,yy,zz),
                           lambda yy,zz:(side*1.434,yy,zz),m["inner_metal"])
            box("Saloon_Window_Sill_Return",(side*1.418,y,bottom+.020),(.045,width-.152,.030),
                m["steel_trim"],.006)
        for door in s.DOORS[kind]:
            # Fixed sleeve lies outside the moving door leaves and clear opening.
            around=s.rounded(door,s.DOOR_Z,s.DOOR_WIDTH+.112,s.DOOR_HEIGHT+.089,.115,4)
            aperture=s.rounded(door,s.DOOR_Z,s.DOOR_WIDTH+.007,s.DOOR_HEIGHT+.007,.084,4)
            frame_ring("Saloon_Door_Pocket_Bevel",around,aperture,
                       lambda y,z:(side*1.420,y,z),m["inner_metal"],side>0)
            for offset in (-.699,.699):
                box("Saloon_Door_Pocket_Joint",(side*1.410,door+offset,2.106),
                    (.007,.010,1.695),m["reveal"],.002)
        face="left" if side>0 else "right"
        y=-5.78 if kind=="A" else -5.68
        box("Emergency_Notice_Aluminum_Mount",(side*1.421,y,2.480),(.014,.264,.344),
            m["steel_trim"],.007)
        signs.plate("Emergency_Notice_Print","emergency-notice",(side*1.411,y,2.480),
                    .227,.305,face)


def find_display(side,y,m,signs):
    x=side
    box("FIND_Anodized_Housing",(x*1.407,y,3.115),(.055,.997,.203),m["graphite"],.012)
    box("FIND_Lower_Miter",(x*1.377,y,3.018),(.012,.975,.013),m["steel_trim"],.004)
    box("FIND_Center_Divider",(x*1.373,y+x*.288,3.118),(.010,.012,.159),m["rubber"],.003)
    signs.plate("Saloon_Flexible_Info_Display","find-f",(x*1.377,y,3.117),.954,.170,
                "left" if x>0 else "right",.70)
    for mount in (-.481,.481):
        for z in (3.043,3.192):
            cylinder("FIND_Bezel_Screw",(x*1.383,y+mount,z),(x*1.370,y+mount,z),
                     .007,m["steel_trim"],8)


def ceiling_returns(ymid,length,m):
    for side in (-1,1):
        x=side*.382
        box("Saloon_Return_Air_Recess",(x,ymid,3.281),(.185,length-.085,.021),m["graphite"],.003)
        for edge in (-1,1):
            box("Saloon_Return_Air_Lip",(x+edge*.091,ymid,3.273),(.020,length-.09,.013),
                m["inner_metal"],.003)
        for span in range(7):
            y=ymid+(span-3)*(length-.12)/7
            for lane in (-.043,0,.043):
                box("Saloon_Return_Air_Louver",(x+lane,y,3.269),
                    (.011,(length-.12)/7-.032,.008),m["ceiling"],.002)
    for seam in range(1,7):
        y=ymid+(seam/7-.5)*(length-.12)
        for x,width in ((0,.553),(-.676,.364),(.676,.364)):
            box("Saloon_Ceiling_Panel_Joint",(x,y,3.284),(.995*width,.005,.009),m["reveal"])


def speaker(y,m,signs):
    box("Ceiling_Speaker_Face",(0,y,3.286),(.228,.165,.010),m["inner_metal"],.006)
    signs.plate("Ceiling_Speaker_Perforations","speaker-grille",(0,y,3.279),.189,.119,"ceiling")


def pole(y,m):
    floor=s.FLOOR
    cylinder("Center_Pole_Foot_Rosette",(0,y,floor+.001),(0,y,floor+.018),.046,m["steel_trim"],16)
    cylinder("Center_Pole_Lower",(0,y,floor+.012),(0,y,floor+.844),.018,m["rails"],12)
    cylinder("Center_Pole_Upper",(0,y,floor+1.605),(0,y,3.278),.018,m["rails"],12)
    cylinder("Center_Pole_Ceiling_Rosette",(0,y,3.282),(0,y,3.268),.040,m["steel_trim"],16)
    for side in (-1,1):
        tube("Center_Pole_Loop",[(0,y+side*dy,floor+z)
             for dy,z in ((0,.828),(.108,.933),(.143,1.081),(.143,1.350),
                          (.100,1.490),(0,1.620))],.018,m["rails"],12)
