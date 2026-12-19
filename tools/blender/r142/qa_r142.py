"""Asset gates for the six R142 GLBs; add --native for Blender source rays."""
import argparse
from collections import Counter
import json
import re
from pathlib import Path
import sys

HERE = Path(__file__).parent
sys.path.insert(0,str(HERE.parent/"r211"))
from qa_r211 import Glb, scale_area

PITCH = 15.6464
FLOOR = 1.13665
CROWN = 3.622675
TRUCK = 5.4864
TRAVEL = .699
CENTERS = {"A": {"L": (-4.55,.42,5.37), "R": (-4.55,.42,5.37)},
           "B": {"L": (-5.37,-.42,4.55), "R": (-4.55,.42,5.37)}}


def check_glb(path,kind,tier):
    glb = Glb(path)
    doc = glb.doc
    nodes = {n["name"]:n for n in doc["nodes"]}
    scene = doc["scenes"][doc.get("scene",0)]
    extra = scene["extras"]
    assert abs(extra["rail_to_floor_m"]-FLOOR)<1e-5
    assert abs(extra["coupling_pitch_m"]-PITCH)<1e-5
    names = [name for name in nodes if re.fullmatch(r"Door_[LR]_0[1-3]_[FR]",name)]
    assert len(names)==(12 if tier=="near" else 0),names
    assert abs(nodes["Truck_Front"]["translation"][2]+TRUCK)<1e-5
    assert abs(nodes["Truck_Rear"]["translation"][2]-TRUCK)<1e-5
    if tier!="far":
        assert "Glazing" in nodes and "Serial_Plates" in nodes
        materials = {m["name"]:m for m in doc["materials"]}
        for key in ("baseColorTexture","metallicRoughnessTexture"):
            assert key in materials["R142 Brushed Stainless"]["pbrMetallicRoughness"]
        assert "baseColorTexture" in materials["R142 Serial Plate"]["pbrMetallicRoughness"]
        assert "baseColorTexture" in materials["R142 Graphite Speckled Vinyl"]["pbrMetallicRoughness"]
        assert not materials["R142 Amber Destination Panel"].get("doubleSided",False)
    else:
        assert "Serial_Plates" not in nodes
    if tier=="near":
        for side in ("L","R"):
            for i,center in enumerate(CENTERS[kind][side],1):
                leaf = [nodes[f"Door_{side}_{i:02d}_{t}"] for t in ("F","R")]
                assert abs((leaf[0]["translation"][2]+leaf[1]["translation"][2])*.5-center)<1e-4
                for direction,node in zip((-1,1),leaf):
                    assert node["extras"]["godot_z_sign"]==direction and len(node["children"])==1
                    assert abs(node["extras"]["travel_m"]-TRAVEL)<1e-5
    degenerate = Counter()
    triangles = 0
    z_min,z_max,y_max = 0.0,0.0,0.0
    for name,offset,primitives,_ in glb.instances():
        for primitive in primitives:
            pos = glb.read(primitive["attributes"]["POSITION"])
            ids = glb.read(primitive["indices"])
            triangles += len(ids)//3
            if len(pos)>2:
                z_min = min(z_min,min(v[2] for v in pos)+offset[2])
                z_max = max(z_max,max(v[2] for v in pos)+offset[2])
                y_max = max(y_max,max(v[1] for v in pos)+offset[1])
            for i,j,k in zip(ids[::3],ids[1::3],ids[2::3]):
                if scale_area(pos[i],pos[j],pos[k])<1e-20:
                    degenerate[(name,doc["materials"][primitive["material"]]["name"])]+=1
    assert not degenerate,degenerate
    assert abs(y_max-CROWN)<.004 and -.12 < z_min+PITCH*.5 < .12 and -.12 < z_max-PITCH*.5 < .12,(y_max,z_min,z_max)
    return triangles


