"""Save a self-contained straight five-car R211T section from the editable cars."""
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).parent))
from r211t_sign_texture import atlas_material

PITCH=18.4404

def load_car(source,label):
    with bpy.data.libraries.load(str(source),link=False) as (available,load):
        load.collections=list(available.collections)
    group=bpy.data.collections.new(label)
    children={child for collection in load.collections for child in collection.children}
    for collection in load.collections:
        if collection not in children:
            group.children.link(collection)
    return group

def printing(group):
    originals=[part for part in group.all_objects if part.name.startswith("Car_Number")
               and not part.name.startswith("Car_Number_Plate")]
    assert len(originals)==4
    for part in originals:
        part.hide_render=True
        part.hide_viewport=True
    return originals

def fit_number(scene, source, parent, serial):
    material,(u0,v0,u1,v1)=atlas_material(str(serial),2.6,"print")
    original=source.data
    plate=bpy.data.objects.new(f"Fleet serial {serial}",original.copy())
    scene.collection.objects.link(plate)
    plate.parent=parent
    plate.matrix_basis=source.matrix_basis.copy()
    uv=plate.data.uv_layers.active
    coords=[loop.uv.copy() for loop in uv.data]
    low=Vector((min(v.x for v in coords),min(v.y for v in coords)))
    span=Vector((max(v.x for v in coords),max(v.y for v in coords)))-low
    for entry,old in zip(uv.data,coords):
        rel_x,rel_y=(old.x-low.x)/span.x,(old.y-low.y)/span.y
        entry.uv=(u0+(u1-u0)*rel_x,v0+(v1-v0)*rel_y)
    plate.data.materials.clear()
    plate.data.materials.append(material)

def main(folder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name="R211T five-car section"
    scene.unit_settings.system="METRIC"
    scene["vehicle_pitch_m"]=PITCH
    scene["unit_coupling_length_m"]=5*PITCH
    groups={
        "A":load_car(folder/"r211t-cab.blend","Cab car"),
        "B":load_car(folder/"r211t-intermediate.blend","Intermediate car"),
    }
    number_plates={kind:printing(group) for kind,group in groups.items()}
    for index,kind in enumerate(("A","B","B","B","A")):
        instance=bpy.data.objects.new(f"Car {index+1} ({kind})",None)
        instance.instance_type="COLLECTION"
        instance.instance_collection=groups[kind]
        instance.location.y=-index*PITCH
        if index==4:
            instance.rotation_euler.z=math.pi
        scene.collection.objects.link(instance)
        for source in number_plates[kind]:
            fit_number(scene,source,instance,4040+index)
    bpy.context.view_layer.update()
    poses=[]
    graph=bpy.context.evaluated_depsgraph_get()
    for part in graph.object_instances:
        if part.is_instance and part.object.type=="MESH":
            poses.extend((part.matrix_world @ Vector(vertex)).y for vertex in part.object.bound_box)
    assert abs(max(poses)-min(poses)-5*PITCH)<.002
    print("R211T five-car bounds:", round(min(poses),4), round(max(poses),4))
    view_direction=Vector((-1,1,-.38)).to_track_quat("-Z","Y")
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=="VIEW_3D":
                view=area.spaces.active.region_3d
                view.view_location=(0,-2*PITCH,2)
                view.view_rotation=view_direction
                view.view_distance=96
                area.spaces.active.shading.color_type="MATERIAL"
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/"r211t-five-car.blend"),compress=True)

if __name__=="__main__":
    main(Path(sys.argv[sys.argv.index("--")+1]))
