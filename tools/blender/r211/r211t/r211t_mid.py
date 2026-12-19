"""Export the R211T middle-distance mesh without capping its interior or gangways."""
import argparse
import importlib.util
import json
from pathlib import Path
import re
import struct
import sys

import bpy


INTERIOR_PREFIXES = (
    "Floor_Deck", "Ceiling_Skin", "Interior_Dado", "Interior_Header",
    "Interior_Door_Floor_Band", "Passenger_Interior_Frame",
    "Crew_Interior_Frame", "Passenger_Inner_Liner", "Saloon_LED_", "Saloon_cab_bulkhead_",
    "Saloon_cab_access_door", "Saloon_cab_access_window", "Cab_Desk",
    "T_Cove_", "Integrated_FCSD_Valance",
)
INTERIOR_GANGWAY_ENDINGS = (
    "_panel", "_return", "_edge", "_lamp", "_lamp_housing", "_foot",
)
MATERIAL_ALIASES = {
    "Cab_Console": "Sill_Steel",
    "Cab_Instruments": "Window_Seal",
    "R211 Trim Ivory": "Interior_Wall",
    "R211T Trim Ivory": "Interior_Cantrail_Ivory",
    "FCSD_Offwhite_Housing": "Interior_Cantrail_Ivory",
    "R211T Ceiling Lens Frame": "Interior_Cantrail_Ivory",
    "Cab_Black_Seal": "Window_Seal",
    "R211T Cab Partition Smoke": "Window_Seal",
}
SIGN_NAMES = {"Cab_Route_Disc", "Cab_Destination", "Passenger_Route_Display", "Passenger_FCSD",
              "Passenger_Overhead_Destination", "Closed_End_Passenger_Warning"}
GLB_TRIANGLE_LIMIT = 24_000
GLB_SURFACE_LIMIT = 30


