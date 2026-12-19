"""Bombardier fascia, side glazing and passenger sliding leaves."""
from mathutils import Matrix, Vector

import math

import bpy
import r179_shell as s
from r160_mesh import aperture_plate, box, cylinder, flat, frame_ring, mesh, tube, uv_world


def section_end(end, offset=0, has_cab=False):
    return lambda x,z:(x,s.end_depth(x,end,has_cab=has_cab)+end*offset,z)


def extent(loop):
    u,v = zip(*loop)
    return ((max(u)+min(u))*.5,(max(v)+min(v))*.5,max(u)-min(u),max(v)-min(v))


def glass(name, outline, mapper, reverse, mats, steps, has_flip=False, frame_width=.022, frame="rubber"):
    x,z,w,h = extent(outline)
    reveal = s.rounded(x,z,w-frame_width*2,h-frame_width*2,max(.024,min(w,h)*.109-frame_width*.35),steps)
    sash = frame_ring(name+"_Frame",outline,reveal,mapper,mats[frame],has_flip)
    pane = flat(name+"_Glass",reveal,reverse,mats["glass"],has_flip)
    return sash,pane


def anticlimber(end, quality, mats):
    for level,thick,width in ((1.075,.050,1.446),(1.119,.043,1.452),(1.161,.030,1.458)):
        path = []
        for j in range(13 if quality=="near" else 7):
            x = -width + 2*width*j/(12 if quality=="near" else 6)
            y = s.PITCH*.5 - .028 - .090*(abs(x)/width)**2
            path.append((x,end*y,level))
        tube("Anticlimber_Rib",path,thick*.50,mats["sill"],8 if quality=="near" else 6)


def cab_front(mats, signs, quality, steps):
    driver, storm = s.end_windows(True,steps)
    # The silver brow stays exposed above the black bonnet.
    mask = [(-1.424,1.642),(-1.394,1.494),(-1.299,1.430),(-.593,1.409),
            (-.477,1.463),(-.452,1.546),(-.452,3.019),(-.407,3.102),
            (.421,3.102),(.463,3.024),(.463,1.546),(.501,1.450),
            (.608,1.412),(1.292,1.428),(1.392,1.493),(1.425,1.633),
            (1.425,3.194),(1.308,3.282),(1.182,3.348),(1.025,3.411),
            (.855,3.466),(.643,3.508),(.401,3.534),(0,3.545),
            (-.401,3.534),(-.643,3.508),(-.855,3.466),(-1.025,3.411),
            (-1.182,3.348),(-1.308,3.282),(-1.425,3.194)]
    face, inset = section_end(1,.018,True), section_end(1,.006,True)
    bonnet = aperture_plate("Bombardier_Gloss_Fascia",mask,[driver],face,inset,mats["mask"])
    split = [(0.0,0.0,0.0)]*len(bonnet.data.loops)
    for polygon in bonnet.data.polygons:
        if polygon.normal.y > .65:
            polygon.use_smooth = True
            for index in polygon.loop_indices:
                x = bonnet.data.vertices[bonnet.data.loops[index].vertex_index].co.x
                split[index] = Vector((.186*x/(s.SKIN*s.SKIN),1.0,0.0)).normalized()
    bonnet.data.normals_split_custom_set(split)
    glass("Driver_Windscreen",driver,section_end(1,.021,True),section_end(1,.013,True),mats,steps,True,.024)
    storm_frame = s.rounded(0,2.117,.867,1.955,.082,steps)
    steel_door = aperture_plate("Cab_Storm_Door",storm_frame,[storm],section_end(1,.016,True),
                                 section_end(1,-.027,True),mats["side"])
    uv_world(steel_door,(0,2),(2.0,2.1))
    glass("Storm_Door_Window",storm,section_end(1,.020,True),section_end(1,.010,True),mats,steps,True,.020,"trim")
    housing = s.rounded(0,3.317,.458,.340,.064,steps)
    flat("Route_Display_Frame",housing,section_end(1,.024,True),mats["rubber"],True)
    signs.plate("Front_Route","route-a",(0,face(0,3.32)[1]+.010,3.32),.288,.265,"front",1.3)
    if quality != "far":
        flags = (-.983,face(-.983,2.895)[1]+.017,2.895)
        signs.plate("Flag_Driver_Opposite","flag",flags,.395,.213,"front")
        plaque_y = face(-.987,2.517)[1]+.022
        outline = [(math.cos(i*math.tau/32),math.sin(i*math.tau/32)) for i in range(32)]
        plaque = mesh("Transit_Identity_Disc",[(-.987-.168*x,plaque_y,2.517+.168*z) for x,z in outline],
                      [tuple(range(32))],signs.stock("nyc"))
        uv = plaque.data.uv_layers.new(name="SignUV")
        for i,(x,z) in enumerate(outline):
            uv.data[i].uv = (.50+.50*x,.50+.50*z)
        signs.plate("Bombardier_Plate","maker",(.453,face(0,3.1)[1]+.015,3.106),.127,.039,"front")
        for flank in (-1,1):
            for z in (1.798,2.371,2.942):
                y = face(flank*.445,z)[1]
                box("Cab_Storm_Hinge",(flank*.445,y+.018,z),(.047,.063,.071),mats["trim"],.006)
            y = face(flank*1.399,2.28)[1]
            tube("Cab_Outside_Grab",[(flank*1.393,y+.025,2.354),(flank*1.416,y+.081,2.374),
                 (flank*1.427,y+.087,2.662),(flank*1.401,y+.025,2.695)],.013,mats["trim"],8)
        for z, sag in ((2.621,.37),(2.307,.38),(1.991,.35)):
            tube("Cab_Safety_Cable",[(x,face(x,z)[1]+rise,z-drop)
                 for x,rise,drop in ((-.464,.035,0),(-.235,.065,sag*.62),(0,.074,sag),
                                     (.235,.065,sag*.62),(.464,.035,0))],.012,mats["graphite"],8)
    for flank in (-1,1):
        for x,z,r,key in ((1.116,1.631,.094,"red"),(.746,1.605,.102,"lens")):
            x *= flank
            y = face(x,z)[1]
            if quality != "far":
                cylinder("Lamp_Satin_Rim",(x,y-.010,z),(x,y+.023,z),r+.028,mats["trim"],20)
                cylinder("Lamp_Inner_Rebate",(x,y+.018,z),(x,y+.031,z),r+.011,mats["graphite"],16)
            cylinder("Marker" if key=="red" else "Headlamp",(x,y+.028,z),(x,y+.037,z),r,mats[key],
                     20 if quality=="near" else 12)
    if quality == "near":
        tube("Cab_Windscreen_Wiper",[(.688,face(.688,2.10)[1]+.061,2.10),
             (.897,face(.897,2.58)[1]+.052,2.58),(1.043,face(1.043,2.853)[1]+.043,2.853)],
             .012,mats["rubber"],10)
        tube("Wiper_Blade",[(.933,face(.933,2.474)[1]+.048,2.474),
             (1.090,face(1.090,2.903)[1]+.044,2.903)],.014,mats["graphite"],8)
    anticlimber(1,quality,mats)


