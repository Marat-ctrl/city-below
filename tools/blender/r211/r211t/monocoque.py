"""One continuous R211T steel shell with physically cut door, glass and end openings."""
import math
from collections import defaultdict, deque

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

import build_r211 as car
from r211t_cab_realism import FASCIA_OUTLINE
from r211t_gangway import HEAD_Z, aperture

Z_BASE=car.SILL
Z_SHOULDER=car.SHOULDER
W=car.SIDE
END=car.END
THICK=.033

def inside(x,z,outline):
    hit=False
    for (x0,z0),(x1,z1) in zip(outline,outline[1:]+outline[:1]):
        if (z0>z)!=(z1>z) and x<x0+(x1-x0)*(z-z0)/(z1-z0):
            hit=not hit
    return hit

def section(radius_steps=4):
    # Subdivide measured/profile-derived roof anchors without changing section extrema.
    anchors=[(0,3.6652),(.33,3.6644),(.65,3.661),(1.05,3.642),(1.30,3.592),
             (1.427,3.500),(1.485,3.360),(1.492,3.255)]
    half=[anchors[0]]
    for i,((x0,z0),(x1,z1)) in enumerate(zip(anchors,anchors[1:])):
        p0=Vector(anchors[max(0,i-1)])
        p1=Vector((x0,z0))
        p2=Vector((x1,z1))
        p3=Vector(anchors[min(len(anchors)-1,i+2)])
        for k in range(1,radius_steps+1):
            t=k/radius_steps
            p=.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t)
            if k<radius_steps:
                half.append((max(x0,min(x1,p.x)),max(z1,min(z0,p.y))))
            else:
                half.append((x1,z1))
    # Preserve the last nearly vertical drop without repeated x/z pairs.
    return [(-x,z) for x,z in reversed(half[1:])]+half

def door_cut(center):
    width=car.DOOR_WIDTH
    low=car.FLOOR
    high=car.FLOOR+1.905
    borders=[]
    for sy,sz,phase,radius in ((1,1,0,.068),(-1,1,90,.068),(-1,-1,180,.013),(1,-1,270,.013)):
        y=center+sy*(width*.5-radius)
        z=(low+high)*.5+sz*((high-low)*.5-radius)
        for k in range(6):
            theta=math.radians(phase+18*k)
            borders.append((y+radius*math.cos(theta),z+radius*math.sin(theta)))
    return borders

class Skin:
    def __init__(self):
        self.vertices=[]
        self.faces=[]
        self.regions=[]
        self.joined={}
        self.face_keys=set()

    def vertex(self,location):
        key=tuple(round(axis,5) for axis in location)
        if key not in self.joined:
            self.joined[key]=len(self.vertices)
            self.vertices.append(location)
        return self.joined[key]

    def face(self,points,region):
        indices=tuple(self.vertex(point) for point in points)
        if len(set(indices))<3:
            return
        key=tuple(sorted(indices))
        if key not in self.face_keys:
            self.faces.append(indices)
            self.regions.append(region)
            self.face_keys.add(key)

    def cut_face(self,outline,holes,map_point,region):
        points=[]; edges=[]
        for line in (outline,*holes):
            start=len(points)
            points += [Vector(point) for point in line]
            edges += [(start+i,start+(i+1)%len(line)) for i in range(len(line))]
        coords,_,triangles,*_=delaunay_2d_cdt(points,edges,[],0,1e-6)
        for face in triangles:
            x=sum(coords[i][0] for i in face)/len(face)
            z=sum(coords[i][1] for i in face)/len(face)
            if inside(x,z,outline) and not any(inside(x,z,hole) for hole in holes):
                self.face([map_point(*coords[i]) for i in face],region)

def add_mapped_uv(data,regions):
    atlas=data.uv_layers.new(name="MonocoqueUV")
    for polygon,region in zip(data.polygons,regions):
        for loop_index in polygon.loop_indices:
            pos=data.vertices[data.loops[loop_index].vertex_index].co
            if region in ("side","end"):
                at=pos.y if region=="side" else pos.x
                along=(at+END)/(2*END)
                if region=="end":
                    along=.16 if pos.y<0 else .84
                    along+=pos.x*.042
                height=(pos.z-Z_BASE)/(3.6652-Z_BASE)
                if region=="side" and pos.x<0:
                    along=1.0-along
                elif region=="side":
                    along=.05+.89*along
                atlas.data[loop_index].uv=(along,height)
            else:
                atlas.data[loop_index].uv=((pos.y+END)/(2*END),.84+pos.x*.058)

