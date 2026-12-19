"""Pack the R211T printed and illuminated sign atlases onto plain plaques."""

import json
import math
from pathlib import Path

import bpy
from mathutils import Euler, Vector

HERE = Path(__file__).parent
ART = HERE / "r211t-signtiles"
TILES = json.loads((ART / "tiles.json").read_text(encoding="utf-8"))
ATLAS_WIDTH = 1024
ATLAS_HEIGHT = 512


def use_atlas(closed_ends):
    global ART, TILES
    ART = HERE / ("r211a-signtiles" if closed_ends else "r211t-signtiles")
    TILES = json.loads((ART / "tiles.json").read_text(encoding="utf-8"))


def _tile(line, aspect, style, name=""):
    line = " ".join(line.upper().split())
    if line.isdigit() and f"serial-{line}" in TILES:
        return f"serial-{line}"
    if style == "route" and line in {"A", "G"}:
        return "cab-route-" + line.lower()
    if style == "fcsd" and line == "207 ST":
        return "fcsd-207-st"
    if style in {"led", "front_led", "side_led"} and line in {"207 ST", "A 207 ST"}:
        face = "side" if line.startswith("A ") or style == "side_led" else "cab"
        if face == "side" and (aspect > 8.0 or name.startswith("Passenger_")):
            face = "saloon"
        return face + "-207-st"
    if style == "fcsd" and line in {"COURT SQ", "COURT SQUARE", "G COURT SQ"}:
        return "fcsd-court-sq"
    if style in {"led", "front_led", "side_led"}:
        place = line.removeprefix("G ").replace("COURT SQUARE","COURT SQ")
        if place in {"COURT SQ","CHURCH AV"}:
            has_bullet = line.startswith("G ") or style == "side_led"
            face = "side" if has_bullet else "cab"
            if place == "COURT SQ" and has_bullet and (aspect > 8.0 or name.startswith("Passenger_")):
                face = "saloon"
            return f"{face}-{place.lower().replace(' ','-')}"
    if line == "DO NOT PASS BETWEEN CARS":
        return "closed-end-warning"
    if line in {"STAND CLEAR", "STAND CLEAR OF THE CLOSING DOORS", "DO NOT HOLD DOORS"}:
        return "door-hold"
    if line in {"DO NOT LEAN ON DOOR", "DO NOT LEAN ON DOORS"}:
        return "door-lean"
    if line in {"PRIORITY SEATING", "PRIORITY SEATING FOR PERSONS WITH DISABILITIES"}:
        return "priority"
    if line in {"CAUTION", "WATCH YOUR STEP", "CAUTION WATCH YOUR STEP"}:
        return "step"
    raise ValueError(f"No R211T texture for {style!r} sign {line!r}")


def _material(texture_name, lit):
    fleet = "R211A" if ART.name.startswith("r211a") else "R211T"
    key = f"{fleet}_Sign_{texture_name}"
    material = bpy.data.materials.get(key)
    if material:
        return material
    image = bpy.data.images.load(str(ART / f"{texture_name}.png"), check_existing=True)
    image.colorspace_settings.name = "sRGB"
    if not image.packed_file:
        image.pack()
    material = bpy.data.materials.new(key)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    texture.interpolation = "Linear"
    texture.extension = "EXTEND"
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.41 if lit else 0.52
    if lit:
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value = 0.78
    return material


def face_material(line, aspect, style):
    """Use a standalone tile on a face whose UVs already cover the unit square."""
    name = _tile(line, aspect, style)
    return _material(name, TILES[name]["atlas"] == "display")


def atlas_material(line, aspect, style, name=""):
    """Return one of the two shared materials and the plaque's atlas UV rectangle."""
    tile = TILES[_tile(line, aspect, style, name)]
    x, y = tile["x"], tile["y"]
    w, h = tile["width"], tile["height"]
    u0 = (x + .5) / ATLAS_WIDTH
    v0 = 1 - (y + h - .5) / ATLAS_HEIGHT
    u1 = (x + w - .5) / ATLAS_WIDTH
    v1 = 1 - (y + .5) / ATLAS_HEIGHT
    atlas = tile["atlas"]
    return _material(atlas, atlas == "display"), (u0, v0, u1, v1)


def sign(name, line, loc, rotation, width, height, style="print", is_round=False):
    if is_round:
        outline = [(0.5*math.cos(i*math.tau/40), 0.5*math.sin(i*math.tau/40)) for i in range(40)]
    else:
        outline = [(-.5,-.5), (.5,-.5), (.5,.5), (-.5,.5)]
    transform = Euler(rotation).to_matrix()
    verts = [transform @ Vector((x*width,y*height,0)) + Vector(loc) for x,y in outline]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], [tuple(range(len(verts)))])
    mesh.update()
    material, (u0, v0, u1, v1) = atlas_material(line,width/height,style,name)
    uv = mesh.uv_layers.new(name="LabelUV")
    for loop in mesh.loops:
        x, y = outline[loop.vertex_index]
        uv.data[loop.index].uv = (u0 + (u1-u0)*(x+.5), v0 + (v1-v0)*(y+.5))
    mesh.materials.append(material)
    plaque = bpy.data.objects.new(name,mesh)
    plaque["sign_tile"] = _tile(line,width/height,style,name)
    bpy.context.collection.objects.link(plaque)
    return plaque
