"""Export a static distance mesh from a welded R211A or R211T car."""
import argparse
import json
from itertools import chain
import math
from pathlib import Path
import re
import struct
import sys

import bpy
from mathutils import Vector


EXTERIOR_PREFIXES = (
    "Closed_End_",
    "Welded_Outer_Shell", "Crowned_Roof", "Roof_Longitudinal_Seam", "Flush_Roof_Panel",
    "Underbody_Sill", "Stainless_Pillar", "Stainless_Below_Aperture",
    "Stainless_Above_Aperture", "End_Pillar", "Sill_Top_Rail", "Brushed_Belt_Seam",
    "Sill_Base", "Cab_Blue_Aft_Wedge", "Cab_Blue_Front_Wedge", "Cab_Yellow_Stripe",
    "Crew_Transom", "Passenger_Transom",
    "Door_Jamb", "Door_Threshold", "Door_Header", "Leaf_Panel", "Leaf_Center_Seal",
    "End_Sill_", "End_Anticlimber_", "Coupler_Front_Head", "Coupler_Rear_Head",
    "Coupler_Front_Shank", "Coupler_Rear_Shank",
)
END_FACE_PREFIXES = (
    "Cab_Rolled_Stainless_Fascia", "Cab_Silver_Perimeter", "Cab_Navy_Mask", "Cab_Storm_Door", "Cab_Storm_Window",
    "Cab_Left_Windscreen", "Cab_Right_Windscreen", "Cab_Route_Recess",
    "Cab_Route_Blue", "Cab_Destination_Housing", "Cab_Headlight_Bezel_", "Cab_LED_",
)
RUNNING_PREFIXES = (
    "Underfloor_CenterSill", "Underfloor_SideSill_", "Underfloor_AuxiliaryInverter",
    "Underfloor_BatteryChest", "Underfloor_ControlBox", "Underfloor_AirDryer",
    "Underfloor_LineBreaker", "Underfloor_TractionInverter", "Underfloor_CompressorCover",
)
PITCH = 18.4404
GANGWAY_MESHES = ("_Open_Steel_End", "_Five_Outer_Folds", "_Molded_Through_Liner", "_Continuous_Tread_Half")
EXCLUDE_RUNNING_ENDINGS = ("_Cover", "_Latch", "_Hanger", "_Grille", "Louvre")
SIDE_GASKETS = ("Passenger_Gasket", "Crew_Gasket", "Leaf_Window_Seal")
WHEEL_NAME = re.compile(r"Truck_(Front|Rear)_Axle[12]_(Left|Right)_Wheel(\.\d+)?$")
DRAW_MATERIALS = {
    "R211T_Brushed_Stainless":"Stainless",
    "Threshold_Stainless": "Stainless", "Door_Guide": "Sill_Steel",
    "Door_Pin": "Sill_Steel", "Side_Sign_Frame": "Window_Seal", "Stainless_Belt": "Sill_Steel",
    "Roof_Seam": "Stainless", "Roof_Panel": "Roof_Steel",
    "Dark Cast Steel": "Truck Frame Paint", "Underframe Graphite": "Truck Frame Paint",
    "End_Rubber": "Window_Seal", "Cab_Display_Housing": "Window_Seal",
    "Cab_Text_LED": "Cab_White_LED", "Service_Blue": "Cab_Deep_Blue",
}


def source_name(name):
    return re.sub(r"\.\d{3,}$", "", name)


def bounds(points):
    samples = list(points)
    return tuple((min(p[i] for p in samples), max(p[i] for p in samples)) for i in range(3))


def base_points(obj):
    frame = obj.matrix_world
    return [frame @ v.co for v in obj.data.vertices]


def add_color(name, color, roughness, metallic=0.0):
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1)
    if material.node_tree is None:
        material.use_nodes = True
    node = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (*color, 1)
    node.inputs["Roughness"].default_value = roughness
    node.inputs["Metallic"].default_value = metallic
    return material


