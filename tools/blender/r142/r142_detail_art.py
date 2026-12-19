"""Original R142 near-view graphics. All labels, dots and graduations are raster."""
from math import cos, pi, sin
from random import Random

import bpy

from r142_surface import FONT, attach, image

SIZE = (1024,512)
TILES = {
    "operator": (0,0,240,240), "door_warning": (240,0,256,58),
    "intercom": (760,0,128,240), "instruments": (896,0,128,240),
    "strip": (0,256,740,152), "diagram": (760,256,264,256),
    "electrical": (240,140,256,70), "end1": (240,210,48,42),
    "end2": (288,210,48,42),
}
for i, side in enumerate("LR"):
    for n in range(1,4):
        TILES[side+str(n)] = (248+(i*3+n-1)*63,72,54,54)

INK = (.069,.077,.081)
IVORY = (.92,.92,.875)
BLUE = (.083,.208,.422)
RED = (.729,.106,.157)
PEWTER = (.573,.589,.587)


def _atlas():
    width,height = SIZE
    pixels = {}
    letters = dict(FONT)
    letters["X"] = (17,17,10,4,10,17,17)
    letters["Z"] = (31,1,2,4,8,16,31)
    def mark(x,y,color):
        if 0<=x<width and 0<=y<height:
            pixels[x,y] = color
    def rect(x,y,w,h,color):
        for v in range(y,y+h):
            for u in range(x,x+w):
                mark(u,v,color)
    def dot(x,y,r,color):
        for v in range(y-r,y+r+1):
            for u in range(x-r,x+r+1):
                if (u-x)**2+(v-y)**2 <= r*r:
                    mark(u,v,color)
    def line(x0,y0,x1,y1,r,color):
        steps = max(abs(x1-x0),abs(y1-y0),1)
        for k in range(steps+1):
            dot(round(x0+(x1-x0)*k/steps),round(y0+(y1-y0)*k/steps),r,color)
    def write(msg,x,y,scale,color):
        for j,c in enumerate(msg):
            for row,pattern in enumerate(letters.get(c,(0,)*7)):
                for column in range(5):
                    if pattern&(16>>column):
                        rect(x+(6*j+column)*scale,y+row*scale,scale,scale,color)
    def field(key,color):
        x,y,w,h = TILES[key]
        rect(x,y,w,h,color)
        return x,y,w,h

    x,y,_,_ = field("operator",IVORY)
    dot(x+120,y+75,56,BLUE)
    write("MTA",x+76,y+58,5,IVORY)
    write("NEW YORK CITY",x+42,y+151,2,BLUE)
    write("SUBWAY",x+85,y+171,2,BLUE)

    x,y,_,_ = field("door_warning",INK)
    dot(x+24,y+29,15,RED)
    line(x+13,y+18,x+35,y+40,2,IVORY)
    write("DO NOT LEAN ON",x+50,y+11,2,IVORY)
    write("DOOR",x+50,y+33,2,IVORY)

    for key in ("L1","L2","L3","R1","R2","R3"):
        x,y,_,_ = field(key,INK)
        write(key,x+10,y+17,3,IVORY)
    for n in (1,2):
        x,y,_,_ = field("end"+str(n),INK)
        write(str(n),x+16,y+11,3,IVORY)

    x,y,_,_ = field("intercom",PEWTER)
    for row in range(13):
        for col in range(10):
            dot(x+33+col*7,y+24+row*6,1,INK)
    write("PASSENGER",x+12,y+118,2,INK)
    write("INTERCOM",x+17,y+137,2,INK)
    dot(x+63,y+190,12,RED)
    rect(x+18,y+215,90,3,(.261,.267,.263))

    x,y,_,_ = field("electrical",(.865,.867,.831))
    rect(x+5,y+5,246,60,(.638,.660,.630))
    write("ACCESS PANEL",x+16,y+16,2,INK)
    write("AUTHORIZED CREW",x+16,y+37,2,INK)

    x,y,_,_ = field("instruments",(.069,.080,.084))
    dot(x+63,y+67,55,(.119,.133,.137))
    dot(x+63,y+67,49,INK)
    for i in range(11):
        t = (140+26*i)*pi/180
        line(x+63+round(36*cos(t)),y+67+round(36*sin(t)),
             x+63+round(44*cos(t)),y+67+round(44*sin(t)),1,IVORY)
    line(x+63,y+67,x+37,y+94,2,RED)
    write("MPH",x+45,y+78,2,IVORY)
    for i in range(3):
        rect(x+14,y+137+i*25,100,14,(.102,.167,.147))
        for k in range(7):
            dot(x+23+k*12,y+144+i*25,2,(.305,.549,.322))

    x,y,_,_ = field("strip",(.056,.067,.068))
    rect(x+12,y+12,716,128,(.108,.118,.117))
    dot(x+48,y+47,27,RED)
    write("2",x+39,y+33,4,IVORY)
    write("7 AV EXPRESS",x+92,y+24,4,IVORY)
    write("WAKEFIELD TO FLATBUSH AV",x+94,y+59,3,(.817,.813,.772))
    line(x+49,y+103,x+701,y+103,3,RED)
    for k in range(15):
        dot(x+50+k*46,y+103,6,IVORY)
        dot(x+50+k*46,y+103,3,INK)
    write("TIMES SQ",x+287,y+119,2,IVORY)
    write("ATLANTIC AV",x+535,y+119,2,IVORY)

    x,y,_,_ = field("diagram",(.638,.771,.784))
    rect(x+11,y+11,243,235,(.856,.855,.769))
    for k in range(7):
        line(x+21,y+75+k*22,x+246,y+51+k*22,1,(.734,.735,.659))
        line(x+39+k*27,y+72,x+58+k*25,y+236,1,(.692,.728,.647))
    line(x+62,y+206,x+134,y+63,3,RED)
    line(x+118,y+198,x+176,y+112,2,BLUE)
    line(x+88,y+230,x+217,y+102,2,(.291,.493,.371))
    for k in range(6):
        dot(x+62+k*14,y+206-k*27,4,IVORY)
    dot(x+37,y+35,15,RED)
    write("2",x+31,y+26,3,IVORY)
    write("NEW YORK",x+63,y+20,3,INK)
    write("CITY SUBWAY",x+63,y+44,2,INK)

    return image("R142 Detail Label Atlas",width,height,
                 lambda x,y:pixels.get((x,height-1-y),INK))


