"""Build the closed-end Kawasaki R160B Siemens five-car assets for City Below."""
import argparse
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
sys.path.insert(0,str(HERE.parent/"r211"))
import r160_exterior as exterior
import r160_mesh as helpers
import r160_running as running
import r160_saloon as saloon
import r160_shell as s
from r211_export import export_glb, pack_meshes, route_material_uvs


def materials(quality):
    specs={
        "side":("R160_Brushed_Stainless",(.43,.48,.52,1),.68,.37),
        "roof":("R160_Rolled_Stainless_Roof",(.37,.40,.43,1),.62,.45),
        "sill":("R160_Gray_Underframe",(.120,.147,.166,1),.39,.51),
        "inner":("R160_Durable_Saloon_Liner",(.60,.62,.62,1),.13,.48),
        "end":("R160_Satin_Fiberglass_Bonnet",(.530,.558,.575,1),.29,.34),
        "reveal":("R160_Folded_Door_Lips",(.44,.45,.47,1),.51,.38),
        "steel_trim":("R160_Machined_Stainless",(.53,.56,.58,1),.67,.27),
        "inner_metal":("R160_Embossed_Interior_Steel",(.49,.53,.55,1),.63,.43),
        "graphite":("R160_Underbody_Graphite",(.038,.044,.048,1),.18,.68),
        "rubber":("R160_Rubber_Seals",(.019,.024,.027,1),.02,.66),
        "mask":("R160_Painted_Black_Cab",(.014,.019,.022,1),.17,.31),
        "glass":("R160_Smoked_Glass",(.105,.156,.198,.29 if quality=="high" else 1),.19,.15),
        "deck":("R160_Charcoal_Vinyl",(.11,.13,.145,1),.02,.42),
        "seat":("R160_Perwinkle_Seat_Enamel",(.236,.326,.451,1),.07,.31),
        "seat_cut":("R160_Seat_Contour",(.215,.29,.402,1),.03,.44),
        "rails":("R160_Stainless_Grab_Rails",(.56,.59,.63,1),.74,.22),
        "ceiling":("R160_Pale_Interior_Panels",(.68,.686,.653,1),.06,.62),
        "console":("R160_Cab_Control_Surfaces",(.147,.164,.174,1),.12,.62),
        "lens":("R160_Clear_Lens_Unlit",(.243,.324,.370,1),.35,.17),
        "truck":("R160_Bogie_Cast_Steel",(.057,.066,.070,1),.36,.63),
        "wheel":("R160_Wheel_Tread_Steel",(.278,.298,.311,1),.74,.32),
        "lamp":("R160_Saloon_Linear_Diffuser",(.94,.92,.82,1),.0,.39,.66),
        "white_lamp":("R160_Headlamp_Warm_White",(.97,.92,.80,1),.0,.23,1.5),
        "lamp_dim":("R160_Amber_Indicator",(.65,.39,.097,1),.0,.49,.33),
    }
    mats={key:helpers.material(*args) for key,args in specs.items()}
    if quality!="far":
        helpers.pbr(mats)
    return mats


def section(name,builder):
    create_before=set(bpy.context.scene.objects)
    builder()
    group=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    for obj in [o for o in bpy.context.scene.objects if o not in create_before]:
        for old in list(obj.users_collection):
            old.objects.unlink(obj)
        group.objects.link(obj)


def stats(kind,quality):
    graph=bpy.context.evaluated_depsgraph_get()
    tri_count=0
    mins=[100.0]*3
    maxs=[-100.0]*3
    objects=list(bpy.context.scene.objects)
    pivots=[x for x in objects if x.type=="EMPTY" and "travel_m" in x]
    n=0
    for part in objects:
        if part.type!="MESH":
            assert part.type=="EMPTY",part.name
            continue
        ev=part.evaluated_get(graph)
        geom=ev.to_mesh()
        geom.calc_loop_triangles()
        tri_count+=len(geom.loop_triangles)
        for v in geom.vertices:
            p=ev.matrix_world@v.co
            for i in range(3):
                mins[i]=min(mins[i],p[i])
                maxs[i]=max(maxs[i],p[i])
        ev.to_mesh_clear()
        n+=1
    assert len(pivots)==(16 if quality=="high" else 0),(quality,len(pivots))
    assert n>45
    assert abs(max(abs(mins[0]),maxs[0])-s.THRESHOLD)<.001,(mins,maxs)
    assert abs(max(abs(mins[1]),maxs[1])-s.PITCH*.5)<.004,(mins,maxs)
    assert abs(maxs[2]-s.ROOF)<.001,(mins,maxs)
    assert abs(mins[2]+.021)<.002,(mins,maxs)
    shell=bpy.data.objects["R160_Welded_Carbody"]
    for side in (-1,1):
        for center in s.DOORS[kind]:
            inside,_loc,*_=shell.ray_cast(Vector((side*1.72,center,s.FLOOR+1.50)),
                                         Vector((-side,0,0)),distance=.55)
            assert not inside,f"Door portal is blocked in welded shell: {side}, {center}"
    bounds=[[round(a,5),round(b,5)] for a,b in zip(mins,maxs)]
    return {"kind":kind,"quality":quality,"objects":n,"triangles":tri_count,"bounds":bounds,
            "door_pivots":len(pivots),"welded_shell_vertices":len(shell.data.vertices)}


