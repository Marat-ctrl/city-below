"""Close-view fittings from R142 service photographs and NYCT equipment sheet."""
import math

import bpy

import r142_geometry as g
import r142_detail_art as art


def _side_label(name,x,y,z,w,h,look,key,material):
    obj = g.quad(name,[(x,y-look*w/2,z-h/2),(x,y+look*w/2,z-h/2),
                       (x,y+look*w/2,z+h/2),(x,y-look*w/2,z+h/2)],material)
    return art.uv_tile(obj,key)


def _badge(name,side,y,z,r,material):
    x = side*(g.SIDE+.0029)
    points = [(x,y+side*r*math.cos(2*math.pi*i/32),z+r*math.sin(2*math.pi*i/32))
              for i in range(32)]
    obj = g.lens(name,points,lambda *p:p,material)
    layer = obj.data.uv_layers.new(name="UVMap")
    for loop in obj.data.loops:
        _,yy,zz = obj.data.vertices[loop.vertex_index].co
        layer.data[loop.index].uv = (.5+side*(yy-y)/(2*r),.5+(zz-z)/(2*r))
    return art.uv_tile(obj,"operator")


def _side_fastener(cyl,name,side,y,z,r,trim,x=g.SIDE):
    cyl(name,(side*(x-.0016),y,z),(side*(x+.0025),y,z),r,trim,vertices=8)


def outside(kind,box,cyl,mat,p,atlas,scuffs):
    keys = p["seal"],p["trim"]
    steel = mat("R142 Passivated Frame Hardware",(.53,.554,.556,1),metal=1,rough=.37)
    for side,letter in ((-1,"L"),(1,"R")):
        mirror = -1 if kind=="B" and side==-1 else 1
        for anchor in (-6.504,5.847):
            y = mirror*anchor
            if any(abs(y-d)<g.DOOR_WIDTH*.5+.18 for d in g.DOORS[kind][side]):
                y -= mirror*.20
            _badge(f"R142_Operator_Transfer_{letter}_{anchor:+.1f}",side,y,2.573,.146,atlas)
            for dy in (-.194,.194):
                for z in (2.919,3.036):
                    _side_fastener(cyl,"R142_Serial_Plate_Rivet",side,y+dy,z,.0062,steel,g.SIDE+.003)
        for end in (-1,1):
            # Flush fasteners visible around the end-sheet seam in the 6301/6302 footage.
            y = end*(g.END-.216)
            box("R142_End_Sheet_Standing_Seam",(side*(g.SIDE-.0017),y,2.154),
                (.009,.017,2.099),steel,.003)
            for dy in (-.032,.032):
                for z in (1.263,1.479,1.743,2.036,2.300,2.558,2.809,3.116):
                    _side_fastener(cyl,"R142_End_Sheet_Flush_Rivet",side,y+dy,z,.0054,steel)
            _side_label("R142_Equipment_End_Stencil",side*(g.SIDE+.003),end*(g.END-.412),1.205,
                        .057,.067,side,"end1" if end>0 else "end2",atlas)
            box("R142_End_Sill_Joining_Strip",(side*(g.SIDE-.003),end*(g.END-.458),1.151),
                (.010,.465,.025),steel,.003)
        for n,y in enumerate(reversed(g.DOORS[kind][side]),1):
            for direction in (-1,1):
                yy = y+direction*(g.DOOR_WIDTH/2+.033)
                for z in (1.264,1.639,2.098,2.602,2.906):
                    _side_fastener(cyl,"R142_Door_Welded_Frame_Fastener",side,yy,z,.0059,steel,
                                   g.SIDE-.0004)
                box("R142_Low_Door_Sill_Wear_Strip",(side*(g.SIDE-.0013),yy+direction*.019,1.206),
                    (.010,.061,.118),steel,.004)
                obj = g.quad("R142_Local_Door_Sill_Scuff",[(side*(g.SIDE+.0038),yy-side*.070,1.200),
                    (side*(g.SIDE+.0038),yy+side*.070,1.200),
                    (side*(g.SIDE+.0038),yy+side*.070,1.475),
                    (side*(g.SIDE+.0038),yy-side*.070,1.475)],scuffs)
                obj["decal_reference"] = "6301/6302 service wear at seam and threshold"
                if direction > 0:
                    _side_label(f"R142_Door_Bay_Atlas_{letter}{n}",side*(g.INNER_X-.009),
                                yy+direction*.022,2.984,.056,.055,-side,letter+str(n),atlas)
            box("R142_Door_Top_Weld_Return",(side*(g.SIDE+.0007),y,g.DOOR_TOP+.021),
                (.010,g.DOOR_WIDTH-.105,.009),steel,.003)
        for y,z,w,h,opening in g.windows(kind,side):
            for k in (-1,1):
                for v in (-1,1):
                    _side_fastener(cyl,"R142_Window_Sash_Flush_Screw",side,y+k*(w*.5-.130),
                                   z+v*(h*.5+.005),.0038,steel,g.SIDE+.0034)
            if opening:
                for k in (-1,1):
                    yy = y+k*(w*.5-.156)
                    box("R142_Transom_Metal_Latch",(side*(g.INNER_X-.013),yy,z+.254),
                        (.023,.071,.032),p["trim"],.006)

    for end in (-1,1):
        for side in (-1,1):
            for i,z in enumerate((1.363,1.775,2.170,2.874)):
                x = side*.417
                y = g.cab_y(x,z) if kind=="A" and end>0 else end*g.END
                box(f"R142_End_Door_Hinge_{side:+d}_{i}",(x,y+end*.015,z),
                    (.037,.037,.086),steel,.008)
    if kind=="A":
        for side in (-1,1):
            for z in (1.291,1.502,1.836,2.096):
                x = side*.555
                y = g.cab_y(x,z)
                cyl("R142_Storm_Mullion_Fastener",(x,y+.018,z),(x,y+.022,z),
                    .007,steel,vertices=10)
        box("R142_Storm_Inset_Latch",(-.316,g.cab_y(-.316,1.996)+.020,1.996),
            (.087,.045,.112),steel,.012)
    for end in (-1,1):
        y = end*5.40
        for side in (-1,1):
            x = side*.437
            # Recessed grille field and separate strips stay below the crown.
            box("R142_Roof_Recess_Seam",(x,y,3.611),(.540,1.101,.006),keys[0],.003)
            box("R142_Roof_Equipment_Frame",(x,y,3.613),(.510,1.066,.006),p["roof"],.003)
            for row in range(10):
                yy = y+(row-4.5)*.084
                box("R142_Roof_Stamped_Vent_Inset",(x,yy,3.617),(.414,.040,.003),keys[0])
                box("R142_Roof_Stamped_Vent_Lip",(x,yy-.019,3.619),(.422,.010,.005),steel,.002)
            for dx in (-.228,.228):
                for dy in (-.47,.47):
                    cyl("R142_Roof_Equipment_Panel_Screw",(x+dx,y+dy,3.614),(x+dx,y+dy,3.621),
                        .008,steel,vertices=8)


