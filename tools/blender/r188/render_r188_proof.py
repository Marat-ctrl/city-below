"""Render two temporary CPU-only review images from the R188 cab source."""
import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def aim(obj,target):
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()


def light(name,location,target,power,size,color=(1,1,1)):
    data=bpy.data.lights.new(name,"AREA")
    data.energy=power
    data.shape="DISK"
    data.size=size
    data.color=color
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.location=location
    aim(obj,target)


def setup(source,resolution):
    bpy.ops.wm.open_mainfile(filepath=str(source),load_ui=False)
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    scene.cycles.device="CPU"
    scene.cycles.samples=8
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=2
    scene.cycles.glossy_bounces=2
    scene.cycles.transparent_max_bounces=5
    scene.render.threads_mode="FIXED"
    scene.render.threads=1
    scene.render.resolution_x,scene.render.resolution_y=resolution
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.render.image_settings.color_mode="RGB"
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    world=bpy.data.worlds.new("Review station sky")
    world.use_nodes=True
    scene.world=world
    world.node_tree.nodes["Background"].inputs[0].default_value=(.432,.522,.672,1)
    world.node_tree.nodes["Background"].inputs[1].default_value=.24
    return scene


def camera(scene,location,target,lens):
    data=bpy.data.cameras.new("Review")
    data.lens=lens
    data.clip_end=160
    obj=bpy.data.objects.new("Review",data)
    bpy.context.collection.objects.link(obj)
    obj.location=location
    aim(obj,target)
    scene.camera=obj


def proof_ground():
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,-.048))
    object=bpy.context.object
    ground=bpy.data.materials.new("Neutral inspection floor")
    ground.diffuse_color=(.089,.094,.099,1)
    object.data.materials.append(ground)
    rail=bpy.data.materials.new("Temporary rail reference")
    rail.diffuse_color=(.193,.215,.223,1)
    for x in (-.7175,.7175):
        bpy.ops.mesh.primitive_cube_add(size=2,location=(x,0,-.021))
        obj=bpy.context.object
        obj.scale=(.035,12.5,.020)
        obj.data.materials.append(rail)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("mode",choices=("exterior","interior","cab"))
    options=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    scene=setup(options.source,(840,560))
    if options.mode=="interior":
        camera(scene,(0.01,5.205,2.733),(0,-5.80,2.103),22)
        for y in (-6.5,-4.04,-.35,2.95,6.45):
            light("Review Saloon Fill",(0,y,3.126),(0,y,1.150),36,.389)
    else:
        proof_ground()
        if options.mode=="exterior":
            camera(scene,(9.65,13.50,5.99),(0,.86,1.91),44)
        else:
            camera(scene,(3.80,15.20,3.31),(0,7.0,2.10),48)
        light("Roof Stripe",(-4,3.5,8),(0,2.0,1.8),1420,7.5,(1.0,.889,.760))
        light("Broad Side Fill",(5.4,-3.6,4.0),(0,0,1.8),1180,6.5,(.77,.874,1.0))
        light("Cab Fill",(1.7,13.0,5.1),(0,6.9,1.9),520,4.1)
    scene.render.filepath=str(options.output)
    bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    main()
