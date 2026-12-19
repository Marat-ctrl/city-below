"""NYCT R142 side, roof and end apertures. XYZ = cross-car, cabward, rail-up."""
import math

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

PITCH = 15.6464
END = 7.635
SIDE = 1.3335
THRESHOLD_X = 1.33985
INNER_X = 1.245
FLOOR = 1.13665
BASE = 1.069
SHOULDER = 3.207
CROWN = 3.622675
HIGH_CEILING = FLOOR + 2.1463
LOW_CEILING = FLOOR + 2.0193
DOOR_WIDTH = 1.3716
DOOR_HEIGHT = 1.905
DOOR_TOP = FLOOR + DOOR_HEIGHT
DOOR_TRAVEL = .699
TRUCK = 5.4864
WHEELBASE = 2.0828
CAB_PARTITION = 6.28

# From side-elevation guide, not dimensioned. B-car has rotational door symmetry.
SAME_SIDE = (-5.37, -.42, 4.55)
DOORS = {"A": {-1: SAME_SIDE, 1: SAME_SIDE},
         "B": {-1: (-4.55, .42, 5.37), 1: SAME_SIDE}}


def windows(kind, flank):
    # Both large lights and the short cab/end light recur on the drawing side.
    shared = [(-2.885,2.489,1.300,.973,False),
              (2.030,2.489,1.300,.973,True),
              (6.654,2.474,.455,1.003,False)]
    if kind == "B" and flank == -1:
        return [(-y,z,w,h,opening) for y,z,w,h,opening in shared]
    return shared


def rounded(cu, cv, width, height, radius, steps=6):
    radii = radius if isinstance(radius,tuple) else (radius,)*4
    outline = []
    for (su,sv,phase),r in zip(((1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)),radii):
        u,v = cu+su*(width*.5-r),cv+sv*(height*.5-r)
        for k in range(steps+1):
            t = math.radians(phase+90*k/steps)
            outline.append((u+r*math.cos(t),v+r*math.sin(t)))
    return outline


def doorway(center, steps):
    return rounded(center,FLOOR+DOOR_HEIGHT*.5,DOOR_WIDTH,DOOR_HEIGHT,
                   (.071,.071,.015,.015),steps)


def contains(point, loop):
    x,y = point
    inside = False
    for (a,b),(c,d) in zip(loop,loop[1:]+loop[:1]):
        if (b>y) != (d>y) and x < a+(c-a)*(y-b)/(d-b):
            inside = not inside
    return inside


class Panels:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.regions = []
        self.cache = {}

    def add(self, positions, zone):
        face = []
        for point in positions:
            key = tuple(round(v,6) for v in point)
            index = self.cache.get(key)
            if index is None:
                index = len(self.vertices)
                self.vertices.append(key)
                self.cache[key] = index
            face.append(index)
        if len(set(face)) == len(face):
            self.faces.append(tuple(face))
            self.regions.append(zone)

    def cut(self, outline, holes, map_pos, zone):
        if not holes and len(outline)==4:
            self.add([map_pos(*p) for p in outline],zone)
            return
        coords, edges = [], []
        for path in [outline,*holes]:
            start = len(coords)
            coords.extend(Vector(p) for p in path)
            edges.extend((start+i,start+(i+1)%len(path)) for i in range(len(path)))
        points,_,tris,*_ = delaunay_2d_cdt(coords,edges,[],0,1e-6)
        for face in tris:
            middle = sum((points[i] for i in face),Vector((0.,0.)))/len(face)
            if contains(middle,outline) and not any(contains(middle,h) for h in holes):
                self.add([map_pos(*points[i]) for i in face],zone)

    def make(self,name,materials,make_outer=False):
        data = bpy.data.meshes.new(name)
        data.from_pydata(self.vertices,[],self.faces)
        data.update()
        for material in materials:
            data.materials.append(material)
        normals = bmesh.new()
        normals.from_mesh(data)
        bmesh.ops.recalc_face_normals(normals,faces=list(normals.faces))
        if make_outer and normals.calc_volume(signed=True)<0:
            bmesh.ops.reverse_faces(normals,faces=list(normals.faces))
        normals.to_mesh(data)
        normals.free()
        part = bpy.data.objects.new(name,data)
        bpy.context.collection.objects.link(part)
        return part


def solidify(part, thickness, offset=-1):
    modifier = part.modifiers.new("Sheet and aperture returns","SOLIDIFY")
    modifier.thickness = thickness
    modifier.offset = offset
    modifier.use_even_offset = True
    modifier.use_rim = True
    return part


def crown(tier):
    # Archived NYCT plate gives the rounded section and maximum height.
    guide = [(0,CROWN),(.25,3.613),(.49,3.582),(.72,3.533),(.916,3.468),
             (1.095,3.374),(1.238,3.280),(SIDE,SHOULDER)]
    if tier == "far":
        guide = guide[::2]+[guide[-1]]
    return [(-x,z) for x,z in reversed(guide[1:])]+guide


