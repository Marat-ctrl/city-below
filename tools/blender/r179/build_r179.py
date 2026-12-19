"""Build the Bombardier R179 A/B Blender files and six Godot GLBs."""
import argparse
import json
import os
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
PROJECT_TOOLS = Path(os.environ.get("CB_BLENDER_TOOLS",str(HERE.parent)))
for module_path in (HERE,PROJECT_TOOLS/"r160",PROJECT_TOOLS/"r211"):
    sys.path.insert(0,str(module_path))

import r179_exterior as exterior
import r179_finish as finish
import r179_running as running
import r179_saloon as saloon
import r179_shell as s
from r211_export import export_glb, pack_meshes, route_material_uvs


def section(name, build):
    before = set(bpy.context.scene.objects)
    build()
    group = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    for part in set(bpy.context.scene.objects)-before:
        group.objects.link(part)
        for previous in list(part.users_collection):
            if previous != group:
                previous.objects.unlink(part)


def portal_test(primary, kind, quality):
    topology = bmesh.new()
    topology.from_mesh(primary.data)
    assert all(edge.is_manifold and edge.is_contiguous for edge in topology.edges)
    assert not any(face.calc_area()<1e-8 for face in topology.faces)
    assert len(topology.verts)>400
    topology.free()
    checks = 0
    for side in (-1,1):
        for center in s.CENTRES[kind]:
            for dx in (-.43,0,.43):
                for h in (.24,.95,1.66):
                    start = Vector((side*1.65,center+dx,s.FLOOR+h))
                    assert not primary.ray_cast(start,Vector((-side,0,0)),distance=.32)[0], (side,center,dx,h)
                    checks += 1
    if quality != "near":
        return checks
    graph = bpy.context.evaluated_depsgraph_get()
    for side in (-1,1):
        side_letter = "R" if side>0 else "L"
        for index,centre in enumerate(s.CENTRES[kind],1):
            for code,direction in (("F",1),("R",-1)):
                pivot = bpy.data.objects[f"Door_{side_letter}_{index:02d}_{code}"]
                leaf = next(part for part in pivot.children if part.name.startswith("Passenger_Leaf_Steel"))
                pickup = Vector((side*1.66,centre+direction*.310,s.FLOOR+.725))
                ray = Vector((-side,0,0))
                inv = leaf.matrix_world.inverted()
                trace = BVHTree.FromObject(leaf,graph)
                assert trace.ray_cast(inv@pickup,inv.to_3x3()@ray,.30)[0] is not None, pivot.name
                # Evaluated door path lies in the body pocket, behind the exterior skin.
                pivot.location.y += direction*s.DOOR_TRAVEL
                bpy.context.view_layer.update()
                inv = leaf.matrix_world.inverted()
                for dy in (-.605,0,.605):
                    for z in (.12,.68,1.34):
                        start = Vector((side*1.66,centre+dy,s.FLOOR+z))
                        assert trace.ray_cast(inv@start,inv.to_3x3()@ray,.30)[0] is None,(pivot.name,dy,z)
                        checks += 1
                pivot.location.y -= direction*s.DOOR_TRAVEL
                bpy.context.view_layer.update()
    return checks


def review_geometry(kind, quality):
    graph = bpy.context.evaluated_depsgraph_get()
    counts = 0
    low = [100.0]*3
    high = [-100.0]*3
    pigments = set()
    for part in bpy.context.scene.objects:
        assert part.type in {"EMPTY","MESH"}, part.name
        if part.type != "MESH":
            continue
        ev = part.evaluated_get(graph)
        geom = ev.to_mesh()
        geom.calc_loop_triangles()
        counts += len(geom.loop_triangles)
        assert not any(tri.area<1e-10 for tri in geom.loop_triangles), part.name
        assert all(material is not None for material in geom.materials), part.name
        pigments.update(material.name for material in geom.materials)
        for vertex in geom.vertices:
            world = ev.matrix_world@vertex.co
            for i,axis in enumerate(world):
                low[i] = min(low[i],axis)
                high[i] = max(high[i],axis)
        ev.to_mesh_clear()
    assert abs(high[0]-s.THRESHOLD)<.001 and abs(low[0]+s.THRESHOLD)<.001, (low,high)
    assert abs(low[2]+.021)<.002 and high[2]<3.590, (low,high)
    assert max(abs(low[1]),abs(high[1])) <= s.PITCH*.5+.002, (low,high)
    prefix = "R179_Print_"
    bitmap_names = sorted(name[len(prefix):] for name in pigments if name.startswith(prefix))
    return {"kind":kind,"tier":quality,"object_triangles":counts,"bounds":list(zip(low,high)),
            "packed_print_materials":bitmap_names}