def closed_end(end, mats, signs, quality, steps):
    end_face, inset = section_end(end,.014), section_end(end,-.018)
    view = "front" if end>0 else "back"
    windows = s.end_windows(False,steps)
    storm = aperture_plate("Intercar_Stainless_Door",s.rounded(0,2.09,.70,1.84,.069,steps),[windows[1]],
                          end_face,inset,mats["side"])
    uv_world(storm,(0,2),(2.0,2.1))
    for index,window in enumerate(windows):
        glass(f"End_Sash_{index}",window,section_end(end,.018),section_end(end,.005),mats,steps,end>0,.016,"trim")
    if quality != "far":
        signs.plate("End_Door_Warning","closed-end",(0,s.end_depth(0,end)+end*.022,1.945),.385,.106,view)
        for z,sag in ((2.240,.30),(1.933,.285),(1.618,.257)):
            tube("Intercar_Retention_Spring",[(x,end*(abs(s.end_depth(x,end))+.038),z-sag*(1-abs(x)/.621))
                 for x in (-.621,-.34,0,.34,.621)],.011,mats["graphite"],8)
        for flank in (-1,1):
            y = end_face(flank*.58,2)[1]
            tube("Intercar_Handhold",[(flank*.58,y,1.438),(flank*.58,y+end*.070,1.507),
                 (flank*.58,y+end*.070,2.594),(flank*.58,y,2.665)],.016,mats["rails"],8)
    anticlimber(end,quality,mats)


