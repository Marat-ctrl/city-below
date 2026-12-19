"""R188 welded structure. Blender X across, +Y toward the physical cab, Z up."""
import math
import bpy
from r142_geometry import Panels, rounded, solidify, ring, lens, quad, panel
from build_r211 import box, cyl

PITCH = 15.6464
END = 7.649
SIDE = 1.3105
SILL = 1.33985
INNER = 1.229
FLOOR = 1.13665
BASE = 1.065
SHOULDER = 3.237
CROWN = 3.622675
CEILING = 3.245
DOOR_WIDTH = 1.3716
DOOR_HEIGHT = 1.905
SLIDE = .699
TRUCK = 5.4864
WHEELBASE = 2.0828
CAB_WALL = 6.28

STOPS = (-5.37, -.42, 4.55)
DOORS = {"A":{-1:STOPS,1:STOPS},"B":{-1:(-4.55,.42,5.37),1:STOPS}}
DOORS["C"] = DOORS["B"]


def flank_windows(role, side):
    # Approximate Kawasaki side apertures, registered to the game door pitch.
    windows = [(-6.91,2.489,.432,.949,"quarter"),
               (-2.890,2.508,1.368,.981,"slider"),
               (2.038,2.508,1.368,.981,"fixed"),
               (6.770,2.478,.550,.988,"cab" if role=="A" else "quarter")]
    return [(-y,z,w,h,style) for y,z,w,h,style in windows] if role!="A" and side<0 else windows


def door_hole(at, detail):
    return rounded(at,FLOOR+.5*DOOR_HEIGHT,DOOR_WIDTH,DOOR_HEIGHT,
                   (.075,.075,.028,.028),detail)


def crown(tier):
    profile = [(0,CROWN),(.25,3.613),(.51,3.576),(.76,3.506),
               (.988,3.431),(1.142,3.352),(1.254,3.289),(SIDE,SHOULDER)]
    if tier=="far":
        profile=profile[::2]+[profile[-1]]
    return [(-x,z) for x,z in reversed(profile[1:])]+profile


def nose_y(x,z):
    return END-(.047*(abs(x)/SIDE)**1.35)-.020*max(0,(z-3.175)/(CROWN-3.175))


def end_window(cab):
    if cab:
        return [(-.871,2.584,.559,1.013,.115),
                (.866,2.614,.543,1.029,.104),
                (0,2.744,.445,.758,.105)]
    return [(-.835,2.596,.423,.937,.097),
            (.835,2.596,.423,.937,.097),
            (0,2.647,.438,.735,.098)]


def shell(role,tier,materials):
    steps={"near":7,"mid":3,"far":2}[tier]
    arc=crown(tier)
    weld=Panels()

    def outer(x,y,z):
        return x,nose_y(x,z) if role=="A" and abs(y-END)<1e-5 else y,z

    outline=[(-END,BASE),(END,BASE),(END,SHOULDER),(-END,SHOULDER)]
    for s in (-1,1):
        holes=[door_hole(y,steps) for y in DOORS[role][s]]
        holes.extend(rounded(y,z,w,h,.101,steps) for y,z,w,h,_ in flank_windows(role,s))
        weld.cut(outline,holes,lambda y,z:outer(s*SIDE,y,z),"Sheet")
    for a,b in zip(arc,arc[1:]):
        x0,z0=a; x1,z1=b
        weld.add([outer(x0,-END,z0),outer(x1,-END,z1),outer(x1,END,z1),outer(x0,END,z0)],"Roof")
    weld.add([outer(-SIDE,-END,BASE),outer(SIDE,-END,BASE),outer(SIDE,END,BASE),
              outer(-SIDE,END,BASE)],"Underframe")
    boundary=[(-SIDE,BASE),(SIDE,BASE),*reversed(arc)]
    for end in (-1,1):
        cab = role=="A" and end==1
        holes=[rounded(x,z,w,h,r,steps) for x,z,w,h,r in end_window(cab)]
        weld.cut(boundary,holes,lambda x,z:outer(x,end*END,z),"Nose" if cab else "End")
    part=weld.make("R188_Welded_Kawasaki_Shell",[materials["steel"],materials["face"]],True)
    uv=part.data.uv_layers.new(name="UVMap")
    for poly,zone in zip(part.data.polygons,weld.regions):
        poly.material_index=int(zone=="Nose")
        poly.use_smooth=zone=="Roof"
        for k in poly.loop_indices:
            x,y,z=part.data.vertices[part.data.loops[k].vertex_index].co
            if zone=="Sheet":
                coord=(y*.41,(z-BASE)/(CROWN-BASE))
            elif zone=="Nose":
                coord=((x/SIDE+1)*.5,(z-BASE)/(CROWN-BASE))
            elif zone=="End":
                coord=(.5+.47*x,(z-BASE)/(CROWN-BASE))
            else:
                coord=(y*.41,(1+x/SIDE)*.5)
            uv.data[k].uv=coord
    part["one_piece_carbody"]=True
    return solidify(part,.0048)