def export_static(path,has_serial):
    graph = bpy.context.evaluated_depsgraph_get()
    meshes = [part for part in bpy.context.scene.objects if part.type=="MESH"]
    plates = [part for part in meshes if part.name.startswith("Car_Number")] if has_serial else []
    body = pack_meshes("R179_Distance",[part for part in meshes if part not in plates],graph,canonical_uv=True)
    plates_mesh = pack_meshes("Serial_Plates",plates,graph,canonical_uv=True)
    route_material_uvs([body,plates_mesh])
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    if plates_mesh:
        plates_mesh.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,
                              export_yup=True,export_extras=True,export_animations=False,
                              export_lights=False,export_cameras=False)


def save(kind,quality,args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = f"Bombardier R179 {kind} {quality}"
    scene.unit_settings.system = "METRIC"
    scene["car_pitch_m_game_convention"] = s.PITCH
    scene["door_center_y_m_photo_fit"] = list(s.CENTRES[kind])
    scene["door_clear_width_m"] = s.DOOR_WIDTH
    scene["truck_center_y_m_game_datum"] = s.TRUCK
    scene["axle_spacing_m_from_B45P_plate"] = s.AXLE
    scene["track_gauge_m"] = 1.435
    scene["floor_from_rail_m_game_datum"] = s.FLOOR
    scene["cab_partition_y_m"] = s.CAB_PARTITION
    mats = finish.surfaces(quality)
    signs = finish.R179Signs(args.prints)
    steps = 4 if quality=="near" else 3 if quality=="mid" else 2
    section("Welded stainless body",lambda: s.build(kind,mats,steps))
    section("Front and intercar ends",lambda: (exterior.cab_front(mats,signs,quality,steps) if kind=="A"
        else exterior.closed_end(1,mats,signs,quality,steps),exterior.closed_end(-1,mats,signs,quality,steps)))
    section("Cab-side and saloon glazing",lambda: exterior.sides(kind,mats,signs,quality,steps))
    section("Sliding passenger leaves",lambda: exterior.leaves(kind,mats,signs,quality,steps))
    section("Cab and passenger compartment",lambda: saloon.build(kind,mats,signs,quality,steps))
    section("Roof, B45P trucks and underfloor",lambda: (running.build(mats,quality),exterior.roof(mats,quality)))
    bpy.context.view_layer.update()
    primary = bpy.data.objects["R179_Welded_Carbody"]
    report = review_geometry(kind,quality)
    report["portal_rays"] = portal_test(primary,kind,quality)
    name = "r179-cab" if kind=="A" else "r179-intermediate"
    suffix = {"near":"","mid":"-mid","far":"-lod"}[quality]
    path = args.assets/(name+suffix+".glb")
    if quality == "near":
        bpy.ops.object.select_all(action="DESELECT")
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    view = area.spaces.active.region_3d
                    view.view_location = (0,0,1.9)
                    view.view_rotation = Vector((-.69,.93,-.31)).to_track_quat("-Z","Y")
                    view.view_distance = 23.0
                    area.spaces.active.shading.color_type = "MATERIAL"
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(args.source/(name+".blend")),compress=True)
        export_glb(path,list(scene.objects),separate_serials=True,canonical_uv=True)
    else:
        export_static(path,quality=="mid")
    print("R179_BUILD_CHECKS",json.dumps(report,sort_keys=True),flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets",type=Path)
    parser.add_argument("source",type=Path)
    parser.add_argument("prints",type=Path)
    parser.add_argument("--kind",choices=("A","B","both"),default="both")
    parser.add_argument("--quality",choices=("near","mid","far","all"),default="all")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    for folder in (args.assets,args.source):
        folder.mkdir(parents=True,exist_ok=True)
    for kind in (("A","B") if args.kind=="both" else (args.kind,)):
        for mode in (("near","mid","far") if args.quality=="all" else (args.quality,)):
            save(kind,mode,args)


if __name__ == "__main__":
    main()
