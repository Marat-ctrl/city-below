"""One welded, manifold R160 shell with apertures and their thickness returns."""
import math

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt


PITCH = 18.352
ANTICLIMBER = 9.17575
END = 9.020
SKIN = 1.48945
THRESHOLD = 1.524
FLOOR = 1.1557
BOTTOM = 1.078
IN_BOTTOM = 1.113
SHOULDER = 3.170
ROOF = 3.665
DOOR_WIDTH = 1.270
DOOR_HEIGHT = 1.905
DOOR_Z = FLOOR + DOOR_HEIGHT * .5
CREW_PARTITION = 7.22
DOOR_TRAVEL = .648
TRUCK = 6.7945
AXLE = 2.0828
RADIUS = .4318

# Scaled from the original NYCT side drawing. The drawing does not dimension these centers.
DOORS = {"A": (6.00,1.70,-2.59,-6.88), "B": (6.74,2.25,-2.25,-6.74)}
ROOF_HALF = [(0,ROOF),(.29,3.657),(.57,3.633),(.82,3.594),
             (1.055,3.532),(1.24,3.444),(1.379,3.344),(1.45,3.264),(SKIN,SHOULDER)]


def rounded(cx, cy, width, height, radius, steps=4):
    loop=[]
    for sx,sy,angle in ((1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)):
        for t in range(steps+1):
            a=math.radians(angle+90*t/steps)
            loop.append((cx+sx*(width/2-radius)+radius*math.cos(a),
                         cy+sy*(height/2-radius)+radius*math.sin(a)))
    return loop


def inside(p, polygon):
    x,y=p
    hit=False
    for (a,b),(c,d) in zip(polygon,polygon[1:]+polygon[:1]):
        if (b>y)!=(d>y) and x<a+(c-a)*(y-b)/(d-b):
            hit=not hit
    return hit


def triangles(outer,holes=()):
    coords=[]
    edges=[]
    for ring in [outer,*holes]:
        i=len(coords)
        coords.extend(Vector(v) for v in ring)
        edges.extend((i+j,i+(j+1)%len(ring)) for j in range(len(ring)))
    pts,_,faces,*_=delaunay_2d_cdt(coords,edges,[],0,1e-6)
    for face in faces:
        trail=[tuple(pts[i]) for i in face]
        center=tuple(sum(v[i] for v in trail)/len(trail) for i in range(2))
        if inside(center,outer) and not any(inside(center,cut) for cut in holes):
            yield trail


def side_windows(kind, steps=4):
    centers=DOORS[kind]
    data=[("Saloon", rounded((a+b)*.5,2.527,1.245,.782,.116,steps))
          for a,b in zip(centers,centers[1:])]
    if kind=="A":
        data.append(("Crew",rounded(7.800,2.529,.535,.917,.076,steps)))
    return data


def side_holes(kind,steps=4):
    return [rounded(y,DOOR_Z,DOOR_WIDTH,DOOR_HEIGHT,.079,steps) for y in DOORS[kind]] + [
        p for _,p in side_windows(kind,steps)]


def end_holes(has_cab,steps=4):
    # Cab end has one driver's windshield and the storm-door window, no right window.
    if has_cab:
        return [
            rounded(.837,2.585,.832,1.149,.104,steps),
            rounded(0,2.518,.510,.904,.093,steps),
        ]
    return [rounded(x,2.525,.265,.895,.074,steps) for x in (-.964,-.233,.233,.964)]


def roofline(inner):
    outer=[(-x,z) for x,z in reversed(ROOF_HALF[1:])]+ROOF_HALF
    if not inner:
        return outer
    return [(x*(SKIN-.062)/SKIN,z-.042 if z>SHOULDER else z)
            for x,z in outer]


def section(inner):
    half=SKIN-.062 if inner else SKIN
    low=IN_BOTTOM if inner else BOTTOM
    return [(-half,low),(half,low)]+list(reversed(roofline(inner)))