def door_leaf(side,center,box,p,atlas,scuffs):
    """Return additional parts to parent under the existing leaf pivot."""
    inside = side*(1.294-.031)
    parts = [_side_label("R142_Moving_Door_Warning_Atlas",inside,center,2.052,.404,.055,
                         -side,"door_warning",atlas)]
    # Narrow black latch/access recess and bottom buffing scuffs on the moving skin.
    parts.append(box("R142_Moving_Door_Recess",(side*(1.294-.025),center+side*.216,2.162),
                     (.011,.036,.078),p["seal"],.006))
    x = side*(1.294-.027)
    half = .295
    parts.append(g.quad("R142_Moving_Leaf_Scuffs",[(x,center+side*half,1.228),
        (x,center-side*half,1.228),(x,center-side*half,1.363),(x,center+side*half,1.363)],scuffs))
    return parts


def _sloped_label(side,y,w,material,key):
    low_x,low_z = side*1.231,3.046
    high_x,high_z = side*1.064,3.164
    obj = g.quad("R142_Original_Mapped_Route_Strip",[(low_x,y+side*w/2,low_z),
          (low_x,y-side*w/2,low_z),(high_x,y-side*w/2,high_z),
          (high_x,y+side*w/2,high_z)],material)
    return art.uv_tile(obj,key)


def _speaker_face(x,y,z,material):
    radius = .079
    outline = [(x+radius*math.cos(-2*math.pi*i/32),y+radius*math.sin(-2*math.pi*i/32),z)
               for i in range(32)]
    part = g.lens("R142_Round_PA_Speaker_Raster_Perforations",outline,lambda *p:p,material)
    uv = part.data.uv_layers.new(name="UVMap")
    for loop in part.data.loops:
        u,v,_ = part.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (.5+(u-x)/(radius*2),.5+(v-y)/(radius*2))


