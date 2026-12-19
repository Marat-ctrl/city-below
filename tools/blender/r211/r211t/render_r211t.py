"""Review the textured R211T nose and the joined pilot gangways."""
import os
from pathlib import Path
import sys
import bpy

HERE=Path(__file__).parent
sys.path.insert(0,str(HERE.parent))
from render_r211 import area, camera, outside, setup, track

def append_car(source,y,label):
    with bpy.data.libraries.load(str(source),link=False) as (available,load):
        load.collections=list(available.collections)
    module=bpy.data.collections.new(label)
    children={child for collection in load.collections for child in collection.children}
    for collection in load.collections:
        if collection not in children:
            module.children.link(collection)
    instance=bpy.data.objects.new(label,None)
    instance.instance_type="COLLECTION"
    instance.instance_collection=module
    instance.location.y=y
    bpy.context.scene.collection.objects.link(instance)

def walkway(source):
    append_car(source,-18.4404,"Intermediate car 1")
    append_car(source,-36.8808,"Intermediate car 2")
    camera((.255,-6.69,2.50),(0.019,-21.5,2.395),22)
    for y in (-37,-33,-29,-26,-23,-20,-17,-14,-11,-8,-5):
        area("Soft_Cove_Bounce",(0,y,3.187),(0,y,1.35),58,2.5,(.95,.96,1),.44)
    for y in (-27.66,-9.22):
        area("Gangway_Upper_Fill",(0,y,3.10),(0,y,1.37),33,.50,(.92,.93,.87),.71)

def coupling(source):
    append_car(source,-18.4404,"Intermediate car 1")
    track()
    camera((7.25,-3.15,3.55),(0,-9.19,2.1),54)
    area("Side_Softbox",(3,-8,6),(0,-9,1.9),1150,5.5,(.92,.96,1),.43)
    area("Fold_Edge",(-2,-9.4,6),(0,-9.2,2.4),950,4.2,(.79,.86,1),.50)
    area("Rail_Bounce",(3,-12.8,2.0),(0,-8.7,1.45),385,7,(1,.90,.77),.44)

def main():
    mode,filename,source=sys.argv[sys.argv.index("--")+1:]
    if mode=="gangway":
        walkway(Path(source))
    elif mode=="coupling":
        coupling(Path(source))
    else:
        outside(mode=="cab")
    setup(bpy.context.scene,filename)
    if os.getenv("R211_RENDER_ENGINE","CYCLES")=="CYCLES":
        bpy.context.scene.cycles.samples=20
    bpy.ops.render.render(write_still=True)

if __name__=="__main__":
    main()