class Shell:
    def __init__(self):
        self.vertices=[]
        self.faces=[]
        self.styles=[]
        self.index={}

    def face(self,points,material):
        face=[]
        for point in points:
            key=tuple(round(float(x),6) for x in Vector(point))
            if key not in self.index:
                self.index[key]=len(self.vertices)
                self.vertices.append(key)
            face.append(self.index[key])
        self.faces.append(face)
        self.styles.append(material)

    def sheet(self,outline,holes,mapper,material):
        for tri in triangles(outline,holes):
            self.face([mapper(*p) for p in tri],material)

    def join(self,first,last,material):
        for i in range(len(first)):
            j=(i+1)%len(first)
            self.face([first[i],first[j],last[j],last[i]],material)

    def finish(self,materials):
        name="R160_Welded_Carbody"
        sheet=bpy.data.meshes.new(name)
        sheet.from_pydata(self.vertices,[],self.faces)
        for key in ("side","roof","sill","inner","end","reveal"):
            sheet.materials.append(materials[key])
        indices={key:i for i,key in enumerate(("side","roof","sill","inner","end","reveal"))}
        for polygon,style in zip(sheet.polygons,self.styles):
            polygon.material_index=indices[style]
            polygon.use_smooth=style=="roof"
        bm=bmesh.new()
        bm.from_mesh(sheet)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        problems=sum(not e.is_manifold for e in bm.edges)
        if problems:
            bad=[tuple(tuple(round(float(i),6) for i in v.co) for v in e.verts)
                 for e in bm.edges if not e.is_manifold]
            raise ValueError(f"Shell has {problems} nonmanifold edges: {bad[:8]}")
        visited=set()
        todo=[next(iter(bm.verts))]
        while todo:
            v=todo.pop()
            if v in visited:
                continue
            visited.add(v)
            todo.extend(e.other_vert(v) for e in v.link_edges)
        assert len(visited)==len(bm.verts),"Shell primary geometry is not one connected metal volume"
        assert not any(face.calc_area()<1e-10 for face in bm.faces),"Degenerate shell face"
        bm.to_mesh(sheet)
        bm.free()
        sheet.update()
        uv=sheet.uv_layers.new(name="BrushedStainlessUV")
        for polygon in sheet.polygons:
            for i in polygon.loop_indices:
                p=sheet.vertices[sheet.loops[i].vertex_index].co
                along=p.x if abs(polygon.normal.y)>.65 else p.y
                uv.data[i].uv=(along/3.37,p.z/3.10)
        obj=bpy.data.objects.new(name,sheet)
        bpy.context.collection.objects.link(obj)
        obj["welded_structure"]=True
        obj["aperture_side_width_m"]=DOOR_WIDTH
        obj["aperture_side_height_m"]=DOOR_HEIGHT
        return obj


def build_shell(kind,materials,steps=4):
    assert kind in DOORS
    shape=Shell()
    apertures=side_holes(kind,steps)
    for side in (-1,1):
        for inner in (False,True):
            x=side*(SKIN-.062 if inner else SKIN)
            y=END-.047 if inner else END
            low=IN_BOTTOM if inner else BOTTOM
            boundary=[(-y,low),(y,low),(y,SHOULDER),(-y,SHOULDER)]
            shape.sheet(boundary,apertures,lambda a,b:(x,a,b),"inner" if inner else "side")
        for aperture in apertures:
            shape.join([(side*SKIN,y,z) for y,z in aperture],
                       [(side*(SKIN-.062),y,z) for y,z in aperture],"reveal")

    for inner in (False,True):
        y=END-.047 if inner else END
        wing=SKIN-.062 if inner else SKIN
        low=IN_BOTTOM if inner else BOTTOM
        roof=roofline(inner)
        shape.face([(-wing,-y,low),(wing,-y,low),(wing,y,low),(-wing,y,low)],
                   "inner" if inner else "sill")
        for (x,z),(q,w) in zip(roof,roof[1:]):
            shape.face([(x,-y,z),(q,-y,w),(q,y,w),(x,y,z)],
                       "inner" if inner else "roof")

    for side in (-1,1):
        has_cab=kind=="A" and side>0
        windows=end_holes(has_cab,steps)
        for inner in (False,True):
            y=side*(END-.047 if inner else END)
            shape.sheet(section(inner),windows,lambda x,z:(x,y,z),"inner" if inner else "end")
        for aperture in windows:
            shape.join([(x,side*END,z) for x,z in aperture],
                       [(x,side*(END-.047),z) for x,z in aperture],"reveal")
    return shape.finish(materials)
