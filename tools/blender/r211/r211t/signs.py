"""Rasterized shop lettering and pixel displays, mapped onto plain sign faces."""
from array import array
import math
import bpy
from mathutils import Euler, Vector

GLYPHS = {
 "0":(14,17,19,21,25,17,14),"1":(4,12,4,4,4,4,14),"2":(14,17,1,2,4,8,31),
 "3":(30,1,1,14,1,1,30),"4":(2,6,10,18,31,2,2),"5":(31,16,16,30,1,1,30),
 "6":(14,16,16,30,17,17,14),"7":(31,1,2,4,8,8,8),"8":(14,17,17,14,17,17,14),
 "9":(14,17,17,15,1,1,14),"A":(14,17,17,31,17,17,17),"C":(14,17,16,16,16,17,14),
 "D":(30,17,17,17,17,17,30),"E":(31,16,16,30,16,16,31),"G":(14,17,16,23,17,17,14),
 "H":(17,17,17,31,17,17,17),"I":(14,4,4,4,4,4,14),"K":(17,18,20,24,20,18,17),
 "L":(16,16,16,16,16,16,31),"M":(17,27,21,21,17,17,17),"N":(17,25,21,19,17,17,17),
 "O":(14,17,17,17,17,17,14),"P":(30,17,17,30,16,16,16),"Q":(14,17,17,17,21,18,13),
 "R":(30,17,17,30,20,18,17),"S":(15,16,16,14,1,1,30),"T":(31,4,4,4,4,4,4),
 "U":(17,17,17,17,17,17,14),"W":(17,17,17,21,21,27,17),"-":(0,0,0,31,0,0,0),
}

def face_material(line, aspect, style):
    key=f"Text_{style}_{line.replace(' ','_')}_{round(aspect,1)}"
    material=bpy.data.materials.get(key)
    if material:
        return material
    width=max(96,round(64*aspect))
    height=64
    pixels=array("f")
    floor_bg=(.025,.035,.044,1)
    panel=(.021,.030,.039,1)
    colors={"print":((.90,.92,.94,1),floor_bg),
            "led":((.58,.82,.98,1),panel),
            "route":((.95,.99,.96,1),(.29,.64,.19,1)),
            "yellow":((.125,.10,.043,1),(.92,.66,.058,1)),
            "white":((.095,.13,.17,1),(.78,.82,.84,1))}
    ink,paper=colors[style]
    count=len(line)*6-1
    cell=max(2,min((width-10)//count,52//7))
    dx=(width-count*cell)//2
    dy=(height-7*cell)//2
    for py in range(height):
        row=6-(py-dy)//cell
        for px in range(width):
            gx=(px-dx)//cell
            letter=gx//6
            col=gx%6
            dots=GLYPHS.get(line[letter],(0,)*7) if 0<=letter<len(line) else (0,)*7
            on=0<=row<7 and col<5 and bool(dots[row] & (1<<(4-col)))
            if on and style=="led":
                on=(px-dx)%cell < cell-1 and (py-dy)%cell < cell-1
            pixels.extend(ink if on else paper)
    texture=bpy.data.images.new(key,width=width,height=height,alpha=False)
    texture.pixels.foreach_set(pixels)
    texture.pack()
    material=bpy.data.materials.new(key)
    material.use_nodes=True
    shader=material.node_tree.nodes.get("Principled BSDF")
    artist=material.node_tree.nodes.new("ShaderNodeTexImage")
    artist.image=texture
    artist.interpolation="Linear"
    material.node_tree.links.new(artist.outputs["Color"],shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value=.43
    if style in {"led","route"}:
        material.node_tree.links.new(artist.outputs["Color"],shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value=.75 if style=="led" else .45
    return material

def sign(name,line,loc,rotation,width,height,style="print",is_round=False):
    if is_round:
        outline=[(.5*math.cos(i*math.tau/40),.5*math.sin(i*math.tau/40)) for i in range(40)]
    else:
        outline=[(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]
    transform=Euler(rotation).to_matrix()
    verts=[transform @ Vector((x*width,y*height,0))+Vector(loc) for x,y in outline]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],[tuple(range(len(verts)))])
    mesh.update()
    uv=mesh.uv_layers.new(name="LabelUV")
    for loop in mesh.loops:
        x,y=outline[loop.vertex_index]
        uv.data[loop.index].uv=(x+.5,y+.5)
    mesh.materials.append(face_material(line,width/height,style))
    plaque=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(plaque)
    return plaque
