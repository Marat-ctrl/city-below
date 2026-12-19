"""Build the open-gangway R211T pilot variant without changing the R211A files."""
from array import array
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

HERE=Path(__file__).parent
sys.path.insert(0,str(HERE.parent))
sys.path.insert(0,str(HERE))
import build_r211 as car
import r211_cab as cab
import r211_running as running
from r211_export import export_glb
from signs import sign

BOXX=car.box
STOCK_LABEL=car.label
FLOOR=car.FLOOR

def texture_label(name, content, loc, rotation, size, _mat):
    displayed=content.replace("4065","4040").replace("4066","4041").replace("A  207 ST","G  COURT SQ")
    if name.startswith("Car_Number"):
        width,height,style=.365,.138,"print"
    elif name.startswith("Side_Destination"):
        width,height,style=.802,.132,"led"
    else:
        width,height,style=.98,.086,"led"
    return sign(name,displayed,loc,rotation,width,height,style)

def cab_face(kind):
    if kind!="A":
        return
    original_sheet=cab.sheet
    original_destination=cab.destination
    def sheet_without_letters(name,*args,**kw):
        if name.startswith("Cab_Route_A_") or name=="Cab_Route_Blue":
            return None
        return original_sheet(name,*args,**kw)
    cab.sheet=sheet_without_letters
    cab.destination=lambda _: None
    steel=car.mat("Stainless",(.37,.41,.45,1),.74,.34)
    try:
        cab.front_end(BOXX,car.cyl,(
           steel,car.mat("Cab_Deep_Blue",(.017,.041,.105,1),.16,.31),
           car.mat("End_Rubber",(.018,.021,.024,1),0,.70),
           car.mat("End_Glass",(.046,.070,.093,.37),0,.15),
           car.mat("Cab_Display_Housing",(.014,.019,.027,1),.10,.39),
           car.mat("Cab_White_LED",(.83,.91,1,1),0,.25,1.2),
           car.mat("Cab_Route_Blue_LED",(.018,.22,.85,1),0,.33,.8),
           car.mat("Cab_Text_LED",(.16,.76,.98,1),0,.33,.8)))
    finally:
        cab.sheet=original_sheet
        cab.destination=original_destination
    orientation=(math.pi/2,0,math.pi)
    sign("Cab_Route_Disc","G",(-.945,9.010,2.87),orientation,.373,.373,"route",True)
    sign("Cab_Destination","COURT SQ",(0,9.015,3.44),orientation,.620,.140,"led")

def carbody(kind):
    car.label=texture_label
    try:
        car.body(kind)
    finally:
        car.label=STOCK_LABEL

def saloon(kind):
    from r211t_saloon import build
    build(kind,car.DOORS[kind],BOXX,car.cyl,car.mat)
    for flank in (-1,1):
        rotation=(math.pi/2,0,-flank*math.pi/2)
        for i,y in enumerate(car.DOORS[kind],1):
            face=(flank*1.404,y,3.117)
            sign("Passenger_Door_Notice","STAND CLEAR",face,rotation,.652,.045,"print")
            position=(flank*1.27,y,3.164)
            panel=(math.pi,0,math.pi/2)
            sign("Passenger_Route_Display","G   COURT SQ",position,panel,1.124,.126,"led")
        notice_y=2.96 if kind=="B" else 4.44
        sign("Accessible_Area_Label","PRIORITY SEATING",(flank*1.406,notice_y,1.92),
             rotation,.268,.067,"yellow")

