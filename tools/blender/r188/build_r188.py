"""Produce editable R188 source and three GLB tiers for Kawasaki A/B/C roles."""
import argparse
from pathlib import Path
import os
import sys

import bmesh
import bpy

HERE=Path(__file__).parent
TOOLS=Path(os.environ.get("CITY_BELOW_BLEND_TOOLS",HERE.parent))
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(TOOLS/"r142"),str(TOOLS/"r211")]

from r211_export import pack_meshes,route_material_uvs,slide_pivot
import r188_art as art
import r188_body as body
import r188_interior as inside
import r188_running as running

ROLES = {"A":"cab","B":"intermediate","C":"c-car"}
FORMATION = ("A","C","B","B","A","A","B","B","B","C","A")
PHYSICAL_REVERSED_CABS = (4,10)


def model(role,tier):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene
    s.name=f"Kawasaki R188 {role} {tier}"
    s.unit_settings.system="METRIC"
    s.unit_settings.scale_length=1
    s["rail_asset"]="R188"
    s["r188_model_role"]=role
    s["r188_coupling_pitch_m"]=body.PITCH
    s["r188_rail_to_floor_m"]=body.FLOOR
    s["r188_rail_to_crown_m"]=body.CROWN
    s["r188_half_body_width_m"]=body.SIDE
    s["r188_threshold_half_width_m"]=body.SILL
    s["r188_truck_half_centres_m"]=body.TRUCK
    s["r188_fixed_axle_spacing_m"]=body.WHEELBASE
    s["r188_door_clear_width_m"]=body.DOOR_WIDTH
    s["r188_door_clear_height_m"]=body.DOOR_HEIGHT
    s["r188_door_travel_m"]=body.SLIDE
    s["r188_left_slots_godot_z"]=[-i for i in reversed(body.DOORS[role][-1])]
    s["r188_right_slots_godot_z"]=[-i for i in reversed(body.DOORS[role][1])]
    s["r188_reconstruction"]="Kawasaki R188 source silhouette and door layout; modeled detail"
    s["formation_reference"]="A1–C–B–B–A2 | A2–B–B–B–C–A1, 7811–7821; one cab body, each C intermediate"
    p=art.material_set(role,tier)
    shell=body.shell(role,tier,p)
    body.side_frames(role,tier,p)
    body.doors(role,tier,p)
    body.ends(role,tier,p)
    inside.build(role,tier,p)
    art.markings(role,tier,p)
    running.build(role,tier,p)
    if tier=="near":
        s.view_settings.view_transform="AgX"
        s.render.fps=30
    return shell,list(s.objects)


def shell_audit(shell):
    depsgraph=bpy.context.evaluated_depsgraph_get()
    source=shell.evaluated_get(depsgraph)
    geom=source.to_mesh()
    bm=bmesh.new()
    bm.from_mesh(geom)
    # A thin connected sheet joined at all roof/end seams, with solid rims.
    edges=sum(not e.is_manifold or not e.is_contiguous for e in bm.edges)
    zero=sum(f.calc_area()<1e-10 for f in bm.faces)
    unvisited=set(bm.verts)
    islands=0
    while unvisited:
        stack=[unvisited.pop()]
        islands+=1
        while stack:
            v=stack.pop()
            for e in v.link_edges:
                other=e.other_vert(v)
                if other in unvisited:
                    unvisited.remove(other)
                    stack.append(other)
    count=len(bm.faces)
    bm.free()
    source.to_mesh_clear()
    assert (islands,edges,zero)==(1,0,0),(islands,edges,zero)
    return count


def export(path,parts):
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    groups={key:[] for key in ("Carbody","Glazing","Door_Status","Serial_Plates","Front","Rear")}
    leaf_parts={part:[] for part in parts if part.type=="EMPTY" and "travel_m" in part}
    for obj in parts:
        if obj.type!="MESH":
            continue
        pivot=slide_pivot(obj)
        if pivot:
            leaf_parts[pivot].append(obj)
        elif obj.name.startswith("Truck_Front_"):
            groups["Front"].append(obj)
        elif obj.name.startswith("Truck_Rear_"):
            groups["Rear"].append(obj)
        elif obj.name.startswith("Car_Number"):
            groups["Serial_Plates"].append(obj)
        elif obj.name.startswith("Door_Status_Segment"):
            groups["Door_Status"].append(obj)
        elif obj.data.materials and all(m.diffuse_color[3]<.99 for m in obj.data.materials):
            groups["Glazing"].append(obj)
        else:
            groups["Carbody"].append(obj)
    exports=[pack_meshes(k,groups[k],deps,canonical_uv=True)
             for k in ("Carbody","Glazing","Door_Status","Serial_Plates")]
    for end,along in (("Front",body.TRUCK),("Rear",-body.TRUCK)):
        truck=bpy.data.objects.new("Truck_"+end,None)
        bpy.context.collection.objects.link(truck)
        truck.location.y=along
        bpy.context.view_layer.update()
        exports.extend((truck,pack_meshes(truck.name+"_Mesh",groups[end],deps,truck,True)))
    for leaf,objects in leaf_parts.items():
        exports.extend((leaf,pack_meshes(leaf.name+"_Mesh",objects,deps,leaf,True)))
    route_material_uvs(exports)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in exports:
        if obj:
            obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,
                              export_yup=True,export_extras=True,export_animations=False,
                              export_cameras=False,export_lights=False,export_normals=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    parser.add_argument("--source",type=Path)
    parser.add_argument("--kind",choices=tuple(ROLES))
    parser.add_argument("--tier",choices=("near","mid","far"))
    options=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    options.output.mkdir(parents=True,exist_ok=True)
    if options.source:
        options.source.mkdir(parents=True,exist_ok=True)
    for role in (options.kind,) if options.kind else ROLES:
        for tier in (options.tier,) if options.tier else ("near","mid","far"):
            shell,parts=model(role,tier)
            bpy.context.view_layer.update()
            welded=shell_audit(shell)
            stem="r188-"+ROLES[role]
            if options.source and tier=="near":
                bpy.context.preferences.filepaths.save_version=0
                bpy.ops.wm.save_as_mainfile(filepath=str(options.source/(stem+".blend")),compress=True)
            out=options.output/(stem+{"near":"","mid":"-mid","far":"-lod"}[tier]+".glb")
            export(out,parts)
            print(f"R188 verified {role} {tier}: {len(parts)} intentional components, "
                  f"{welded} connected closed shell faces; {out.stat().st_size} bytes",flush=True)
    art.save_serials(options.output)


if __name__=="__main__":
    main()
