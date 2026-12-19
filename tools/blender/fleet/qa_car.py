"""Audit a welded Blender car and the corresponding three GLBs without changing files.

Run with Blender -b --python-exit-code 1 -P qa_car.py -- --help.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import sys

import bmesh
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r211"))
from qa_r211 import Glb


def check_shell(shell):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = shell.evaluated_get(depsgraph)
    solid = evaluated.to_mesh()
    graph = bmesh.new()
    graph.from_mesh(solid)
    counts = Counter(
        faces=len(graph.faces),
        open_or_nonmanifold=sum(not edge.is_manifold for edge in graph.edges),
        winding_defects=sum(edge.is_manifold and not edge.is_contiguous for edge in graph.edges),
        tiny_faces=sum(face.calc_area() < 1e-9 for face in graph.faces),
    )
    remaining = set(graph.verts)
    while remaining:
        counts["islands"] += 1
        pending = [remaining.pop()]
        while pending:
            vertex = pending.pop()
            for edge in vertex.link_edges:
                other = edge.other_vert(vertex)
                if other in remaining:
                    remaining.remove(other)
                    pending.append(other)
    graph.free()
    evaluated.to_mesh_clear()
    assert counts["islands"] == 1, counts
    assert not any(counts[key] for key in ("open_or_nonmanifold", "winding_defects", "tiny_faces")), counts
    return dict(counts)


def check_native(shell_name):
    if shell_name:
        shell = bpy.data.objects[shell_name]
    else:
        matches = [part for part in bpy.context.scene.objects
                   if part.type == "MESH" and re.search(r'welded|monocoque', part.name, re.I)]
        assert len(matches) == 1, [part.name for part in matches]
        shell = matches[0]
    assert shell.type == "MESH"
    assert not any(obj.type == "FONT" for obj in bpy.context.scene.objects), "Geometry text left in .blend"
    used = [image for image in bpy.data.images
            if image.source == "FILE" and image.users and image.size[0] > 0]
    assert used and all(image.packed_file for image in used), [image.name for image in used if not image.packed_file]
    return {"shell": shell.name, **check_shell(shell), "packed_images": len(used)}


def texture_channels(material):
    entries = [material.get("normalTexture"), material.get("occlusionTexture"), material.get("emissiveTexture")]
    pbr = material.get("pbrMetallicRoughness", {})
    entries.extend([pbr.get("baseColorTexture"), pbr.get("metallicRoughnessTexture")])
    for texture in entries:
        if texture:
            mapping = texture.get("extensions", {}).get("KHR_texture_transform", {})
            yield mapping.get("texCoord", texture.get("texCoord", 0))


def check_glb(path, doors, tier):
    g = Glb(path)
    doc = g.doc
    nodes = doc.get("nodes", [])
    materials = doc.get("materials", [])
    images = doc.get("images", [])
    counts = Counter(meshes=len(doc["meshes"]), materials=len(materials), embedded_images=len(images))
    assert all("bufferView" in image and "uri" not in image for image in images), path
    if tier != "far":
        assert images and any(list(texture_channels(mat)) for mat in materials), path
    hinged = {f"Door_{side}_{bay:02d}_{leaf}" for side in "LR"
              for bay in range(1, doors + 1) for leaf in "FR"}
    if tier == "near":
        names = {node.get("name", "") for node in nodes}
        assert hinged <= names, (path, sorted(hinged - names))
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            attributes = primitive["attributes"]
            assert primitive.get("mode", 4) == 4 and "POSITION" in attributes, path
            counts["surfaces"] += 1
            if "material" in primitive:
                for channel in texture_channels(materials[primitive["material"]]):
                    assert channel >= 0 and f"TEXCOORD_{channel}" in attributes, (path, channel, attributes)
            accessor = doc["accessors"][primitive.get("indices", attributes["POSITION"])]
            assert accessor["count"] % 3 == 0, path
            counts["triangles"] += accessor["count"] // 3
    return dict(counts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shell")
    parser.add_argument("--doors", type=int, required=True, help="Passenger door openings per side.")
    parser.add_argument("--near", type=Path, required=True)
    parser.add_argument("--mid", type=Path, required=True)
    parser.add_argument("--far", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    native = check_native(args.shell)
    tiers = {name: check_glb(getattr(args, name), args.doors, name)
             for name in ("near", "mid", "far")}
    assert tiers["near"]["triangles"] > tiers["mid"]["triangles"] > tiers["far"]["triangles"], tiers
    print(json.dumps({"native": native, "tiers": tiers}, indent=2))


if __name__ == "__main__":
    main()
