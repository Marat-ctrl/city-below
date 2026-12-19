"""Small authored PBR maps and original bitmap-only R142 lettering."""
from array import array
import math
import random

import bpy

FONT = {
    "0":(14,17,19,21,25,17,14),"1":(4,12,4,4,4,4,14),"2":(14,17,1,2,4,8,31),
    "3":(30,1,1,14,1,1,30),"4":(2,6,10,18,31,2,2),"5":(31,16,30,1,1,17,14),
    "6":(6,8,16,30,17,17,14),"7":(31,1,2,4,8,8,8),"8":(14,17,17,14,17,17,14),
    "9":(14,17,17,15,1,2,12),"A":(14,17,17,31,17,17,17),"B":(30,17,17,30,17,17,30),
    "C":(14,17,16,16,16,17,14),"D":(30,17,17,17,17,17,30),"E":(31,16,16,30,16,16,31),
    "F":(31,16,16,30,16,16,16),"G":(14,17,16,23,17,17,15),"H":(17,17,17,31,17,17,17),
    "I":(14,4,4,4,4,4,14),"K":(17,18,20,24,20,18,17),"L":(16,16,16,16,16,16,31),
    "M":(17,27,21,21,17,17,17),"N":(17,25,25,21,19,19,17),"O":(14,17,17,17,17,17,14),
    "P":(30,17,17,30,16,16,16),"R":(30,17,17,30,20,18,17),"S":(15,16,16,14,1,1,30),
    "T":(31,4,4,4,4,4,4),"U":(17,17,17,17,17,17,14),"V":(17,17,17,17,10,10,4),
    "W":(17,17,17,21,21,27,17),"Y":(17,17,10,4,4,4,4),
}


def image(name,w,h,pixel,data=False):
    found = bpy.data.images.get(name)
    if found:
        return found
    out = bpy.data.images.new(name,width=w,height=h,alpha=False)
    if data:
        out.colorspace_settings.name = "Non-Color"
    pixels = array("f")
    for y in range(h):
        for x in range(w):
            pixels.extend((*pixel(x,y),1.0))
    out.pixels.foreach_set(pixels)
    out.pack()
    return out


def attach(material,img,socket="Base Color"):
    tree = material.node_tree
    sample = tree.nodes.new("ShaderNodeTexImage")
    sample.image = img
    sample.extension = "REPEAT" if img.name.startswith("R142_PBR_") else "EXTEND"
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "UVMap"
    tree.links.new(uv.outputs["UV"],sample.inputs["Vector"])
    tree.links.new(sample.outputs["Color"],tree.nodes["Principled BSDF"].inputs[socket])
    return sample


def uv_planar(part, horizontal, vertical, su=1.0, sv=1.0):
    layer = part.data.uv_layers.new(name="UVMap")
    for loop in part.data.loops:
        p = part.data.vertices[loop.vertex_index].co
        layer.data[loop.index].uv = p[horizontal]*su,p[vertical]*sv
    return part


def finish(mat,tier):
    body = mat("R142 Brushed Stainless",(.69,.701,.714,1),metal=1,rough=.34)
    if tier != "far":
        def brush(x,y):
            strip = ((y*1151+y*y*1543)%251)/250-.5
            width = math.sin((x+y*.52)/21)*.007
            stain = .044*max(0,1-y/55)
            gray = .729+strip*.009+width-stain
            return gray*.990,gray,gray*1.01
        attach(body,image("R142_PBR_Steel_Albedo",256,256,brush))
        def rough(x,y):
            brushed = ((y*7129+y*y*1567)%251)/250-.5
            gray = .338+brushed*.032+.023*max(0,1-y/52)
            return 1,gray,1
        tree = body.node_tree
        sample = attach(body,image("R142_PBR_Steel_Roughness",128,128,rough,data=True),"Roughness")
        split = tree.nodes.new("ShaderNodeSeparateColor")
        tree.links.new(sample.outputs["Color"],split.inputs["Color"])
        tree.links.new(split.outputs["Green"],tree.nodes["Principled BSDF"].inputs["Roughness"])
    floor = mat("R142 Graphite Speckled Vinyl",(.115,.126,.133,1),rough=.39)
    if tier!="far":
        rng = random.Random(1426301)
        def chips(x,y):
            gray = .266+rng.uniform(-.041,.039)
            if rng.random()<.033:
                gray += rng.uniform(.085,.29)
            return gray*.98,gray*1.01,gray*1.023
        attach(floor,image("R142_PBR_Floor",256,256,chips))
    return body,floor