def side_frames(role,tier,p):
    steps={"near":6,"mid":3,"far":1}[tier]
    for side in (-1,1):
        for i,(y,z,w,h,style) in enumerate(flank_windows(role,side),1):
            tag=f"R188_Window_{side:+d}_{i}"
            bare=rounded(y,z,w,h,.101,steps)
            flange=rounded(y,z,w+.053,h+.053,.117,steps)
            inner=rounded(y,z,w-.043,h-.040,.087,steps)
            if tier=="near":
                ring(tag+"_Satin_Frame",flange,bare,lambda a,b:(side*(SIDE+.002),a,b),p["trim"],.013)
                ring(tag+"_Seal",bare,inner,lambda a,b:(side*(SIDE-.006),a,b),p["seal"],.016)
            else:
                ring(tag+"_Banded_Frame",flange,inner,lambda a,b:(side*(SIDE+.001),a,b),p["trim"],.010)
            lens(tag+"_Glass",inner,lambda a,b:(side*(SIDE-.025),a,b),
                 p["opaque_glass"] if tier=="far" else p["glass"])
            if tier=="near":
                flange_inner=rounded(y,z,w+.075,h+.075,.126,steps)
                hole_inner=rounded(y,z,w-.023,h-.020,.092,steps)
                ring(tag+"_Interior_Frame",flange_inner,hole_inner,
                     lambda a,b:(side*(INNER-.002),a,b),p["warm_trim"],.009)
                if style=="slider" or style=="cab":
                    box(tag+"_Transom", (side*(SIDE-.021),y,z+(.268 if style=="slider" else .019)),
                        (.029,w-.061,.028),p["trim"],.004)
        if tier=="near":
            for y in (-7.50,-3.824,.801,7.445):
                box("R188_Flush_Exposed_Vertical_Joint",(side*(SIDE+.0036),y,2.209),
                    (.005,.015,2.014),p["sheet_seam"],.001)
            for y in (-5.37,-.42,4.55):
                real_y=y if role=="A" or side==1 else -y
                box("R188_Welded_Lower_Sill_Stiffener",(side*(SIDE+.0105),real_y,FLOOR-.035),
                    (.027,1.49,.045),p["trim"],.004)


def clipped_rectangle(cy,cz,w,h):
    return [(cy-w*.5,cz-h*.5),(cy+w*.5,cz-h*.5),
            (cy+w*.5,cz+h*.5),(cy-w*.5,cz+h*.5)]


