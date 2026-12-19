"""R188 game GLB validation, with optional native source aperture rays."""
import argparse
from collections import Counter
import json
from pathlib import Path
import math
import os
import re
import sys

HERE=Path(__file__).parent
TOOLS=Path(os.environ.get("CITY_BELOW_BLEND_TOOLS",HERE.parent))
sys.dont_write_bytecode=True
sys.path.insert(0,str(TOOLS/"r211"))
from qa_r211 import Glb,scale_area

PITCH=15.6464
FLOOR=1.13665
CROWN=3.622675
TRUCK=5.4864
WHEELBASE=2.0828
SLIDE=.699
DOORS=(-5.37,-.42,4.55)
ROLES={"A":"cab","B":"intermediate","C":"c-car"}
PIVOT=re.compile(r"Door_[LR]_0[1-3]_[FR]")
DYNAMIC={"R188 Amber Destination","R188 Flushing Interior LED","R188 Flushing Strip Map"}
FRONT="R188 Flushing Front Indicator"


def native_slots(role,side):
    return DOORS if role=="A" or side==1 else (-4.55,.42,5.37)



def front_display_visibility(glb):
    samples=[(x,y) for x in (-.134,0.,.134) for y in (3.286,3.396,3.515)]
    hits=[(0.,None) for _ in samples]
    for name,offset,primitives,_ in glb.instances():
        if name!="Carbody":
            continue
        for primitive in primitives:
            material=glb.doc["materials"][primitive["material"]]["name"]
            points=glb.read(primitive["attributes"]["POSITION"])
            assert offset==(0.,0.,0.)
            ids=glb.read(primitive["indices"])
            for i,j,k in zip(ids[::3],ids[1::3],ids[2::3]):
                a,b,c=points[i],points[j],points[k]
                if min(a[2],b[2],c[2])>-7.60 or max(a[1],b[1],c[1])<3.286:
                    continue
                ux,uy=b[0]-a[0],b[1]-a[1]
                vx,vy=c[0]-a[0],c[1]-a[1]
                det=ux*vy-uy*vx
                if abs(det)<1e-12:
                    continue
                for index,(x,y) in enumerate(samples):
                    dx,dy=x-a[0],y-a[1]
                    u=(dx*vy-dy*vx)/det
                    v=(ux*dy-uy*dx)/det
                    if min(u,v,1-u-v)<-1e-6:
                        continue
                    z=a[2]+u*(b[2]-a[2])+v*(c[2]-a[2])
                    if z<hits[index][0]:
                        hits[index]=(z,material)
    assert all(material==FRONT for _,material in hits),list(zip(samples,hits))

def gltf_qa(path,role,tier):
    glb=Glb(path)
    doc=glb.doc
    nodes={n["name"]:n for n in doc["nodes"]}
    mats={m["name"]:m for m in doc["materials"]}
    extras=doc["scenes"][doc.get("scene",0)]["extras"]
    assert extras["r188_model_role"]==role
    for key,value in (("r188_coupling_pitch_m",PITCH),("r188_rail_to_floor_m",FLOOR),
                      ("r188_rail_to_crown_m",CROWN),("r188_truck_half_centres_m",TRUCK),
                      ("r188_fixed_axle_spacing_m",WHEELBASE),("r188_door_travel_m",SLIDE)):
        assert abs(float(extras[key])-value)<1e-6,(path,key,extras[key],value)
    assert "Carbody" in nodes and "Truck_Front" in nodes and "Truck_Rear" in nodes
    assert abs(nodes["Truck_Front"]["translation"][2]+TRUCK)<.00001
    assert abs(nodes["Truck_Rear"]["translation"][2]-TRUCK)<.00001
    assert (FRONT in mats)==(role=="A")
    if role=="A":
        front_display_visibility(glb)
    assert all("bufferView" in image and "uri" not in image for image in doc.get("images",[]))
    pivot=[n for n in nodes if PIVOT.fullmatch(n)]
    assert len(pivot)==(12 if tier=="near" else 0),pivot
    if tier!="far":
        assert {"Glazing","Serial_Plates","Door_Status"}<=nodes.keys()
        credited=DYNAMIC if tier=="near" else DYNAMIC-{"R188 Flushing Strip Map"}
        assert credited<=mats.keys(),sorted(credited-mats.keys())
        for name in credited | {"R188 Serial Plate"} | ({FRONT} if role=="A" else set()):
            assert "baseColorTexture" in mats[name]["pbrMetallicRoughness"],name
    else:
        assert not {"Serial_Plates","Door_Status"} & nodes.keys()
    if tier=="near":
        for side,letter in ((-1,"L"),(1,"R")):
            for i,expected in enumerate([-a for a in reversed(native_slots(role,side))],1):
                leaf=[nodes[f"Door_{letter}_{i:02d}_{t}"] for t in ("F","R")]
                mean=.5*sum(o["translation"][2] for o in leaf)
                assert abs(mean-expected)<1e-5,(path,letter,i,mean,expected)
                for direction,node in zip((-1,1),leaf):
                    assert node["extras"]["godot_z_sign"]==direction and len(node["children"])==1
                    assert abs(node["extras"]["travel_m"]-SLIDE)<1e-6
    count=0
    z_min,z_max,y_min,y_max=0.0,0.0,0.0,0.0
    bad=Counter()
    for name,offset,primitives,_ in glb.instances():
        for primitive in primitives:
            pos=glb.read(primitive["attributes"]["POSITION"])
            normal=glb.read(primitive["attributes"]["NORMAL"])
            assert len(normal)==len(pos)
            assert all(math.isfinite(v) for row in pos for v in row),(path,name)
            ids=glb.read(primitive["indices"])
            count+=len(ids)//3
            if len(pos)>2:
                z_min=min(z_min,min(v[2] for v in pos)+offset[2])
                z_max=max(z_max,max(v[2] for v in pos)+offset[2])
                y_min=min(y_min,min(v[1] for v in pos)+offset[1])
                y_max=max(y_max,max(v[1] for v in pos)+offset[1])
            for i,j,k in zip(ids[::3],ids[1::3],ids[2::3]):
                if scale_area(pos[i],pos[j],pos[k])<1e-20:
                    bad[(name,doc["materials"][primitive["material"]]["name"])]+=1
    assert not bad,bad
    assert abs(y_max-CROWN)<.012 and -.055<y_min<.001 and abs(z_min+PITCH*.5)<.055         and abs(z_max-PITCH*.5)<.055,(path,y_min,y_max,z_min,z_max)
    return count