def load_far_builder(path):
    spec = importlib.util.spec_from_file_location("r211t_mid_sources", path)
    if spec is None or spec.loader is None:
        raise ValueError(f"Cannot load source filters from {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def want_saloon(name):
    if name.startswith(INTERIOR_PREFIXES):
        return True
    if name.startswith("T_Saloon_bench_"):
        return ("_seat_" in name or "_flip_pan_" in name or
                name.endswith(("_bracket", "_loop", "_molding", "_recessed_plinth")))
    if name.startswith("T_Connection_"):
        return name.endswith(INTERIOR_GANGWAY_ENDINGS)
    if name.startswith("Saloon_grab_"):
        return name.endswith(("_rack", "_curve_1", "_curve_2"))
    if name.startswith("R211T_Gangway_"):
        return "_Stainless_Cabinet_" in name
    return re.fullmatch(r"Saloon_aisle_pole_\d+", name) is not None


def add_reduced_seat(part, packed):
    copy = bpy.data.objects.new("R211T_Mid_Seat", part.data)
    bpy.context.collection.objects.link(copy)
    copy.matrix_world = part.matrix_world.copy()
    decimate = copy.modifiers.new("Seat curvature at middle distance", "DECIMATE")
    decimate.ratio = .46
    graph = bpy.context.evaluated_depsgraph_get()
    baked = bpy.data.meshes.new_from_object(copy.evaluated_get(graph), depsgraph=graph)
    copy.modifiers.clear()
    copy.data = baked
    packed.native(copy)
    bpy.data.objects.remove(copy, do_unlink=True)
    bpy.data.meshes.remove(baked)


def add_interior(builder, packed):
    for part in list(bpy.context.scene.objects):
        if part.type != "MESH":
            continue
        name = builder.source_name(part.name)
        if not want_saloon(name):
            continue
        if name.startswith("T_Saloon_bench_") and name.endswith("_molding"):
            add_reduced_seat(part, packed)
        else:
            packed.native(part)


def restore_tiling(mesh, face_uvs):
    body_materials = {
        "LOD_Brushed_Steel_Color": "Brushed_Steel_Color",
        "LOD_R211T_Brushed_Stainless": "R211T_Brushed_Stainless",
        "LOD_Saloon_Floor": "Saloon_Floor",
    }
    slots = {}
    for idx, material in enumerate(mesh.materials):
        if material.name in body_materials and body_materials[material.name] in bpy.data.materials:
            slots[idx] = body_materials[material.name]
            mesh.materials[idx] = bpy.data.materials[slots[idx]]
    if not slots:
        return
    uv = mesh.uv_layers.new(name="UVMap")
    for polygon in mesh.polygons:
        material = slots.get(polygon.material_index)
        if material is None:
            continue
        authored = face_uvs.get(polygon.index)
        for corner, loop_index in enumerate(polygon.loop_indices):
            vertex = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            if authored is not None:
                uv.data[loop_index].uv = authored[corner]
            elif material == "R211T_Brushed_Stainless":
                uv.data[loop_index].uv = ((vertex.y + 8.97) / 17.94, (vertex.z - 1.0) / 2.6652)
            elif material == "Brushed_Steel_Color":
                uv.data[loop_index].uv = (vertex.y / 2.3, (vertex.z - 1.0) / 2.4)
            else:
                uv.data[loop_index].uv = (vertex.x / 0.70, vertex.y / 0.70)


def select_copy(part):
    copy = bpy.data.objects.new("R211T_Mid_" + part.name, part.data.copy())
    bpy.context.collection.objects.link(copy)
    copy.matrix_world = part.matrix_world.copy()
    return copy


def sign_groups(builder):
    groups = {}
    for part in list(bpy.context.scene.objects):
        if part.type != "MESH" or builder.source_name(part.name) not in SIGN_NAMES:
            continue
        signature = tuple(mat.name for mat in part.data.materials if mat)
        groups.setdefault(signature, []).append(select_copy(part))
    for signature, parts in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        lead = parts[0]
        bpy.context.view_layer.objects.active = lead
        if len(parts) != 1:
            bpy.ops.object.join()
        lead.name = "R211T_Mid_" + "_".join(signature)
        yield lead


def build_mid(builder, kind):
    class PassengerView(builder.Exterior):
        def __init__(self):
            super().__init__()
            window = bpy.data.materials.get("Smoked_Glazing")
            if window is None or window.diffuse_color[3] >= 0.999:
                raise ValueError("Native Smoked_Glazing must remain transparent")
            self.smoked_glass = window
            self.face_uvs = {}

        def native(self, part, outward=None):
            first_face = len(self.faces)
            super().native(part, outward)
            source_uvs = part.data.uv_layers.active
            name = builder.source_name(part.name)
            if source_uvs is None or name not in ("Welded_Outer_Shell", "Floor_Deck", "Leaf_Panel"):
                return
            groups = {}
            for face in part.data.polygons:
                material = part.data.materials[face.material_index]
                if outward is None or face.normal.y * outward >= .10:
                    groups.setdefault((material.name, face.use_smooth), []).append(face)
            ordered = [face for group in groups.values() for face in group]
            if len(ordered) != len(self.faces) - first_face:
                raise ValueError(f"{name}: source UV face count changed during packing")
            for index, face in enumerate(ordered, start=first_face):
                self.face_uvs[index] = [tuple(source_uvs.data[loop].uv) for loop in face.loop_indices]

        def make_object(self, car_kind):
            add_interior(builder, self)
            body = super().make_object(car_kind)
            restore_tiling(body.data, self.face_uvs)
            return body

    builder.Exterior = PassengerView
    builder.EXTERIOR_PREFIXES += ("Welded_Outer_Shell",)
    builder.DRAW_MATERIALS.update(MATERIAL_ALIASES)
    builder.DRAW_MATERIALS.pop("R211T_Brushed_Stainless", None)
    body, checks = builder.build_lod(kind)
    body.name = f"R211T_{kind}_Mid"
    body.data.name = body.name
    body["lod_mode"] = "middle_with_saloon"
    body["preserves_welded_exterior"] = bool(bpy.data.objects.get("Welded_Outer_Shell"))
    return [body, *sign_groups(builder)], checks


def inspect_glb(path):
    with path.open("rb") as stream:
        magic, version, byte_length = struct.unpack("<4sII", stream.read(12))
        if (magic, version, byte_length) != (b"glTF", 2, path.stat().st_size):
            raise ValueError("Invalid glTF 2.0 binary")
        length, chunk = struct.unpack("<I4s", stream.read(8))
        if chunk != b"JSON":
            raise ValueError("GLB has no opening JSON chunk")
        doc = json.loads(stream.read(length))
    triangles = 0
    surfaces = 0
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                raise ValueError("Unexpected triangle mode")
            index = primitive.get("indices", primitive["attributes"]["POSITION"])
            triangles += doc["accessors"][index]["count"] // 3
            surfaces += 1
    glass = [m for m in doc.get("materials", []) if m.get("name") == "Smoked_Glazing"]
    if len(glass) != 1 or glass[0].get("alphaMode") != "BLEND":
        raise ValueError("The actual exported side glass is not alpha blended")
    if doc.get("animations") or doc.get("skins"):
        raise ValueError("Middle-distance geometry must be static")
    if triangles > GLB_TRIANGLE_LIMIT or surfaces > GLB_SURFACE_LIMIT:
        raise ValueError(f"Mid GLB exceeds its budget: {triangles} tris / {surfaces} surfaces")
    return {
        "triangles": triangles, "surfaces": surfaces,
        "glazing_alpha": glass[0]["pbrMetallicRoughness"]["baseColorFactor"][3],
        "textures": len(doc.get("textures", [])),
        "meshes": len(doc["meshes"]),
        "bytes": path.stat().st_size,
    }


def export_mid(kind, builder_path, output):
    builder = load_far_builder(builder_path)
    parts, checks = build_mid(builder, kind)
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    status = bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True,
        export_yup=True, export_animations=False, export_cameras=False,
        export_lights=False, export_extras=True, export_materials="EXPORT", export_normals=True,
    )
    if status != {"FINISHED"}:
        raise RuntimeError(f"Could not export middle-distance asset: {status}")
    checks.update(inspect_glb(output))
    checks["preserves_welded_exterior"] = parts[0]["preserves_welded_exterior"]
    return checks


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kind", choices=("A", "B"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--far-builder", type=Path, default=Path(__file__).with_name("r211t_lod.py"))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    print("R211T_MID_QA", json.dumps(export_mid(args.kind, args.far_builder, args.output), sort_keys=True))


if __name__ == "__main__":
    main()