def end_holes(is_cab,steps):
    if is_cab:
        return [rounded(-.867,2.564,.563,1.048,.119,steps),
                rounded(.867,2.564,.563,1.048,.119,steps),
                rounded(0,2.586,.473,.919,.104,steps)]
    return [rounded(x,2.568,w,h,.102,steps) for x,w,h in
            ((-.92,.443,.966),(-.216,.267,1.077),(.216,.267,1.077),(.92,.443,.966))]


def cab_y(x,z):
    return END-(.059*(abs(x)/SIDE)**1.45)-.035*max(0,(z-2.95)/.672675)


def skin(kind,tier,steel,bonnet):
    steps = 7 if tier=="near" else 4 if tier=="mid" else 2
    arc = crown(tier)
    weld = Panels()

    def outer_edge(x,y,z):
        if kind == "A" and abs(y-END)<1e-5:
            return (x,cab_y(x,z),z)
        return (x,y,z)

    border = [(-END,BASE),(END,BASE),(END,SHOULDER),(-END,SHOULDER)]
    for flank in (-1,1):
        holes = [doorway(y,steps) for y in DOORS[kind][flank]]
        holes.extend(rounded(y,z,w,h,.091,steps) for y,z,w,h,_ in windows(kind,flank))
        weld.cut(border,holes,lambda y,z:outer_edge(flank*SIDE,y,z),"SideSheet")
    for (x0,z0),(x1,z1) in zip(arc,arc[1:]):
        weld.add([outer_edge(x0,-END,z0),outer_edge(x1,-END,z1),
                  outer_edge(x1,END,z1),outer_edge(x0,END,z0)],"Roof")
    weld.add([outer_edge(-SIDE,-END,BASE),outer_edge(SIDE,-END,BASE),
              outer_edge(SIDE,END,BASE),outer_edge(-SIDE,END,BASE)],"Pan")
    boundary = [(-SIDE,BASE),(SIDE,BASE),*reversed(arc)]
    for end in (-1,1):
        nose = kind=="A" and end>0
        weld.cut(boundary,end_holes(nose,steps),
                 lambda x,z:outer_edge(x,end*END,z),"Bonnet" if nose else "End")
    shell = weld.make("R142_Welded_Stainless_Carbody",[steel,bonnet],make_outer=True)
    uv = shell.data.uv_layers.new(name="UVMap")
    for polygon,zone in zip(shell.data.polygons,weld.regions):
        polygon.use_smooth = zone == "Roof"
        polygon.material_index = int(zone=="Bonnet")
        for i in polygon.loop_indices:
            x,y,z = shell.data.vertices[shell.data.loops[i].vertex_index].co
            if zone=="SideSheet":
                uv.data[i].uv = (y*.37,(z-BASE)/(CROWN-BASE))
            elif zone in ("End","Bonnet"):
                uv.data[i].uv = (x*.47,(z-BASE)/(CROWN-BASE))
            else:
                uv.data[i].uv = (y*.37,(x/SIDE+1)*.50)
    # The exterior is a thin sheet so retracted doors fit in a real void.
    shell["welded_structure"] = True
    return solidify(shell,.0035)


def cabin_liner(kind,wall):
    lining = Panels()
    for flank in (-1,1):
        holes = [doorway(y,6) for y in DOORS[kind][flank]]
        holes.extend(rounded(y,z,w+.016,h+.016,.094,6) for y,z,w,h,_ in windows(kind,flank))
        outline = [(-END+.052,FLOOR-.035),(END-.088,FLOOR-.035),
                   (END-.088,LOW_CEILING+.011),(-END+.052,LOW_CEILING+.011)]
        lining.cut(outline,holes,lambda y,z:(flank*INNER_X,y,z),"Lining")
    # Center the sheet on its modeled interior face; separate glazing and portals keep their own cuts.
    return solidify(lining.make("R142_Continuous_Passenger_Liner",[wall]),.010,0)


def panel(name,outline,holes,map_pos,material,thickness=.013):
    face = Panels()
    face.cut(outline,holes,map_pos,"Panel")
    return solidify(face.make(name,[material]),thickness,0) if thickness else face.make(name,[material])


def ring(name,outer,inner,place,material,depth):
    faces = Panels()
    for i in range(len(outer)):
        j = (i+1)%len(outer)
        faces.add([place(*outer[i]),place(*outer[j]),place(*inner[j]),place(*inner[i])],"Trim")
    return solidify(faces.make(name,[material]),depth,0)


def lens(name,outline,place,material):
    faces = Panels()
    faces.add([place(*p) for p in outline],"Glazing")
    return faces.make(name,[material])


def quad(name,points,material):
    part = lens(name,points,lambda *p:p,material)
    uv = part.data.uv_layers.new(name="UVMap")
    for index,value in enumerate(((0,0),(1,0),(1,1),(0,1))):
        uv.data[index].uv = value
    return part