def doors(role,tier,p):
    d={"near":6,"mid":3,"far":1}[tier]
    leaf_w=.5*(DOOR_WIDTH-.007)
    for side,letter in ((-1,"L"),(1,"R")):
        for i,centre in enumerate(reversed(DOORS[role][side]),1):
            tag=f"R188_Portal_{letter}_{i:02d}"
            mouth=door_hole(centre,d)
            flange=rounded(centre,FLOOR+.5*DOOR_HEIGHT,DOOR_WIDTH+.078,DOOR_HEIGHT+.065,
                           (.115,.115,.049,.049),d)
            ring(tag+"_Rolled_Opening",flange,mouth,lambda a,b:(side*(SIDE+.0009),a,b),p["trim"],.015)
            box(tag+"_Threshold",(side*((INNER+SILL)*.5),centre,FLOOR-.026),
                (SILL-INNER,DOOR_WIDTH-.006,.048),p["trim"],.007)
            if tier=="near":
                trim=rounded(centre,FLOOR+.5*DOOR_HEIGHT,DOOR_WIDTH+.092,DOOR_HEIGHT+.076,
                             (.121,.121,.054,.054),d)
                ring(tag+"_Inner_Jamb",trim,mouth,lambda a,b:(side*(INNER-.006),a,b),p["warm_trim"],.017)
                box(tag+"_Lower_Warning_Pad",(side*(INNER-.006),centre,FLOOR+.0011),
                    (.028,DOOR_WIDTH-.032,.003),p["safety"])
                for jamb in (-1,1):
                    box(tag+"_Rubber_Channel",(side*(SIDE-.031),centre+jamb*(DOOR_WIDTH*.5+.011),2.080),
                        (.061,.014,1.879),p["door_rubber"],.003)
            if tier!="far":
                box("Door_Status_Segment",(side*(SIDE+.008),centre+.720,3.029),
                    (.021,.089,.057),p["status"],.008 if tier=="near" else 0)
            for sign,leaf_code in ((1,"F"),(-1,"R")):
                leaf_y=centre+sign*(leaf_w*.5+.0035)
                height=DOOR_HEIGHT-.018
                z=FLOOR+.5*DOOR_HEIGHT
                pivot=None
                if tier=="near":
                    pivot=bpy.data.objects.new(f"Door_{letter}_{i:02d}_{leaf_code}",None)
                    bpy.context.collection.objects.link(pivot)
                    pivot.location=(0,leaf_y,0)
                    pivot["travel_m"]=SLIDE
                    pivot["godot_z_sign"]=-sign
                win_y=leaf_y+sign*.026
                cut=rounded(win_y,2.537,.355,.791,.115,d)
                skin=rounded(leaf_y,z,leaf_w,height,(.035,.035,.017,.017),d)
                leaf=panel(tag+"_Pocket_Leaf",skin,[cut],
                           lambda a,b:(side*(SIDE-.040),a,b),p["leaf"],.038)
                frame=rounded(win_y,2.537,.398,.838,.131,d)
                bead=ring(tag+"_Door_Viewport_Gasket",frame,cut,lambda a,b:(side*(SIDE-.018),a,b),
                          p["door_rubber"],.016) if tier!="far" else None
                glass=lens(tag+"_Door_Viewport_Glass",cut,lambda a,b:(side*(SIDE-.034),a,b),
                           p["opaque_glass"] if tier=="far" else p["glass"])
                joint=box(tag+"_Meeting_Seal",(side*(SIDE-.038),leaf_y-sign*(leaf_w*.5-.004),z),
                          (.040,.013,height-.013),p["door_rubber"],.004 if tier=="near" else 0)
                parts=[leaf,glass,joint]+([bead] if bead else [])
                if tier=="near":
                    seam=box(tag+"_Bottom_Runner",(side*(SIDE-.061),leaf_y,FLOOR+.034),
                             (.037,leaf_w-.034,.035),p["trim"],.006)
                    parts.append(seam)
                if pivot:
                    bpy.context.view_layer.update()
                    for obj in parts:
                        saved=obj.matrix_world.copy()
                        obj.parent=pivot
                        obj.matrix_world=saved