def finish(skin,exterior,interior):
    data=bpy.data.meshes.new("R211T_Monocoque")
    data.from_pydata(skin.vertices,[],skin.faces)
    data.update()
    add_mapped_uv(data,skin.regions)
    data.materials.append(exterior)
    data.materials.append(interior)
    for polygon,region in zip(data.polygons,skin.regions):
        polygon.use_smooth=region=="crown"
    model=bmesh.new()
    model.from_mesh(data)
    bmesh.ops.recalc_face_normals(model,faces=list(model.faces))
    if model.calc_volume(signed=True)<0:
        bmesh.ops.reverse_faces(model,faces=list(model.faces))
    model.to_mesh(data)
    model.free()
    shell=bpy.data.objects.new("Welded_Outer_Shell",data)
    bpy.context.collection.objects.link(shell)
    rim=shell.modifiers.new("Continuous steel and aperture returns","SOLIDIFY")
    rim.thickness=THICK
    rim.offset=-1
    rim.use_even_offset=True
    rim.use_rim=True
    rim.material_offset=1
    rim.material_offset_rim=1
    shell["structure"]="One welded outer mesh with continuous inner wall and aperture rims."
    return shell

def outer_skin(kind,exterior,interior,closed_ends=False):
    skin=Skin()
    crown=section()
    outline=[(-END,Z_BASE),(END,Z_BASE),(END,Z_SHOULDER),(-END,Z_SHOULDER)]
    centers=car.DOORS[kind]
    edges=sorted(val for y in centers for val in (y-car.DOOR_WIDTH/2,y+car.DOOR_WIDTH/2))
    window_boxes=car.windows_for(kind,edges)
    prepunched=[door_cut(y) for y in centers]
    prepunched.extend(car.rounded(y,z,w,h,.067) for y,w,z,h,_ in window_boxes)
    for flank in (-1,1):
        skin.cut_face(outline,prepunched,lambda y,z:(flank*W,y,z),"side")
    for (x0,z0),(x1,z1) in zip(crown,crown[1:]):
        skin.face([(x0,-END,z0),(x1,-END,z1),(x1,END,z1),(x0,END,z0)],"crown")
    skin.face([(-W,-END,Z_BASE),(-W,END,Z_BASE),(W,END,Z_BASE),(W,-END,Z_BASE)],"pan")
    end_outline=[(-W,Z_BASE),(W,Z_BASE),*reversed(crown)]
    for direction in (-1,1):
        if direction == 1 and kind == "A":
            cut=[list(FASCIA_OUTLINE)]
        elif closed_ends:
            from r211_cab import closed_end_apertures
            cut=closed_end_apertures()
        else:
            cut=[aperture(.501,HEAD_Z+.097)]
        skin.cut_face(end_outline,cut,lambda x,z:(x,direction*END,z),"end")
    return finish(skin,exterior,interior)

def validate(shell):
    graph=bpy.context.evaluated_depsgraph_get()
    evaluated=shell.evaluated_get(graph)
    result=evaluated.to_mesh()
    joined=bmesh.new(); joined.from_mesh(result)
    islands=0; seen=set()
    for v in joined.verts:
        if v in seen:
            continue
        islands+=1
        queue=deque([v]); seen.add(v)
        while queue:
            vertex=queue.popleft()
            for edge in vertex.link_edges:
                other=edge.other_vert(vertex)
                if other not in seen:
                    seen.add(other); queue.append(other)
    bad_edges=sum(not edge.is_manifold for edge in joined.edges)
    tiny=sum(face.calc_area()<1e-10 for face in joined.faces)
    print("R211T_MONOCOQUE",islands,bad_edges,tiny,len(joined.faces),flush=True)
    joined.free()
    evaluated.to_mesh_clear()
    assert islands==1 and bad_edges==0 and tiny==0
