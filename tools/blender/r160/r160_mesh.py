"""Small bpy mesh and material routines for the R160 source builder."""
from array import array
import math
from pathlib import Path
import random

import bmesh
import bpy
from mathutils import Vector

from r160_shell import triangles


def material(name,color,metal=0.0,rough=.45,glow=0.0):
    old=bpy.data.materials.get(name)
    if old:
        return old
    mat=bpy.data.materials.new(name)
    rgba=tuple(color) if len(color)==4 else (*color,1)
    mat.diffuse_color=rgba
    if mat.node_tree is None:
        mat.use_nodes=True
    shader=next(n for n in mat.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value=(*rgba[:3],1)
    shader.inputs["Metallic"].default_value=metal
    shader.inputs["Roughness"].default_value=rough
    shader.inputs["Alpha"].default_value=rgba[3]
    if rgba[3]<1:
        mat.surface_render_method="DITHERED"
    if glow:
        shader.inputs["Emission Color"].default_value=(*rgba[:3],1)
        shader.inputs["Emission Strength"].default_value=glow
    return mat


def texture(mat,image,socket="Base Color"):
    tree=mat.node_tree
    tex=tree.nodes.new("ShaderNodeTexImage")
    tex.image=image
    shader=next(n for n in tree.nodes if n.type=="BSDF_PRINCIPLED")
    tree.links.new(tex.outputs["Color"],shader.inputs[socket])
    return tex


def pbr(finishes):
    """Packed, procedural brush and flooring maps; no source photograph pixels."""
    width,height=256,192
    state=random.Random(8843)
    steel,floor,rough=array("f"),array("f"),array("f")
    streaks=[state.uniform(-.041,.039) for _ in range(height)]
    for j in range(height):
        floor_mix=.024*math.cos(j*.082)
        smear=.011*math.sin(j*.14)+.008*math.cos(j*.039)
        for i in range(width):
            sweep=.012*math.sin(i*.036+j*.15)+.007*math.cos((i+j)*.10)
            shade=.633+.49*(streaks[j]+smear+sweep+state.uniform(-.013,.013))
            steel.extend((shade*.969,shade*.998,shade*1.022,1))
            grit=.243+floor_mix+state.uniform(-.034,.036)
            if state.random()<.046:
                grit+=state.uniform(.038,.148)
            floor.extend((grit*.946,grit*.977,grit*1.067,1))
            r=.315+.50*(streaks[j]*.55+state.uniform(-.047,.042))
            rough.extend((r,r,r,1))
    for key,pixels,socket in (
        ("side",steel,"Base Color"),("side",rough,"Roughness"),("deck",floor,"Base Color"),
    ):
        img=bpy.data.images.new("R160_"+key+"_"+socket,width=width,height=height,alpha=False)
        if socket=="Roughness":
            img.colorspace_settings.name="Non-Color"
        img.pixels.foreach_set(pixels)
        img.pack()
        texture(finishes[key],img,socket)


def mesh(name,points,faces,mat,smooth=(),closed=False):
    data=bpy.data.meshes.new(name)
    data.from_pydata(points,[],faces)
    if closed:
        bm=bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(data)
        bm.free()
    data.update()
    data.materials.append(mat)
    if smooth is True:
        smooth=range(len(data.polygons))
    for i in smooth:
        data.polygons[i].use_smooth=True
    ob=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(ob)
    return ob


def box(name,location,size,mat,radius=0):
    x,y,z=location
    a,b,c=(v*.5 for v in size)
    points=[(x-a,y-b,z-c),(x+a,y-b,z-c),(x+a,y+b,z-c),(x-a,y+b,z-c),
            (x-a,y-b,z+c),(x+a,y-b,z+c),(x+a,y+b,z+c),(x-a,y+b,z+c)]
    faces=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    ob=mesh(name,points,faces,mat)
    if radius:
        bevel=ob.modifiers.new("Edge radius","BEVEL")
        bevel.width=radius
        bevel.segments=2
        bevel.harden_normals=True
    return ob


def cylinder(name,start,finish,r,mat,sides=12):
    a,b=Vector(start),Vector(finish)
    q=(b-a).to_track_quat("Z","Y")
    pts=[]
    for end in (a,b):
        for i in range(sides):
            angle=math.tau*i/sides
            pts.append(end+q@Vector((r*math.cos(angle),r*math.sin(angle),0)))
    faces=[tuple(range(sides-1,-1,-1)),tuple(range(sides,2*sides))]
    faces.extend((i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides))
    return mesh(name,pts,faces,mat,range(2,len(faces)))


def tube(name,line,r,mat,sides=10):
    line=[Vector(p) for p in line]
    pts=[]
    for i,point in enumerate(line):
        q=(line[min(i+1,len(line)-1)]-line[max(i-1,0)]).to_track_quat("Z","Y")
        for j in range(sides):
            t=math.tau*j/sides
            pts.append(point+q@Vector((r*math.cos(t),r*math.sin(t),0)))
    end=(len(line)-1)*sides
    faces=[tuple(reversed(range(sides))),tuple(range(end,end+sides))]
    for k in range(len(line)-1):
        for i in range(sides):
            a=sides*k+i
            b=sides*k+(i+1)%sides
            faces.append((a,b,b+sides,a+sides))
    return mesh(name,pts,faces,mat,range(2,len(faces)))


def flat(name,polygon,mapper,mat,flip=False):
    points=[mapper(*v) for v in polygon]
    order=tuple(range(len(points)))
    return mesh(name,points,[order[::-1] if flip else order],mat)


def aperture_plate(name,outline,holes,mapper,reverse_mapper,mat):
    ids={}
    points=[]
    faces=[]
    def face(loop):
        indices=[]
        for point in loop:
            key=tuple(round(float(x),6) for x in Vector(point))
            if key not in ids:
                ids[key]=len(points)
                points.append(key)
            indices.append(ids[key])
        faces.append(indices)
    for tri in triangles(outline,holes):
        face([mapper(*v) for v in tri])
        face([reverse_mapper(*v) for v in reversed(tri)])
    for ring in [outline,*holes]:
        for first,last in zip(ring,ring[1:]+ring[:1]):
            face([mapper(*first),mapper(*last),reverse_mapper(*last),reverse_mapper(*first)])
    return mesh(name,points,faces,mat,closed=True)


def frame_ring(name,outer,inner,mapper,mat,flip=False):
    n=len(outer)
    pts=[mapper(*p) for p in outer+inner]
    faces=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    return mesh(name,pts,[f[::-1] if flip else f for f in faces],mat)


def uv_world(obj,axes=(1,2),scale=(3.37,3.10)):
    layer=obj.data.uv_layers.new(name="FinishUV")
    for p in obj.data.polygons:
        for i in p.loop_indices:
            v=obj.data.vertices[obj.data.loops[i].vertex_index].co
            layer.data[i].uv=(v[axes[0]]/scale[0],v[axes[1]]/scale[1])


class Signs:
    def __init__(self,src):
        self.src=Path(src)

    def stock(self,key,glow=0):
        name="R160_Print_"+key
        mat=bpy.data.materials.get(name)
        if mat is not None:
            return mat
        mat=material(name,(.12,.13,.14,1),rough=.56,glow=glow)
        path=self.src/(key+".png")
        if not path.is_file():
            raise FileNotFoundError(path)
        img=bpy.data.images.load(str(path),check_existing=True)
        img.pack()
        tex=texture(mat,img)
        if glow:
            shader=next(n for n in mat.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
            mat.node_tree.links.new(tex.outputs["Color"],shader.inputs["Emission Color"])
        return mat

    def plate(self,name,key,at,w,h,side,light=0):
        c=Vector(at)
        if side=="ceiling":
            u,v=Vector((1,0,0)),Vector((0,-1,0))
        else:
            if side in ("left","right"):
                u=Vector((0,-1 if side=="left" else 1,0))
            else:
                u=Vector((-1 if side=="front" else 1,0,0))
            v=Vector((0,0,1))
        points=[c+u*w*x+v*h*y for x,y in ((-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5))]
        obj=mesh(name,points,[(0,1,2,3)],self.stock(key,light))
        uv=obj.data.uv_layers.new(name="SignUV")
        for i,value in enumerate(((0,0),(1,0),(1,1),(0,1))):
            uv.data[i].uv=value
        return obj
