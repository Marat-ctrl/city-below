"""Build the detailed R211T pilot or its closed-end R211A counterpart."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Euler, Matrix, Vector

HERE=Path(__file__).parent
sys.path.insert(0,str(HERE.parent))
sys.path.insert(0,str(HERE))
import build_r211 as car
import r211_cab as cab
import r211t_running_optimized as running
from monocoque import outer_skin, validate as validate_shell
from r211t_inner_liner import build as build_inner_liner
from r211_export import export_glb
from r211t_sign_texture import sign, use_atlas
from r211t_cab_realism import build_front, refine_door_nosings
from steel_finish import steel_material, atlas_leaf

SOURCE_BOX=car.box
def BOXX(name,loc,dimensions,material,bevel=0):
    if name.startswith("Door_Status_Segment"):
        # A flush poly is enough for each light. Keep the high/low material switch.
        sign_x=1 if loc[0]>0 else -1
        x=loc[0]+dimensions[0]*.5*sign_x
        y,z=loc[1:]
        width,height=dimensions[1]*.5,dimensions[2]*.5
        points=[(x,y-width,z-height),(x,y+width,z-height),(x,y+width,z+height),(x,y-width,z+height)]
        return car.mesh(name,points,[(0,1,2,3) if sign_x>0 else (3,2,1,0)],material)
    return SOURCE_BOX(name,loc,dimensions,material,bevel)
STOCK_LABEL=car.label
FLOOR=car.FLOOR
CLOSED_ENDS=False

def texture_label(name, content, loc, rotation, size, _mat):
    displayed=content if CLOSED_ENDS else content.replace("4065","4040").replace("4066","4041").replace("A  207 ST","G  COURT SQ")
    if name.startswith("Car_Number"):
        width,height,style=.365,.138,"print"
    elif name.startswith("Side_Destination"):
        width,height,style=.802,.132,"led"
    else:
        width,height,style=.98,.086,"led"
    return sign(name,displayed,loc,rotation,width,height,style)

def cab_face(kind):
    build_front(kind,BOXX,car.cyl,car.mat,sign,*(
        ("A","207 ST") if CLOSED_ENDS else ("G","COURT SQ")))
    if CLOSED_ENDS:
        materials=(steel_material(),None,
                   car.mat("End_Rubber",(.018,.021,.024,1),rough=.70),
                   car.mat("End_Glass",(.046,.070,.093,.37),rough=.15),
                   None,None,None,None)
        for end in (-1,1) if kind=="B" else (-1,):
            cab.closed_end(end,BOXX,car.cyl,materials,add_steel=False)

def carbody(kind):
    wall_strip=car.wall_strip
    saved_box=car.box
    car.label=texture_label
    car.box=BOXX
    car.wall_strip=lambda *args: None
    try:
        car.body(kind)
    finally:
        car.label=STOCK_LABEL
        car.box=saved_box
        car.wall_strip=wall_strip
    old_roof=bpy.data.objects.get("Crowned_Roof")
    if old_roof:
        bpy.data.objects.remove(old_roof,do_unlink=True)
    steel=steel_material()
    lining=car.mat("Interior_Cantrail_Ivory",(.58,.609,.63,1),.05,.48)
    outer_skin(kind,steel,lining,closed_ends=CLOSED_ENDS)
    build_inner_liner(kind,lining)

def saloon(kind):
    from r211t_saloon_realism import build
    build(kind,car.DOORS[kind],BOXX,car.cyl,car.mat)
    if CLOSED_ENDS:
        closed_end_signs(kind)
    for flank in (-1,1):
        rotation=(math.pi/2,0,-flank*math.pi/2)
        for i,y in enumerate(car.DOORS[kind],1):
            face=(flank*1.391,y,3.090)
            sign("Passenger_Door_Notice","Do not hold doors",face,rotation,.652,.045,"print")
            position=Vector((flank*1.284,y,3.183))
            face_rotation=(Matrix.Rotation(flank*.40,3,"Y") @ Euler((math.pi,0,-flank*math.pi/2)).to_matrix())
            normal=face_rotation @ Vector((0,0,1))
            housing=BOXX("Integrated_FCSD_Valance",position-normal*.009,(.942,.239,.023),
                         car.mat("FCSD_Offwhite_Housing",(.55,.57,.60,1),.13,.46),.012)
            housing.rotation_euler=face_rotation.to_euler()
            sign("Passenger_FCSD","207 ST" if CLOSED_ENDS else "COURT SQ",position+normal*.004,face_rotation.to_euler(),.917,.213,"fcsd")
        notice_y=2.96 if kind=="B" else 4.44
        sign("Accessible_Area_Label","PRIORITY SEATING",(flank*1.393,notice_y,1.92),
             rotation,.268,.067,"yellow")

def closed_end_signs(kind):
    housing=car.mat("Passenger_Display_Frame",(.022,.031,.045,1),.18,.38)
    for end in (-1,1) if kind=="B" else (-1,):
        for suffix in ("_lamp","_lamp_housing"):
            fixture=bpy.data.objects.get(f"T_Connection_{end:+d}"+suffix)
            if fixture:
                bpy.data.objects.remove(fixture,do_unlink=True)
        inward=-end
        rot=(math.pi/2,0,math.pi if inward>0 else 0)
        end_y=end*(car.END-.156)
        BOXX("Closed_End_Display_Housing",(0,end_y,3.257),(1.397,.102,.127),housing,.013)
        sign("Passenger_Overhead_Destination","A 207 ST",(0,end_y+inward*.053,3.256),
             rot,1.296,.096,"led")
        sign("Closed_End_Passenger_Warning","DO NOT PASS BETWEEN CARS",
             (0,end*(car.END-.044),2.574),rot,.119,.182)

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

def metal_skin():
    brushed=steel_material()
    faces=("Stainless_Pillar","Stainless_Below_Aperture","Stainless_Above_Aperture","End_Pillar","Leaf_Panel")
    bpy.context.view_layer.update()
    for part in bpy.context.scene.objects:
        if part.type!="MESH" or not part.name.startswith(faces):
            continue
        uv=part.data.uv_layers.new(name="BrushedSteelUV")
        for loop in part.data.loops:
            point=part.matrix_world @ part.data.vertices[loop.vertex_index].co
            uv.data[loop.index].uv=((point.y+car.END)/(2*car.END),(point.z-car.SILL)/(3.6652-car.SILL))
        part.data.materials[0]=brushed

def save(kind, output, is_draft, closed_ends=False):
    global CLOSED_ENDS
    CLOSED_ENDS=closed_ends
    variant="r211a" if CLOSED_ENDS else "r211t"
    use_atlas(CLOSED_ENDS)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1
    scene.name=f"R211A closed ends {kind}" if CLOSED_ENDS else f"R211T pilot open gangway {kind}"
    scene["coupling_pitch_m"]=18.4404
    scene["truck_centers_m"]=13.589
    scene["rail_to_floor_m"]=FLOOR
    scene["rail_to_crown_m"]=3.6652
    scene["body_skin_topology"]="One connected, manifold steel shell with structural apertures."
    if not CLOSED_ENDS:
        scene["pilot_gangway_geometry"]="OG1 visual reconstruction; approximate public aperture."
    car.section("Carbody and passenger doors",lambda: carbody(kind))
    car.section("Cab exterior",lambda: cab_face(kind))
    if kind=="A":
        car.section("Driver cab",car.driver_cab)
    if not is_draft:
        from r211t_gangway import build as shape_gangways
        def gangways():
            shape_gangways(kind,BOXX,car.cyl,car.mat)
            for part in list(bpy.context.scene.objects):
                if part.name.startswith("R211T_Gangway_") and "_Open_Steel_End" in part.name:
                    bpy.data.objects.remove(part,do_unlink=True)
        if not CLOSED_ENDS:
            car.section("Through gangways",gangways)
        car.section("Passenger saloon",lambda: saloon(kind))
    car.section("Trucks and underfloor",lambda: running.build(kind,BOXX,car.cyl,car.mat))
    car.section("Mouldings and fasteners",lambda: details(kind))
    car.section("Rolled doorway reveals",lambda: refine_door_nosings(kind,car))
    metal_skin()
    car.set_edit_view()
    assert not any(part.type=="FONT" for part in scene.objects)
    validate_shell(bpy.data.objects["Welded_Outer_Shell"])
    parts=car.collect_meshes()
    car.validate_model(kind,parts)
    scene["rail_to_crown_m"]=3.6652
    scene.render.fps=30
    stem=variant+("-cab" if kind=="A" else "-intermediate")
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(output/(stem+".blend")),compress=True)
    export_glb(output/(stem+".glb"),parts,leaf_filter=atlas_leaf,separate_serials=True,canonical_uv=True)

if __name__=="__main__":
    arguments=sys.argv[sys.argv.index("--")+1:]
    destination=Path(arguments[1])
    destination.mkdir(parents=True,exist_ok=True)
    save(arguments[0],destination,"--draft" in arguments,"--closed-ends" in arguments)