class Exterior:
    def __init__(self):
        self.verts = []
        self.faces = []
        self.face_materials = []
        self.smooth = []
        self.smoked_glass = add_color("LOD_Opaque_Glazing", (.054,.078,.103), .27, .16)

    def mesh(self, vertices, faces, material, smooth=False):
        faces = [tuple(face) for face in faces]
        if not faces:
            return
        used = sorted(set(chain.from_iterable(faces)))
        remap = {index:len(self.verts)+i for i,index in enumerate(used)}
        self.verts.extend(vertices[i] for i in used)
        self.faces.extend(tuple(remap[i] for i in face) for face in faces)
        self.face_materials.extend([material] * len(faces))
        self.smooth.extend([smooth] * len(faces))

    def native(self, part, outward=None):
        pts = base_points(part)
        face_groups = {}
        for face in part.data.polygons:
            if outward is not None and face.normal.y * outward < .10:
                continue
            material = part.data.materials[face.material_index]
            if material.diffuse_color[3] < .999:
                material = self.smoked_glass
            else:
                material = bpy.data.materials.get(DRAW_MATERIALS.get(material.name,material.name)) or material
                if material.node_tree and any(node.type=="TEX_IMAGE" for node in material.node_tree.nodes):
                    color = tuple(material.diffuse_color[:3])
                    principled = next(n for n in material.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
                    material = add_color("LOD_"+material.name,color,principled.inputs["Roughness"].default_value)
            face_groups.setdefault((material,face.use_smooth), []).append(face.vertices[:])
        for (mat, smooth), faces in face_groups.items():
            self.mesh(pts,faces,mat,smooth)

    def make_object(self, kind):
        data = bpy.data.meshes.new("R211T_" + kind + "_Far")
        data.from_pydata(self.verts,[],self.faces)
        data.update()
        order = list(dict.fromkeys(self.face_materials))
        for mat in order:
            data.materials.append(mat)
        indexes = {mat:i for i,mat in enumerate(order)}
        for poly, mat, smooth in zip(data.polygons,self.face_materials,self.smooth):
            poly.material_index = indexes[mat]
            poly.use_smooth = smooth
        obj = bpy.data.objects.new(data.name,data)
        bpy.context.collection.objects.link(obj)
        return obj


def octagon(y, z, width, height, bevel):
    a = width*.5
    b = height*.5
    return [(y-a+bevel,z-b), (y+a-bevel,z-b), (y+a,z-b+bevel), (y+a,z+b-bevel),
            (y+a-bevel,z+b), (y-a+bevel,z+b), (y-a,z+b-bevel), (y-a,z-b+bevel)]


def side_window(pack, part, rubber):
    (x0,x1),(y0,y1),(z0,z1) = bounds(base_points(part))
    side = 1 if x0>0 else -1
    x = x1 if side>0 else x0
    y,z = (y0+y1)*.5,(z0+z1)*.5
    width,height = y1-y0,z1-z0
    trim = .038
    outer = octagon(y,z,width,height,.061)
    inner = octagon(y,z,width-2*trim,height-2*trim,.036)
    points = [(x,y,z) for y,z in outer + inner]
    faces = [(i,(i+1)%8,8+(i+1)%8,8+i) for i in range(8)]
    pack.mesh(points,(f if side>0 else f[::-1] for f in faces),rubber)
    # The opaque rectangle behind the octagonal frame also closes its corner gaps.
    cover = [(x-side*.014,y1,z0),(x-side*.014,y1,z1),
             (x-side*.014,y0,z1),(x-side*.014,y0,z0)]
    depth_face = (0,1,2,3) if side>0 else (3,2,1,0)
    pack.mesh(cover,[depth_face],pack.smoked_glass)


def wheel(pack, part, steel, center):
    (x0,x1),(y0,y1),(z0,z1) = bounds(base_points(part))
    y,z = (y0+y1)*.5,(z0+z1)*.5
    radius = (z1-z0)*.5
    n = 16
    pts = [(x,y+radius*math.cos(math.tau*i/n),z+radius*math.sin(math.tau*i/n))
           for x in (x0,x1) for i in range(n)]
    pack.mesh(pts,[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],steel,True)
    pack.mesh(pts,[tuple(reversed(range(n))),tuple(range(n,2*n))],center)


def strip_box(pack, extents, material):
    (xa,xb),(ya,yb),(za,zb) = extents
    pts = [(xa,ya,za),(xb,ya,za),(xb,yb,za),(xa,yb,za),
           (xa,ya,zb),(xb,ya,zb),(xb,yb,zb),(xa,yb,zb)]
    pack.mesh(pts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],material)