def native_qa(path,role):
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.open_mainfile(filepath=str(path),load_ui=False)
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    static,moving=[],[]
    for part in bpy.context.scene.objects:
        assert part.type!="FONT",part.name
        if part.type!="MESH":
            continue
        ev=part.evaluated_get(graph)
        geom=ev.to_mesh()
        geom.calc_loop_triangles()
        verts=[ev.matrix_world@v.co for v in geom.vertices]
        tris=[tuple(t.vertices) for t in geom.loop_triangles]
        if part.parent and "travel_m" in part.parent:
            moving.append((verts,tris,-int(part.parent["godot_z_sign"]),part.name))
        else:
            static.append((verts,tris,0,part.name))
        ev.to_mesh_clear()
    assert moving
    for mat in bpy.data.materials:
        if mat.name in ({"R188 Serial Plate",FRONT}|DYNAMIC):
            shader=mat.node_tree.nodes["Principled BSDF"]
            assert shader.inputs["Base Color"].links[0].from_node.image.packed_file

    def tree(parts,fraction=0.0):
        vertices,faces,names=[],[],[]
        for vs,fs,hand,name in parts:
            off=len(vertices)
            shift=Vector((0,hand*SLIDE*fraction,0))
            vertices.extend(v+shift for v in vs)
            faces.extend(tuple(off+k for k in f) for f in fs)
            names.extend([name]*len(fs))
        return BVHTree.FromPolygons(vertices,faces,all_triangles=True),names

    hull,hull_names=tree(static)
    closed,_=tree(moving)
    half,_=tree(moving,.50)
    opened,opened_names=tree(moving,1.0)
    failures=[]
    counts=Counter()
    for side in (-1,1):
        ray=Vector((-side,0,0))
        for centre in native_slots(role,side):
            for d in (-.629,-.315,0,.315,.629):
                for h in (.061,.19,.53,.88,1.43,1.78,1.837):
                    point=Vector((side*1.52,centre+d,FLOOR+h))
                    obstacle=hull.ray_cast(point,ray,.69)
                    leaf=opened.ray_cast(point,ray,.69)
                    counts["open"]+=1
                    if obstacle[0] is not None:
                        failures.append(("static clear aperture",side,centre,d,h,hull_names[obstacle[2]]))
                    if leaf[0] is not None:
                        failures.append(("open leaf remains",side,centre,d,h,opened_names[leaf[2]]))
            for d in (-.631,-.303,.303,.631):
                for h in (.17,.58,1.48,1.79):
                    point=Vector((side*1.52,centre+d,FLOOR+h))
                    counts["closed"]+=1
                    if closed.ray_cast(point,ray,.7)[0] is None:
                        failures.append(("hole in closed leaf",side,centre,d,h))
            for d in (-.61,-.48,-.22,.22,.48,.61):
                point=Vector((side*1.52,centre+d,FLOOR+.38))
                counts["half"]+=1
                if (half.ray_cast(point,ray,.7)[0] is not None)!=(abs(d)>.38):
                    failures.append(("half slide",side,centre,d))
            for d in (-1.20,-.94,.94,1.20):
                for h in (.23,.66,1.12,1.57):
                    point=Vector((side*.62,centre+d,FLOOR+h))
                    lining=hull.ray_cast(point,-ray,.92)
                    leaf=opened.ray_cast(point,-ray,.92)
                    counts["pocket"]+=1
                    if leaf[0] is not None and (lining[0] is None or leaf[3]+.002<lining[3]):
                        failures.append(("leaf visible in open pocket",side,centre,d,h,opened_names[leaf[2]]))
    assert not failures,(len(failures),failures[:25])
    assert counts=={"open":210,"closed":96,"half":36,"pocket":96},counts
    return dict(counts)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets",type=Path)
    parser.add_argument("--source",type=Path)
    options=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else sys.argv[1:])
    for role,stem in ROLES.items():
        name="r188-"+stem
        row={tier:gltf_qa(options.assets/(name+suffix+".glb"),role,tier)
             for tier,suffix in (("near",""),("mid","-mid"),("far","-lod"))}
        assert row["near"]<108000 and row["mid"]<43000 and row["far"]<12500 and row["near"]>row["mid"]*1.6             and row["mid"]>row["far"]*1.8,row
        if options.source:
            row["native_door_rays"]=native_qa(options.source/(name+".blend"),role)
        print(name,json.dumps(row,sort_keys=True),flush=True)
    for serial in range(7811,7822):
        pic=options.assets/f"r188-number-{serial}.png"
        assert pic.read_bytes()[:8]==b"\x89PNG\r\n\x1a\n"


if __name__=="__main__":
    main()
