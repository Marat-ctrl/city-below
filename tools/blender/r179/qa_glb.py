"""Check the packed R179 assets without starting Godot or Blender."""
import json
from pathlib import Path
import struct
import sys


def read_glb(path):
    body = path.read_bytes()
    magic, version, length, size, chunk = struct.unpack_from("<4sIII4s", body)
    assert (magic, version, length, chunk) == (b"glTF", 2, len(body), b"JSON")
    return json.loads(body[20:20+size])


def inspect(path, kind, tier):
    gltf = read_glb(path)
    grouped = {node["name"]: node for node in gltf["nodes"]}
    triangle_count = sum(
        gltf["accessors"][primitive["indices"]]["count"] // 3
        for mesh in gltf["meshes"] for primitive in mesh["primitives"]
    )
    limits = {"near": 65000, "mid": 21000, "far": 9000}
    assert triangle_count <= limits[tier], (path.name, triangle_count)
    assert all(primitive.get("mode", 4) == 4 for mesh in gltf["meshes"] for primitive in mesh["primitives"])
    assert "animations" not in gltf and "skins" not in gltf
    assert all(image["mimeType"] == "image/png" and "bufferView" in image for image in gltf.get("images", []))
    if tier == "near":
        assert {"Truck_Front", "Truck_Rear", "Carbody", "Glazing", "Door_Status", "Serial_Plates"} <= grouped.keys()
        for name, position in (("Truck_Front", -6.7945), ("Truck_Rear", 6.7945)):
            assert abs(grouped[name]["translation"][2] - position) < 1e-4
        door_centres = {"cab": (6.11, 1.78, -2.56, -6.90), "intermediate": (6.78, 2.26, -2.26, -6.78)}
        for side in "LR":
            for j, centre in enumerate(door_centres[kind], 1):
                for code, direction in (("F", 1), ("R", -1)):
                    leaf = grouped[f"Door_{side}_{j:02d}_{code}"]
                    extras = leaf["extras"]
                    assert abs(extras["travel_m"]-.650) < 1e-5 and extras["godot_z_sign"] == -direction
                    assert abs(leaf["translation"][2]+centre+direction*.3175) < 1e-5
                    assert len(leaf["children"]) == 1
        assert sum("travel_m" in mesh.get("extras", {}) for mesh in grouped.values()) == 16
        material_names = {material["name"] for material in gltf["materials"]}
        for name in ("R179_Print_find", "R179_Print_lean", "R179_Print_closed-end",
                     "R179_Stainless_Side", "R179_Lavender_Seat"):
            assert name in material_names, (path, name)
    else:
        assert len(gltf["meshes"]) == (2 if tier == "mid" else 1)
        assert not any("travel_m" in mesh.get("extras", {}) for mesh in grouped.values())
    print(path.name, triangle_count, "triangles", len(gltf["meshes"]), "meshes", len(gltf["nodes"]), "nodes")


def main():
    directory = Path(sys.argv[1])
    for kind in ("cab", "intermediate"):
        for tier, suffix in (("near", ""), ("mid", "-mid"), ("far", "-lod")):
            inspect(directory/f"r179-{kind}{suffix}.glb", kind, tier)


if __name__ == "__main__":
    main()