def build_lod(kind):
    if kind not in {"A","B"}:
        raise ValueError(f"Unknown R211T car kind {kind!r}")
    bpy.context.view_layer.update()
    scene_objects = list(bpy.context.scene.objects)
    source = [o for o in scene_objects if o.type=="MESH" and not o.name.endswith("_Far")]
    if len([o for o in scene_objects if o.type=="EMPTY" and "travel_m" in o]) != 16:
        raise ValueError("Expected the complete editable R211T source .blend with sixteen door leaf pivots")
    ends = set()
    seams = {}
    treads = set()
    packs = Exterior()
    seals = bpy.data.materials.get("Window_Sash") or bpy.data.materials["Window_Seal"]
    sill = bpy.data.materials["Sill_Steel"]
    wheel_steel = bpy.data.materials["Wheel Tread Steel"]
    truck = bpy.data.materials["Truck Frame Paint"]
    signals = {}
    wheel_count = 0
    window_count = 0
    for part in source:
        name = source_name(part.name)
        if name=="Closed_End_Passenger_Warning":
            continue
        if name.startswith(SIDE_GASKETS):
            side_window(packs,part,seals)
            window_count += 1
        elif WHEEL_NAME.fullmatch(part.name):
            wheel(packs,part,wheel_steel,truck)
            wheel_count += 1
        elif name.startswith("Door_Status_Segment"):
            ((xa,xb),(ya,yb),(za,zb)) = bounds(base_points(part))
            key = (round((xa+xb)*.5,4),round((ya+yb)*.5,4))
            box = ((xa,xb),(ya,yb),(za,zb))
            span = signals.get(key,box)
            signals[key] = tuple((min(a[0],b[0]),max(a[1],b[1])) for a,b in zip(span,box))
        elif name.startswith("R211T_Gangway_") and name.endswith(GANGWAY_MESHES):
            end = 1 if name.startswith("R211T_Gangway_Pos") else -1
            if name.endswith("_Five_Outer_Folds"):
                points = base_points(part)
                seam = sorted((round(v.x,5),round(v.z,5)) for v in points if abs(v.y-end*PITCH*.5)<1e-5)
                if len(seam)<16 or any(v.y*end>PITCH*.5+1e-5 for v in points):
                    raise ValueError(f"Incomplete or overlong gangway casing {name}")
                seams[end] = seam
            if name.endswith("_Continuous_Tread_Half"):
                if abs(max(v.y*end for v in base_points(part))-PITCH*.5)>1e-5:
                    raise ValueError(f"Open gangway tread does not meet the coupling face: {name}")
                treads.add(end)
            packs.native(part)
        elif name.startswith(END_FACE_PREFIXES) and not name.endswith(("_Latch","_Grab")):
            ends.add(1)
            packs.native(part,1)
        elif (name.startswith(EXTERIOR_PREFIXES)
              or name.endswith("_SideFrame")
              or name.startswith(RUNNING_PREFIXES) and not any(s in name for s in EXCLUDE_RUNNING_ENDINGS)):
            packs.native(part)
    for span in signals.values():
        strip_box(packs,span,sill)

    is_closed = bpy.context.scene.name.startswith("R211A")
    expected_gangways = set() if is_closed else ({-1} if kind=="A" else {-1,1})
    if is_closed:
        expected_ends = {-1} if kind=="A" else {-1,1}
        physical_ends = {int(source_name(part.name).split("_")[2]) for part in source
                         if re.fullmatch(r"Closed_End_-?1_Door", source_name(part.name))}
        if physical_ends != expected_ends:
            raise ValueError(f"Closed storm doors: expected {expected_ends}, got {physical_ends}")
    expected_cab = {1} if kind=="A" else set()
    if ends!=expected_cab or set(seams)!=expected_gangways or treads!=expected_gangways:
        raise ValueError(f"Incorrect R211T end configuration: cab {ends}, casing {set(seams)}, treads {treads}")
    if kind=="B" and not is_closed and seams[-1]!=seams[1]:
        raise ValueError("The two intermediate-car gangway seams do not match")
    if wheel_count!=8 or window_count<24:
        raise ValueError(f"Incomplete exterior: wheels {wheel_count}, window frames {window_count}")
    obj = packs.make_object(kind)
    obj["lod_mode"] = "static_distance"
    obj["car_kind"] = kind
    obj["coupling_pitch_m"] = PITCH
    obj["gangway_type"] = "Closed storm doors" if is_closed else "OG1 hard-shell"
    obj["trucks_centers_m"] = 13.589
    if obj.data.validate(verbose=False):
        raise ValueError("Distance mesh needed repair during Blender mesh validation")
    obj.data.calc_loop_triangles()
    source_bounds = bounds(chain.from_iterable(base_points(part) for part in source))
    lod_bounds = bounds(obj.data.vertices[i].co for i in range(len(obj.data.vertices)))
    delta = max(abs(a-b) for src,lod in zip(source_bounds,lod_bounds) for a,b in zip(src,lod))
    if delta > .003:
        raise ValueError(f"Exterior envelope changed by {delta:.4f} m: source {source_bounds}, LOD {lod_bounds}")
    stats = {
        "kind":kind,
        "gangway_ends":sorted(seams),
        "gangway_ring_vertices":len(seams.get(-1,())),
        "gangway_profile_xz":seams.get(-1,[]),
        "triangles":len(obj.data.loop_triangles),
        "materials":len(obj.data.materials),
        "window_frames":window_count,
        "wheels":wheel_count,
        "bounds_blender":[[round(a,5),round(b,5)] for a,b in lod_bounds],
        "max_envelope_delta_m":round(delta,5),
    }
    return obj, stats