def export_static(path, has_serial_plate):
    graph=bpy.context.evaluated_depsgraph_get()
    meshes=[part for part in bpy.context.scene.objects if part.type=="MESH"]
    letters=[part for part in meshes if part.name.startswith("Car_Number")] if has_serial_plate else []
    body=[part for part in meshes if part not in letters]
    proxy=pack_meshes("R160_Distance",body,graph,canonical_uv=True)
    plates=pack_meshes("Serial_Plates",letters,graph,canonical_uv=True) if letters else None
    route_material_uvs([proxy,plates])
    bpy.ops.object.select_all(action="DESELECT")
    proxy.select_set(True)
    if plates:
        plates.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",
        use_selection=True,export_yup=True,export_materials="EXPORT",export_lights=False,
        export_cameras=False,export_animations=False,export_extras=True)


def gltf_summary(path,quality):
    with path.open("rb") as file:
        magic,version,length=struct.unpack("<4sII",file.read(12))
        size,flag=struct.unpack("<I4s",file.read(8))
        doc=json.loads(file.read(size))
    assert magic==b"glTF" and version==2 and length==path.stat().st_size and flag==b"JSON"
    nodes=[item.get("name","") for item in doc["nodes"]]
    models=doc["meshes"]
    tri=0
    for model in models:
        for primitive in model["primitives"]:
            accessor=doc["accessors"][primitive.get("indices",primitive["attributes"]["POSITION"])]
            assert primitive.get("mode",4)==4
            tri+=accessor["count"]//3
    assert not doc.get("animations") and not doc.get("skins")
    if quality=="high":
        pivots=[node for node in doc["nodes"] if "travel_m" in node.get("extras",{})]
        assert len(pivots)==16,nodes
        assert all(abs(n["extras"]["travel_m"]-s.DOOR_TRAVEL)<1e-6 for n in pivots)
        assert "Serial_Plates" in nodes and "Truck_Front" in nodes and "Door_Status" in nodes
        assert len(doc.get("images",[]))>=6
        materials={m["name"]:m for m in doc["materials"]}
        for name in ("find-f","emergency-notice","speaker-grille"):
            material=materials["R160_Print_"+name]
            texture=material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
            image=doc["images"][doc["textures"][texture]["source"]]
            assert image["mimeType"]=="image/png" and "bufferView" in image, name
        assert tri<=67000, f"High tier exceeds target: {tri} triangles"
    elif quality=="mid":
        assert len(models)==2 and len(nodes)==2 and "Serial_Plates" in nodes
    else:
        assert len(models)==1 and len(nodes)==1
    if quality=="far":
        assert tri<=10000, f"Far tier exceeds target: {tri} triangles"
    if quality=="mid":
        assert tri<=30000,f"Middle tier exceeds target: {tri} triangles"
    return {"gltf_triangles":tri,"gltf_meshes":len(models),"gltf_nodes":len(nodes),"file_bytes":length}


def save(kind,quality,folder,prints):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name=f"Kawasaki R160B Siemens — {kind} / {quality}"
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1
    scene["subtype"]="Kawasaki R160B Siemens (ST), reference unit 8843–8847"
    scene["car_pitch_m_game_convention"]=s.PITCH
    scene["truck_centers_m"]=2*s.TRUCK
    scene["floor_from_rail_m"]=s.FLOOR
    scene["aperture_centers_y_m_derived_from_NYCT_elevation"]=list(s.DOORS[kind])
    mats=materials(quality)
    signs=helpers.Signs(prints)
    steps=4 if quality!="far" else 2
    section("Welded stainless body",lambda: s.build_shell(kind,mats,steps))
    section("Front and non-cab end fittings",lambda: (
        exterior.cab_front(mats,signs,quality,steps) if kind=="A" else
        exterior.passenger_end(1,mats,quality,steps),
        exterior.passenger_end(-1,mats,quality,steps),
    ))
    section("Side glazing and fixed doorway returns",lambda: exterior.side_skin(kind,mats,signs,quality,steps))
    section("Passenger sliding door assemblies",lambda: exterior.passenger_doors(kind,mats,signs,quality,steps))
    section("Public passenger saloon and visible cab furnishings",lambda: saloon.build(kind,mats,signs,quality))
    section("Roof equipment, trucks and underfloor",lambda: (exterior.roof_detail(mats,quality),running.build(mats,quality)))
    bpy.context.view_layer.update()
    record=stats(kind,quality)
    name="r160-cab" if kind=="A" else "r160-intermediate"
    suffix={"high":"","mid":"-mid","far":"-lod"}[quality]
    path=folder/(name+suffix+".glb")
    if quality=="high":
        bpy.ops.object.select_all(action="DESELECT")
        direction=Vector((-.9,1,-.28)).to_track_quat("-Z","Y")
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type=="VIEW_3D":
                    view=area.spaces.active.region_3d
                    view.view_location=(0,0,2.1)
                    view.view_rotation=direction
                    view.view_distance=24
                    area.spaces.active.shading.color_type="MATERIAL"
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+".blend")),compress=True)
        export_glb(path,list(scene.objects),separate_serials=True,canonical_uv=True)
    else:
        export_static(path,quality=="mid")
    record.update(gltf_summary(path,quality))
    print("R160_BUILD_QA",json.dumps(record,sort_keys=True))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("kind",choices=("A","B","both"))
    parser.add_argument("output",type=Path)
    parser.add_argument("--prints",type=Path)
    parser.add_argument("--quality",choices=("high","mid","far","all"),default="all")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    args.output.mkdir(parents=True,exist_ok=True)
    for kind in (("A","B") if args.kind=="both" else (args.kind,)):
        for mode in (("high","mid","far") if args.quality=="all" else (args.quality,)):
            save(kind,mode,args.output,args.prints or args.output/"prints")


if __name__=="__main__":
    main()