def inside(kind,box,cyl,mat,p,atlas):
    near,end = -7.46,6.19 if kind=="A" else 7.46
    steel = p["trim"]
    seam = mat("R142 Ceiling Filter Joint",(.098,.108,.104,1),rough=.53)
    lip = mat("R142 Ivory HVAC Flange",(.619,.633,.606,1),rough=.46)
    center_ceiling = g.HIGH_CEILING-.013
    length,cy = end-near-.20,(end+near)/2
    for side in (-1,1):
        for index,x in enumerate((.264,.314,.365)):
            box("R142_Recessed_Longitudinal_Air_Return",(side*x,cy,center_ceiling-.011),
                (.016,length,.009),seam)
            box("R142_Continuous_Air_Return_Lip",(side*(x+.014),cy,center_ceiling-.010),
                (.010,length,.011),lip)
        box("R142_Ceiling_Outer_Panel_Joint",(side*.728,cy,center_ceiling-.009),
            (.008,length,.008),seam)
        for y in (near+.72,-4.40,-1.30,1.91,end-.62):
            box("R142_Ceiling_Hatch_Join",(side*.527,y,center_ceiling-.010),
                (.408,.008,.009),seam)
            for x in (.424,.701):
                cyl("R142_Ceiling_Hatch_Captive_Screw",(side*x,y-.031,center_ceiling-.010),
                    (side*x,y-.031,center_ceiling-.015),.009,steel,vertices=8)
        ds = sorted(g.DOORS[kind][side])
        for i in range(len(ds)-1):
            y = (ds[i]+ds[i+1])*.5
            back = box("R142_Sloped_Route_Strip_Frame",(side*1.155,y,3.119),
                       (.216,1.904,.020),lip,.006)
            back.rotation_euler.y = side*.615
            _sloped_label(side,y,1.866,atlas,"strip")
        y_break = ds[-1]+.93
        x = side*(g.INNER_X-.010)
        # Passenger intercom near the first window mullion, photographed on the service train.
        box("R142_Passenger_Intercom_Stainless_Recess",(x,y_break,2.234),
            (.025,.123,.408),steel,.011)
        ix = side*(g.INNER_X-.024)
        _side_label("R142_Passenger_Intercom_Face_Atlas",ix,y_break,2.234,.107,.386,-side,"intercom",atlas)
        cyl("R142_Passenger_Intercom_Button",(ix,y_break,2.117),
            (ix-side*.014,y_break,2.117),.013,p["marker"],vertices=12)
        for y,z in ((y_break-.043,2.402),(y_break+.043,2.062)):
            cyl("R142_Intercom_Captive_Screw",(ix,y,z),(ix-side*.004,y,z),.004,steel,vertices=8)
        y_map = ds[0]+1.070
        box("R142_Passenger_Poster_Extruded_Frame",(x,y_map,2.418),
            (.027,.368,.514),lip,.014)
        _side_label("R142_Original_Passenger_Schematic_Atlas",side*(g.INNER_X-.027),
                    y_map,2.418,.330,.474,-side,"diagram",atlas)
        box("R142_Lower_Service_Hatch",(x,y_break+.275,1.820),
            (.025,.245,.391),lip,.009)
        _side_label("R142_Service_Hatch_Label_Atlas",side*(g.INNER_X-.027),y_break+.275,1.919,
                    .151,.041,-side,"electrical",atlas)

    center_y = [((max(g.DOORS[kind][-1][i],g.DOORS[kind][1][i])+g.DOOR_WIDTH/2)+
                  (min(g.DOORS[kind][-1][i+1],g.DOORS[kind][1][i+1])-g.DOOR_WIDTH/2))*.50
                for i in range(2)]
    speaker = art.speaker_material(mat)
    for y in (near+1.23,*center_y,end-1.11):
        _speaker_face(0,y,g.HIGH_CEILING-.0625,speaker)
    for y in (near+.80,-4.12,-.88,2.41,end-.67):
        for side in (-1,1):
            yy = y+.07
            # Narrow metal cap at the edge of the luminous hood; lens is unchanged.
            box("R142_Luminator_Opal_Cove_End_Retainer",(side*.993,yy,g.LOW_CEILING-.065),
                (.183,.017,.024),lip,.002)
    if kind=="A":
        _operator(box,cyl,mat,p,atlas)


def _operator(box,cyl,mat,p,atlas):
    x = -.800
    panel = mat("R142 Cab Instrument Powdercoat",(.103,.116,.115,1),rough=.46)
    dim = mat("R142 Cab Gauge Glass Tint",(.141,.220,.169,.38),rough=.24)
    box("R142_Cab_Speedometer_Housing",(x,7.387,2.150),(.484,.152,.162),panel,.016)
    y = 7.306
    obj = g.quad("R142_Cab_Instrument_Graduations_Atlas",[(x-.203,y,2.080),(x+.203,y,2.080),
                  (x+.203,y,2.212),(x-.203,y,2.212)],atlas)
    art.uv_tile(obj,"instruments")
    box("R142_Cab_Instrument_Lens",(x,y-.006,2.147),(.405,.009,.131),dim,.007)
    for i,dx in enumerate((-.183,-.146,-.107,-.070,.070,.107,.146,.183)):
        cyl("R142_Cab_Switch_Collar",(x+dx,7.154,2.064),(x+dx,7.154,2.073),
            .015,p["trim"],vertices=12)
        cyl("R142_Cab_Switch_Tip",(x+dx,7.154,2.072),(x+dx,7.154,2.089),
            .010,p["seal"] if i%3 else p["marker"],vertices=10)
    pivot_x = x+.315
    cyl("R142_Cab_Single_Handle_Pedestal",(pivot_x,7.233,2.056),(pivot_x,7.233,2.091),
        .043,p["dark"],vertices=16)
    cyl("R142_Cab_Single_Handle_Stem",(pivot_x,7.233,2.088),(pivot_x,7.192,2.183),
        .018,p["trim"],vertices=12)
    cyl("R142_Cab_Single_Handle_Grip",(pivot_x-.049,7.192,2.183),(pivot_x+.049,7.192,2.183),
        .024,p["cab_seat"],vertices=14)
    box("R142_Cab_Small_Equipment_Hatch",(-1.217,7.039,1.838),(.022,.388,.411),p["wall"],.011)