def check_native(path,kind):
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.open_mainfile(filepath=str(path),load_ui=False)
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    static_meshes, moving_meshes = [],[]
    for part in bpy.context.scene.objects:
        assert part.type != "FONT"
        if part.type != "MESH":
            continue
        evaluated = part.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        vertices = [evaluated.matrix_world @ q.co for q in mesh.vertices]
        faces = [tuple(tri.vertices) for tri in mesh.loop_triangles]
        if part.parent and "travel_m" in part.parent:
            moving_meshes.append((vertices,faces,-int(part.parent["godot_z_sign"]),part.name))
        else:
            static_meshes.append((vertices,faces,0,part.name))
        evaluated.to_mesh_clear()

    def tree(parts,fraction=0.0):
        vert,tris,names = [],[],[]
        for vertices,faces,direction,name in parts:
            o = len(vert)
            shift = Vector((0,direction*TRAVEL*fraction,0))
            vert.extend(v+shift for v in vertices)
            tris.extend(tuple(o+k for k in f) for f in faces)
            names.extend([name]*len(faces))
        return BVHTree.FromPolygons(vert,tris,all_triangles=True),names

    body,body_names = tree(static_meshes)
    closed,closed_names = tree(moving_meshes)
    half,_ = tree(moving_meshes,.5)
    opened,door_names = tree(moving_meshes,1.0)
    failures = []
    counts = Counter()
    for side,sign in (("L",-1),("R",1)):
        direction = Vector((-sign,0,0))
        for i,center_godot_z in enumerate(CENTERS[kind][side],1):
            center = -center_godot_z
            for dy in (-.632,-.298,0,.298,.632):
                for h in (.06,.19,.53,.88,1.43,1.78,1.848):
                    point = Vector((sign*1.52,center+dy,FLOOR+h))
                    obstacle = body.ray_cast(point,direction,.70)
                    leaf = opened.ray_cast(point,direction,.70)
                    counts["open"] += 1
                    if obstacle[0] is not None:
                        failures.append(("static clear aperture",side,i,dy,h,body_names[obstacle[2]]))
                    if leaf[0] is not None:
                        failures.append(("open leaf remains",side,i,dy,h,door_names[leaf[2]]))
            for dy in (-.63,-.31,.31,.63):
                for h in (.17,.58,1.48,1.79):
                    point = Vector((sign*1.52,center+dy,FLOOR+h))
                    counts["closed"] += 1
                    if closed.ray_cast(point,direction,.7)[0] is None:
                        failures.append(("hole in closed leaf",side,i,dy,h))
            for dy in (-.61,-.48,-.22,.22,.48,.61):
                point = Vector((sign*1.52,center+dy,FLOOR+.38))
                counts["half"] += 1
                if (half.ray_cast(point,direction,.7)[0] is not None) != (abs(dy)>.38):
                    failures.append(("half slide",side,i,dy))
            for dy in (-1.20,-.94,.94,1.20):
                for h in (.23,.66,1.12,1.57):
                    point = Vector((sign*.60,center+dy,FLOOR+h))
                    liner = body.ray_cast(point,-direction,.94)
                    leaf = opened.ray_cast(point,-direction,.94)
                    counts["pocket"] += 1
                    if leaf[0] is not None and (liner[0] is None or leaf[3]+.002<liner[3]):
                        failures.append(("door visible in open pocket",side,i,dy,h,door_names[leaf[2]]))
    assert not failures,(len(failures),failures[:25])
    return dict(counts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets",type=Path)
    parser.add_argument("--native",type=Path)
    opts = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else sys.argv[1:])
    for kind,stem in (("A","r142-cab"),("B","r142-intermediate")):
        result = {tier:check_glb(opts.assets/(stem+suffix+".glb"),kind,tier) for tier,suffix in
                  (("near",""),("mid","-mid"),("far","-lod"))}
        assert result["near"] > result["mid"]*1.55 > result["far"]*2,result
        if opts.native:
            result["door_samples"] = check_native(opts.native/(stem+".blend"),kind)
        print(stem,json.dumps(result,sort_keys=True),flush=True)


if __name__=="__main__":
    main()