def details(kind):
    steel=car.mat("Machined_Edge",(.43,.48,.54,1),.77,.32)
    anodized=car.mat("Dark_Anodized",(.087,.107,.128,1),.41,.46)
    for flank in (-1,1):
        for bay in car.DOORS[kind]:
            car.surround("Rounded_Exterior_Door_Frame",flank*1.497,bay,2.109,
                         1.560,1.980,.089,.030,.016,steel)
            for longitudinal in (-.768,.768):
                for z in (1.293,1.561,1.818,2.448,2.860,2.980):
                    car.cyl("Door_Frame_Rivet",(flank*1.505,bay+longitudinal,z),
                            (flank*1.511,bay+longitudinal,z),.008,anodized,10)
            for z in (1.118,1.143):
                BOXX("Rubber_Door_Drain",(flank*1.500,bay,z),(.009,.289,.014),anodized,.003)
        for y in (-7.92,-3.18,3.12):
            if any(abs(y-bay)<.92 for bay in car.DOORS[kind]):
                continue
            BOXX("Body_Inspection_Plate",(flank*1.498,y,1.575),(.016,.315,.226),steel,.015)
            BOXX("Inset_Inspection_Rectangle",(flank*1.508,y,1.575),(.006,.259,.175),anodized,.010)
            for dy in (-.114,.114):
                for z in (1.500,1.651):
                    car.cyl("Inspection_Captive_Fastener",(flank*1.511,y+dy,z),
                            (flank*1.515,y+dy,z),.008,steel,10)
    for index,y in enumerate((-7.55,-4.75,-1.57,1.58,4.76,7.53)):
        BOXX("Undersill_Cable_Channel",(0,y,.912),(1.94,.388,.132),anodized,.018)
        if index%2==0:
            for flank in (-1,1):
                for row in range(7):
                    y_run=y+.13*(row-3)
                    BOXX("Undersill_Cabinet_Louvre",(flank*1.294,y_run,.787),
                         (.016,.086,.041),steel,.007)
    for index,y in enumerate((-7.70,-2.61,2.60,7.70)):
        for flank in (-1,1):
            x=flank*1.12
            frame=BOXX("Shoulder_Service_Seam",(x,y,3.603),(.081,.679,.019),anodized,.007)
            frame.rotation_euler.y=flank*math.radians(11)
            for step in range(8):
                so=BOXX("Shoulder_Service_Fin",(x,y+(step-3.5)*.069,3.613),(.056,.026,.008),steel,.003)
                so.rotation_euler.y=flank*math.radians(11)

def dust_mat():
    key="Brushed_Steel_Color"
    mat=car.mat(key,(.37,.41,.45,1),.74,.35)
    n=256
    rng=random.Random(21140)
    pixels=array("f")
    streaks=[rng.uniform(-.021,.021) for _ in range(n)]
    for y in range(n):
        normalized=y/(n-1)
        grime=.072 * max(0,1-normalized*3.1)
        for x in range(n):
            spread=streaks[y]+rng.uniform(-.005,.005)+.011*math.sin(x*.035+y*.020)
            gray=.690+spread-grime
            pixels.extend((gray*.966,gray,gray*1.022,1))
    pic=bpy.data.images.new(key,width=n,height=n,alpha=False)
    pic.pixels.foreach_set(pixels)
    pic.pack()
    sample=mat.node_tree.nodes.new("ShaderNodeTexImage")
    sample.image=pic
    mat.node_tree.links.new(sample.outputs["Color"],mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return mat

def metal_skin():
    brushed=dust_mat()
    faces=("Stainless_Pillar","Stainless_Below_Aperture","Stainless_Above_Aperture","End_Pillar","Leaf_Panel")
    bpy.context.view_layer.update()
    for part in bpy.context.scene.objects:
        if part.type!="MESH" or not part.name.startswith(faces):
            continue
        uv=part.data.uv_layers.new(name="BrushedSteelUV")
        for loop in part.data.loops:
            point=part.matrix_world @ part.data.vertices[loop.vertex_index].co
            uv.data[loop.index].uv=(point.y/2.3,(point.z-car.SILL)/(car.SHOULDER-car.SILL))
        part.data.materials[0]=brushed

def save(kind, output, is_draft):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1
    scene.name=f"R211T pilot open gangway {kind}"
    scene["coupling_pitch_m"]=18.4404
    scene["truck_centers_m"]=13.589
    scene["rail_to_floor_m"]=FLOOR
    scene["rail_to_crown_m"]=3.6652
    scene["pilot_gangway_geometry"]="OG1 visual reconstruction; approximate public aperture."
    car.section("Carbody and passenger doors",lambda: carbody(kind))
    car.section("Cab exterior",lambda: cab_face(kind))
    if kind=="A":
        car.section("Driver cab",car.driver_cab)
    if not is_draft:
        from r211t_gangway import build as shape_gangways
        car.section("Through gangways",lambda: shape_gangways(kind,BOXX,car.cyl,car.mat))
        car.section("Passenger saloon",lambda: saloon(kind))
    car.section("Trucks and underfloor",lambda: running.build(kind,BOXX,car.cyl,car.mat))
    car.section("Mouldings and fasteners",lambda: details(kind))
    metal_skin()
    car.set_edit_view()
    assert not any(part.type=="FONT" for part in scene.objects)
    parts=car.collect_meshes()
    car.validate_model(kind,parts)
    scene["rail_to_crown_m"]=3.6652
    scene.render.fps=30
    stem="r211t-cab" if kind=="A" else "r211t-intermediate"
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(output/(stem+".blend")),compress=True)
    export_glb(output/(stem+".glb"),parts)

if __name__=="__main__":
    arguments=sys.argv[sys.argv.index("--")+1:]
    destination=Path(arguments[1])
    destination.mkdir(parents=True,exist_ok=True)
    save(arguments[0],destination,"--draft" in arguments)
