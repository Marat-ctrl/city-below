"""Render exterior and passenger-interior checks from the editable A or B car."""
from pathlib import Path
import sys

import bpy
from mathutils import Vector

output = Path(sys.argv[sys.argv.index("--")+1])
output.mkdir(parents=True,exist_ok=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1440
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 91
scene.view_settings.view_transform = "AgX"
scene.world = bpy.data.worlds.new("Review_Sky")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.31,.34,.40,1.0)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .38


def point(part,target):
    part.rotation_euler = (Vector(target)-part.location).to_track_quat("-Z","Y").to_euler()


def softbox(name, xyz, target, power, size, color, size_y=None):
    light = bpy.data.lights.new(name,"AREA")
    lamp = bpy.data.objects.new(name,light)
    scene.collection.objects.link(lamp)
    lamp.location = xyz
    light.energy = power
    light.color = color
    light.size = size
    if size_y is not None:
        light.shape = "RECTANGLE"
        light.size_y = size_y
    point(lamp,target)
    return lamp


def solid(name,center,size,color,metallic=.0,roughness=.65):
    bpy.ops.mesh.primitive_cube_add(size=1,location=center)
    ob = bpy.context.object
    ob.name = name
    ob.scale = size
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*color,1)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    ob.data.materials.append(mat)


def photo(name,where,target,focal):
    camera.location = where
    point(camera,target)
    camera.data.lens = focal
    scene.render.filepath = str(output/(name+".jpg"))
    bpy.ops.render.render(write_still=True)


camera_data = bpy.data.cameras.new("Review_Camera")
camera = bpy.data.objects.new("Review_Camera",camera_data)
scene.collection.objects.link(camera)
scene.camera = camera
solid("Backdrop",(0,0,-.427),(220,220,.200),(.049,.056,.067))
for side in (-1,1):
    solid("Rail",(side*.7175,0,-.050),(.068,42,.100),(.299,.350,.407),.62,.27)
for j in range(-23,24):
    solid("Tie",(0,j*.57,-.144),(2.261,.228,.088),(.073,.064,.057))
softbox("Daylight",(7.1,1.8,11),(0,0,1.1),4100,9.5,(.95,.971,1),16)
softbox("Nose bounce",(-5.4,14.4,5.3),(0,8.52,1.65),2640,7,(1,.923,.817),5)
softbox("Roof rim",(-6.43,-3.3,8.2),(0,-1.7,2.1),3200,6.6,(.782,.864,1),14)
is_cab = " A " in scene.name
if is_cab:
    photo("r179-exterior",(13.0,20.0,4.59),(0,1.28,1.70),47)
else:
    photo("r179-intermediate",(-11.0,21.0,4.9),(0,1.28,1.55),49)
for y in (-7.15,-3.42,.09,3.55,6.82):
    softbox("Saloon fixture",(.11,y,3.263),(0,y,1.0),52,1.37,(1,.964,.898),2.02)
if is_cab:
    photo("r179-saloon",(.25,-8.22,2.75),(.04,4.52,2.60),22)
else:
    photo("r179-intermediate-saloon",(.23,-8.22,2.70),(-.04,4.52,2.59),23)
