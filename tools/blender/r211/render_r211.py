"""Render review images from the native car files without altering those files."""
import os
from pathlib import Path
import sys
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).parent))
from build_r211 import box,mat

def point(part, target):
    part.rotation_euler=(Vector(target)-part.location).to_track_quat("-Z","Y").to_euler()

def camera(location,target,lens):
    bpy.ops.object.camera_add(location=location)
    view=bpy.context.object
    point(view,target)
    view.data.lens=lens
    bpy.context.scene.camera=view
    return view

def area(name,location,target,power,size,color,stretch=1):
    light=bpy.data.lights.new(name,"AREA")
    light.energy=power
    light.color=color
    light.shape="RECTANGLE"
    light.size=size
    light.size_y=size*stretch
    panel=bpy.data.objects.new(name,light)
    bpy.context.collection.objects.link(panel)
    panel.location=location
    point(panel,target)
    return panel

def track():
    pit=mat("Track_Bed",(.055,.058,.066,1),.01,.92)
    rail=mat("Rail",(.18,.21,.23,1),.83,.34)
    head=mat("Railhead",(.52,.56,.58,1),.92,.26)
    ties=mat("Concrete_Ties",(.15,.16,.17,1),.02,.92)
    box("Track_Bed",(0,0,-.335),(45,64,.28),pit,.01)
    for x in (-.746,.746):
        box("Rail_Web",(x,0,-.092),(.042,42,.136),rail,.006)
        box("Rail_Crown",(x,0,-.019),(.067,42,.038),head,.008)
        box("Rail_Base",(x,0,-.171),(.120,42,.025),rail,.004)
    for index in range(-23,24):
        box("Track_Tie",(0,index*.64,-.212),(2.59,.195,.093),ties,.012)

def outside(is_three_quarter):
    track()
    if is_three_quarter:
        camera((9.9,17.1,4.35),(0,1.33,1.89),39)
    else:
        camera((18,0,3.8),(0,0,1.7),34)
    area("Large_Key",(0,4,8),(0,0,0),3700,14,(.86,.94,1),.54)
    area("Warm_Bounce",(5,1,3.8),(0,0,2.1),950,11,(1,.85,.69),.23)
    area("Edge_Light",(-5,-4,4.0),(0,1,1.9),2100,10,(.58,.74,1),.25)
    area("Cab_Reflection",(-1,13,5.3),(0,7.8,2.6),1030,6,(.83,.91,1),.43)

def saloon():
    camera((.03,5.88,2.58),(.045,-6.67,2.38),22)
    for y in (-7.15,-3.3,0,3.3,6.65):
        area("Ceiling_Bounce",(0,y,3.20),(0,y,1.40),55,2.3,(1,.93,.82),.46)
    area("Glass_Bounce",(3,4,2.4),(0,3.2,2.2),85,6,(.70,.82,1),.35)

def setup(scene,filename):
    scene.world=bpy.data.worlds.new("Review_Sky")
    scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value=(.24,.31,.43,1)
    bg.inputs["Strength"].default_value=.24
    scene.render.engine=os.getenv("R211_RENDER_ENGINE","CYCLES")
    if scene.render.engine=="CYCLES":
        scene.cycles.device="CPU"
        scene.cycles.samples=24
        scene.cycles.use_denoising=True
        scene.cycles.max_bounces=5
        scene.cycles.transparent_max_bounces=7
    scene.render.resolution_x=1180
    scene.render.resolution_y=740
    scene.render.resolution_percentage=int(os.getenv("R211_RENDER_SCALE","100"))
    scene.view_settings.view_transform="AgX"
    scene.render.image_settings.file_format="PNG"
    scene.render.filepath=str(filename)
    scene.render.threads_mode="FIXED"
    scene.render.threads=2

if __name__=="__main__":
    mode,filename=sys.argv[sys.argv.index("--")+1:]
    if mode=="saloon":
        saloon()
    else:
        outside(mode=="cab")
    setup(bpy.context.scene,filename)
    bpy.ops.render.render(write_still=True)