def sides(kind, mats, signs, quality, steps):
    for side in (-1,1):
        facing = "right" if side>0 else "left"
        outer = lambda y,z:(side*(s.SKIN+.004),y,z)
        inner = lambda y,z:(side*(s.SKIN-.017),y,z)
        for window_type,outline in s.side_windows(kind,steps):
            glass(window_type+"_Drop_Sash",outline,outer,inner,mats,steps,side<0,.022,"trim")
            if quality != "far":
                y,z,w,h = extent(outline)
                box("Horizontal_Window_Divider",(side*(s.SKIN-.001),y,z+h*.22),(.015,w-.069,.026),mats["trim"],.003)
        for i,y in enumerate(s.CENTRES[kind],1):
            box(f"Door_Threshold_{side}_{i}",(side*(s.THRESHOLD-.050),y,s.FLOOR-.029),
                (.100,s.DOOR_WIDTH,.058),mats["trim"],.003 if quality=="near" else 0)
            rim = s.rounded(y,s.DOOR_Z,s.DOOR_WIDTH+.074,s.DOOR_HEIGHT+.072,.097,steps)
            aperture = s.rounded(y,s.DOOR_Z,s.DOOR_WIDTH-.001,s.DOOR_HEIGHT-.003,.075,steps)
            frame_ring("Pressed_Door_Portal",rim,aperture,outer,mats["trim"],side<0)
            if quality == "near":
                lamp_y = y+.723
                cylinder("Door_Status_Segment",(side*s.SKIN,lamp_y,2.997),(side*(s.SKIN+.023),lamp_y,2.997),
                         .020,mats["warning"],12)
        if quality != "far":
            number = 3010 if kind=="A" else 3011
            for y in (-7.92,5.08 if kind=="A" else 7.79):
                signs.plate("Car_Number",f"r179-number-{number}",(side*(s.SKIN+.009),y,2.887),.317,.129,facing)
            signs.plate("Lateral_Destination","side-destination",(side*(s.SKIN+.012),-.400,2.986),
                        .600,.120,facing,.83)
            signs.plate("Side_US_Flag","flag",(side*(s.SKIN+.008),-7.91,2.702),.304,.159,facing)
            for y in (-4.65,.17,4.24):
                cylinder("Oval_Inspection_Head",(side*s.SKIN,y,1.705),(side*(s.SKIN+.010),y,1.705),.054,mats["sill"],12)
            if kind == "A":
                box("Crew_Door_Grab",(side*(s.SKIN-.001),7.569,2.205),(.050,.039,.159),mats["trim"],.008)


def leaves(kind, mats, signs, quality, steps):
    for side in (-1,1):
        side_letter = "R" if side>0 else "L"
        facing = "left" if side>0 else "right"
        for index,y in enumerate(s.CENTRES[kind],1):
            for direction,letter in ((1,"F"),(-1,"R")):
                center = y + direction*s.DOOR_WIDTH*.25
                pivot = None
                if quality == "near":
                    pivot = bpy.data.objects.new(f"Door_{side_letter}_{index:02d}_{letter}",None)
                    bpy.context.collection.objects.link(pivot)
                    pivot.location = (0,center,0)
                    pivot["travel_m"] = s.DOOR_TRAVEL
                    pivot["godot_z_sign"] = -direction
                outline = s.rounded(center,s.DOOR_Z,s.DOOR_WIDTH*.5-.009,s.DOOR_HEIGHT-.017,.049,steps)
                window = s.rounded(center,2.520,.342,.846,.114,steps)
                pane_plane = lambda y,z:(side*(s.SKIN-.024),y,z)
                sill_plane = lambda y,z:(side*(s.SKIN-.036),y,z)
                panel = aperture_plate("Passenger_Leaf_Steel",outline,[window],
                                       lambda y,z:(side*(s.SKIN-.016),y,z),
                                       lambda y,z:(side*(s.SKIN-.048),y,z),mats["side"])
                uv_world(panel)
                parts = [panel,*glass("Leaf_Window_Outside",window,pane_plane,sill_plane,mats,steps,side<0,.025)]
                if quality == "near":
                    window_edge = s.rounded(center,2.520,.292,.796,.089,steps)
                    parts.append(frame_ring("Leaf_Window_Inside",window,window_edge,
                                 lambda y,z:(side*(s.SKIN-.052),y,z),mats["rubber"],side>0))
                    parts.append(box("Meeting_Stile",(side*(s.SKIN-.028),center-direction*.309,s.DOOR_Z),
                                    (.042,.012,1.869),mats["rubber"]))
                    parts.append(signs.plate("Leaf_Lean","lean",(side*(s.SKIN-.054),center,2.031),.249,.048,facing))
                    parts.append(signs.plate("Leaf_Hold","hold",(side*(s.SKIN-.054),center,2.976),.255,.047,facing))
                if pivot:
                    for part in parts:
                        part.parent = pivot
                        part.matrix_parent_inverse = Matrix.Translation((0,-center,0))


def roof(mats, quality):
    if quality == "far":
        return
    for side in (-1,1):
        for x,z in ((.943,3.460),(1.074,3.434),(1.217,3.379)):
            tube("Rolled_Roof_Seam",[(side*x,y,z) for y in (-8.93,8.94)],.008,mats["trim"],8)
    for y in (-5.902,5.902):
        box("Low_HVAC_Cowl",(0,y,3.552),(1.48,1.71,.045),mats["roof"],.018 if quality=="near" else 0)
        if quality == "near":
            for side in (-1,1):
                for i in range(12):
                    box("Intake_Louvre",(side*.375,y+(i-5.5)*.117,3.575),(.46,.036,.011),mats["graphite"])