def ends(role,tier,p):
    steps={"near":7,"mid":3,"far":2}[tier]
    for end in (-1,1):
        is_cab=role=="A" and end>0
        def put(x,z,offset=.003):
            plane=nose_y(x,z) if is_cab else end*END
            return x,plane+end*offset,z
        windows=end_window(is_cab)
        for i,(x,z,w,h,r) in enumerate(windows):
            cut=rounded(x,z,w,h,r,steps)
            trim=rounded(x,z,w+.058,h+.058,r+.021,steps)
            gasket=rounded(x,z,w-.029,h-.029,r-.012,steps)
            ring("R188_Cab_Divider_Frame" if is_cab else "R188_Saloon_End_Frame",
                 trim,cut,lambda a,b:put(a,b,.015),p["trim"] if i==2 else p["door_rubber"],.018)
            if tier=="near":
                ring("R188_End_Rubber_Seal",cut,gasket,lambda a,b:put(a,b,.009),p["door_rubber"],.012)
            lens("R188_End_Window",gasket,lambda a,b:put(a,b,-.005),
                 p["opaque_glass"] if tier=="far" else p["cab_glass"])
        # Kawasaki's proud silver center storm-door trim stays metallic against the black brow.
        storm=rounded(0,2.236,.865,2.200,(.096,.096,.033,.033),steps)
        storm_in=rounded(0,2.236,.766,2.116,(.082,.082,.026,.026),steps)
        x,z,w,h,r=windows[2]
        cut=rounded(x,z,w*1.012,h*1.012,r,steps)
        ring("R188_Cab_Storm_Door_Surround" if is_cab else "R188_End_Storm_Door_Surround",
             storm,storm_in,lambda a,b:put(a,b,.027),p["trim"],.029)
        panel("R188_Stainless_Storm_Door",storm_in,[cut],lambda a,b:put(a,b,.018),p["satin"],.021)
        box("R188_Storm_Lever",(.297,end*(END+.047),1.980),(.123,.038,.176),p["trim"],.018)
        cyl("R188_Storm_Door_Handle",put(.265,1.914,.091),put(.265,2.067,.091),.016,p["trim"],10)
        for i,z in enumerate((1.051,1.097,1.130)):
            box("R188_Stepped_Stainless_Anticlimber",(0,end*(END+.035-.009*i),z),
                (2.627-.016*i,.128,.031),p["satin"],.005 if tier!="far" else 0)
        for side in (-1,1):
            if not is_cab: continue
            x=side*.891
            plate=rounded(x,1.667,.565,.741,(.046,.046,.039,.039),steps)
            panel("R188_Cab_Maroon_Headlight_Plate",plate,[],lambda a,b:put(a,b,.016),p["red_panel"],.027)
            for label,z,material in (("Main",1.523,p["headlamp"]),("Marker",1.822,p["marker"])):
                centre=put(x,z,.026)
                nose=put(x,z,.072)
                cyl("R188_"+label+"_Rolled_Steel_Rim",centre,nose,.132 if label=="Main" else .104,p["trim"],16)
                cyl("R188_"+label+"_Rubber_Rim",nose,put(x,z,.079),.108 if label=="Main" else .078,p["door_rubber"],16)
                cyl("R188_"+label+"_Lens",put(x,z,.078),put(x,z,.083),.087 if label=="Main" else .062,material,20)
            if tier=="near":
                start=put(x-side*.194,2.178,.059)
                end_wiper=put(x+side*.096,2.795,.071)
                cyl("R188_Asymmetric_Windscreen_Wiper",start,end_wiper,.011,p["trim"],9)
                cyl("R188_Asymmetric_Windscreen_Wiper_Blade",put(x+side*.088,2.643,.080),
                    put(x+side*.104,2.948,.081),.013,p["door_rubber"],8)
        if is_cab:
            box("R188_Bullet_Housing",(0,END+.007,3.401),(.430,.072,.341),p["seal"],.026)
            display_y=END+.048
            quad("R188_Amber_Red_Route_Bullet",[(.181,display_y,3.257),(-.181,display_y,3.257),
                 (-.181,display_y,3.546),(.181,display_y,3.546)],p["bullet"])
        if tier!="far":
            for z in (1.490,1.815,2.132):
                folds=5 if tier=="near" else 2
                cord=[put(j*.625/folds,z-.103*(1-(abs(j)/folds)**1.24),.108) for j in range(-folds,folds+1)]
                for a,b in zip(cord,cord[1:]):
                    cyl("R188_Intercar_Safety_Chain_or_Cable",a,b,.012,p["satin"] if is_cab else p["seal"],8)
            for side in (-1,1):
                for z in ((1.360,1.874,2.431) if tier=="near" else (1.360,)) :
                    x=side*1.152
                    a=put(x,z,.024); b=put(x,z+.260,.048)
                    cyl("R188_Exterior_End_Grab_Handle",a,b,.015,p["trim"],8)
            if is_cab:
                for side in (-1,1):
                    for z in (.805,.884,.967):
                        box("R188_Operator_Step",(side*.981,END+.048,z),(.371,.182,.029),p["satin"],.003)
