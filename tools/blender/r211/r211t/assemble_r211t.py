"""Save a self-contained straight five-car R211T section from the editable cars."""
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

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
    for index,kind in enumerate(("A","B","B","B","A")):
        instance=bpy.data.objects.new(f"Car {index+1} ({kind})",None)
        instance.instance_type="COLLECTION"
        instance.instance_collection=groups[kind]
        instance.location.y=-index*PITCH
        if index==4:
            instance.rotation_euler.z=math.pi
        scene.collection.objects.link(instance)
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