def inspect_glb(path):
    with path.open("rb") as stream:
        magic,version,_ = struct.unpack("<4sII",stream.read(12))
        if (magic,version)!=(b"glTF",2):
            raise ValueError("Export is not a glTF 2.0 GLB")
        length,kind = struct.unpack("<I4s",stream.read(8))
        if kind!=b"JSON":
            raise ValueError("GLB has no opening JSON chunk")
        doc = json.loads(stream.read(length).decode("utf-8"))
    triangles=0
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            if primitive.get("mode",4)!=4:
                raise ValueError("Unexpected GLB primitive mode")
            index = primitive.get("indices",primitive["attributes"]["POSITION"])
            triangles += doc["accessors"][index]["count"]//3
    if len(doc["meshes"])!=1 or any(doc.get(x) for x in ("animations","images","skins")):
        raise ValueError("Static distance export must have one mesh and no animation, images or skin")
    if any(m.get("alphaMode","OPAQUE")!="OPAQUE" for m in doc.get("materials",[])):
        raise ValueError("Distance asset contains transparent glazing")
    return triangles


def export_lod(output, kind, triangle_limit=10_000):
    output = Path(output)
    obj, stats = build_lod(kind)
    if stats["triangles"] > triangle_limit:
        raise ValueError(f"Distance mesh exceeds {triangle_limit} triangles: {stats['triangles']}")
    output.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    result = bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True,
        export_yup=True, export_animations=False, export_cameras=False,
        export_lights=False, export_extras=True, export_materials="EXPORT", export_normals=True,
    )
    if result!={"FINISHED"}:
        raise RuntimeError(f"GLB export failed: {result}")
    exported = inspect_glb(output)
    if exported!=stats["triangles"]:
        raise ValueError(f"GLB triangle count differs from Blender: {exported} vs. {stats['triangles']}")
    stats["output"] = str(output)
    stats["file_bytes"] = output.stat().st_size
    return stats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kind",choices=("A","B"),required=True)
    parser.add_argument("--output",type=Path,required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    print("R211T_LOD_QA",json.dumps(export_lod(args.output,args.kind),sort_keys=True))


if __name__=="__main__":
    main()