def bonnet_finish(mat, base, crown):
    """The pilot set's graphite brow over a satin-silver coated fiberglass face."""
    finish = mat("R142 Coated Fiberglass Bonnet",(.376,.391,.404,1),metal=.42,rough=.39)
    def height(y):
        return base+(y+.5)*(crown-base)/512
    def encoded(linear):
        return 12.92*linear if linear < .0031308 else 1.055*linear**(1/2.4)-.055
    def color(x,y):
        z = height(y)
        if z < 2.060:
            rgb = (.376,.391,.404)
        elif abs(z-3.116)<.006:
            rgb = (.016,.019,.023)
        else:
            rgb = (.027,.032,.039)
        return tuple(encoded(v) for v in rgb)
    def orm(x,y):
        return (1,.39,.42) if height(y)<2.060 else (1,.46,.075)
    attach(finish,image("R142_Bonnet_Color",8,512,color))
    sample = attach(finish,image("R142_Bonnet_Roughness_Metallic",8,512,orm,data=True),"Roughness")
    tree = finish.node_tree
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(sample.outputs["Color"],split.inputs["Color"])
    shader = tree.nodes["Principled BSDF"]
    tree.links.new(split.outputs["Green"],shader.inputs["Roughness"])
    tree.links.new(split.outputs["Blue"],shader.inputs["Metallic"])
    return finish

def pixel_text(width,height,lines,foreground,background,name):
    glyphs = set()
    for message,x0,y0,scale in lines:
        for index,char in enumerate(message):
            for row,pattern in enumerate(FONT.get(char,(0,)*7)):
                for column in range(5):
                    if pattern & (16>>column):
                        x,y = x0+scale*(index*6+column),y0+scale*row
                        glyphs.update((x+xx,y+yy) for xx in range(scale) for yy in range(scale))
    return image(name,width,height,lambda x,y:foreground if (x,height-1-y) in glyphs else background)


def signs(mat,kind):
    text = pixel_text(128,48,[("6301" if kind=="A" else "6302",19,10,4)],
                      (.938,.925,.885),(.026,.028,.028),"R142_Number_"+("6301" if kind=="A" else "6302"))
    plates = mat("R142 Serial Plate",(0.04,0.04,0.04,1),rough=.58)
    attach(plates,text)
    destination = pixel_text(256,64,[("2  FLATBUSH AV",9,6,3),("BROOKLYN COLLEGE",9,32,2)],
                             (.988,.527,.132),(.029,.020,.014),"R142_Amber_Destination")
    display = mat("R142 Amber Destination Panel",(.012,.009,.006,1),rough=.33,emission=.8)
    display.use_backface_culling = True
    attach(display,destination)
    attach(display,destination,"Emission Color")
    def route(x,y):
        dx,dy = x-63.5,y-63.5
        digit = FONT["2"]
        i = (x-42)//9
        j = (99-y)//10
        if 0<=i<5 and 0<=j<7 and digit[j]&(16>>i):
            return 1.,.940,.875
        if dx*dx+dy*dy<54*54:
            if dx*dx+dy*dy>=50*50:
                return .98,.192,.172
            return .679,.023,.034
        return .011,.011,.012
    route_atlas = image("R142_Red_2_Indicator",128,128,route)
    route_material = mat("R142 Red Two Route Display",(.068,.009,.013,1),rough=.37,emission=.78)
    route_material.use_backface_culling = True
    attach(route_material,route_atlas)
    attach(route_material,route_atlas,"Emission Color")
    return plates,display,route_material


def create_serial_textures(directory):
    for number in range(6301,6311):
        bitmap = pixel_text(128,48,[(str(number),19,10,4)],(.938,.925,.885),(.026,.028,.028),
                            f"R142_Export_Serial_{number}")
        bitmap.filepath_raw = str(directory/f"r142-number-{number}.png")
        bitmap.file_format = "PNG"
        bitmap.save()