def atlas_material(mat):
    material = mat("R142 Detail Raster Labels",(.55,.55,.53,1),rough=.46)
    material.use_backface_culling = True
    attach(material,_atlas())
    return material


def uv_tile(obj,key):
    x,y,w,h = TILES[key]
    width,height = SIZE
    layer = obj.data.uv_layers.get("UVMap")
    for entry in layer.data:
        u,v = entry.uv
        entry.uv = ((x+1+u*(w-2))/width,1-(y+h-1-v*(h-2))/height)
    obj["raster_label_tile"] = key
    return obj


def speaker_material(mat):
    def perforation(x,y):
        radius = (x-63.5)**2+(y-63.5)**2
        if radius < 34*34 and x%8 in (2,3) and y%8 in (1,2,3,4):
            return (.22,.23,.22)
        return (.653,.661,.638)
    material = mat("R142 Speaker Stamped Perforations",(.54,.55,.51,1),rough=.58)
    attach(material,image("R142 Speaker Perforated Face",128,128,perforation))
    return material


def scuff_material(mat):
    material = mat("R142 Small Sill Scuffs",(.3,.3,.28,.84),rough=.65)
    material.use_backface_culling = True
    texture = bpy.data.images.new("R142 Door Sill Scratch Field",width=128,height=64,alpha=True)
    pixels = [0.0]*(128*64*4)
    rand = Random(1426301)
    for i in range(34):
        left = rand.randint(6,89)
        y = rand.randint(7,51)
        span = rand.randint(5,36)
        slope = rand.uniform(-.24,.13)
        for step in range(span):
            x = left+step
            if x>=124:
                break
            point = (round(y+step*slope)*128+x)*4
            if 0<=point<len(pixels)-3:
                opacity = min(step,span-step,4)/4
                pixels[point:point+4] = [.482,.473,.443,opacity*.23]
    texture.pixels.foreach_set(pixels)
    texture.pack()
    sample = attach(material,texture)
    material.node_tree.links.new(sample.outputs["Alpha"],material.node_tree.nodes["Principled BSDF"].inputs["Alpha"])
    return material
