"""Cycles self-bake of the original material library. One padded UV island per material."""
import sys
from pathlib import Path
import bpy
sys.path.insert(0, str(Path(__file__).parent))
from atlas import RES, NUMBERS, RECTS, key, tile

out = Path(sys.argv[-1])
scene = bpy.context.scene
materials = {key(m.name): m.copy() for m in list(bpy.data.materials)}
for n in NUMBERS[2:]:
    m = materials[str(n)] = materials["2411"].copy()
    next(t for t in m.node_tree.nodes if t.type == 'TEX_IMAGE').image = bpy.data.images.load(str(out/f"{n}.png"))
materials["Headlamp"] = materials["Warm white light"].copy()
# Bake the repeating roof louvres into a strip, replacing 96 narrow solids per car.
grille = materials["Intake"] = materials["Fluted grille"].copy()
tree = grille.node_tree
shader = next(a for a in tree.nodes if a.type == 'BSDF_PRINCIPLED')
nickel = next(a for a in materials["Brushed nickel"].node_tree.nodes if a.type == 'BSDF_PRINCIPLED')
uv = tree.nodes.new("ShaderNodeUVMap")
uv.uv_map = 'Source'
separate = tree.nodes.new("ShaderNodeSeparateXYZ")
tree.links.new(uv.outputs[0],separate.inputs[0])
socket = separate.outputs[0]
for operation, value in [("SUBTRACT",.5),("MULTIPLY",.796/.032),("FRACT",0),("SUBTRACT",.5),("ABSOLUTE",0),("LESS_THAN",.012/.064)]:
    node = tree.nodes.new("ShaderNodeMath")
    node.operation = operation
    tree.links.new(socket,node.inputs[0])
    node.inputs[1].default_value = value
    socket = node.outputs[0]
for prop in ("Base Color", "Roughness", "Metallic"):
    mix = tree.nodes.new('ShaderNodeMixRGB')
    tree.links.new(socket,mix.inputs[0])
    for index, source in [(1,shader),(2,nickel)]:
        value = source.inputs[prop].default_value
        mix.inputs[index].default_value = (value,value,value,1) if isinstance(value,float) else value
    tree.links.new(mix.outputs[0],shader.inputs[prop])
assert materials.keys() == RECTS.keys(), materials.keys() ^ RECTS.keys()
for obj in scene.objects:
    obj.hide_render = True
verts, faces = [], []
for i in range(len(materials)):
    verts.extend([(i*2+u, v, 0) for u,v in [(0,0),(1,0),(1,1),(0,1)]])
    faces.append(tuple(range(4*i,4*i+4)))
mesh = bpy.data.meshes.new("BakeCards")
mesh.from_pydata(verts,[],faces)
cards = bpy.data.objects.new("BakeCards",mesh)
scene.collection.objects.link(cards)
mesh.uv_layers.new(name="Source")
mesh.uv_layers.new(name="Bake")
for f, (name, m) in zip(mesh.polygons, materials.items()):
    mesh.materials.append(m)
    f.material_index = f.index
    x,y,w,h = tile(name)
    for j, (u,v) in zip(f.loop_indices, [(0,0),(1,0),(1,1),(0,1)]):
        mesh.uv_layers["Bake"].data[j].uv = (x+w*u,y+h*v)
        repeats = {"301": (6, 2), "Fibreglass": (4, 2), "Speckled non-slip floor": (4, 1)}.get(name,(1,1))
        mesh.uv_layers["Source"].data[j].uv = (u*repeats[0],v*repeats[1])
    tree = m.node_tree
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "Source"
    for node in tree.nodes:
        if node.type == 'TEX_IMAGE':
            tree.links.new(uv.outputs[0],node.inputs[0])
mesh.uv_layers.active_index = 1
mesh.uv_layers[1].active_render = True
bpy.ops.object.select_all(action='DESELECT')
cards.select_set(True)
bpy.context.view_layer.objects.active = cards
scene.render.engine = 'CYCLES'
scene.cycles.samples = 1
scene.cycles.device = 'CPU'
scene.render.bake.margin = 10
scene.render.bake.margin_type = 'EXTEND'
scene.render.bake.use_selected_to_active = False
scene.render.bake.use_clear = True
for data in (False, True):
    label = "R62A_ERM" if data else "R62A_Albedo"
    img = bpy.data.images.new(label,RES,RES,alpha=False,is_data=data)
    for name, m in materials.items():
        t = m.node_tree
        p = next(a for a in t.nodes if a.type == 'BSDF_PRINCIPLED')
        output = next(a for a in t.nodes if a.type == 'OUTPUT_MATERIAL')
        emit = t.nodes.new("ShaderNodeEmission")
        t.links.new(emit.outputs[0],output.inputs["Surface"])
        def copy_input(socket, dest):
            if socket.links:
                t.links.new(socket.links[0].from_socket,dest)
            else:
                dest.default_value = socket.default_value
        if not data:
            copy_input(p.inputs["Base Color"],emit.inputs[0])
        else:
            pack = t.nodes.new("ShaderNodeCombineColor")
            pack.inputs[0].default_value = min(p.inputs["Emission Strength"].default_value/3.1,1)
            copy_input(p.inputs["Roughness"],pack.inputs[1])
            copy_input(p.inputs["Metallic"],pack.inputs[2])
            t.links.new(pack.outputs[0],emit.inputs[0])
        if name == "MTA":
            # The source decal mixes the logo with metal outside its round edge.
            logo = next(a for a in t.nodes if a.type == 'TEX_IMAGE' and a.image.name == "MTA.png")
            mix = t.nodes.new('ShaderNodeMixRGB')
            mix.inputs[1].default_value = (0, .36, .79, 1) if data else (.47,.49,.51,1)
            t.links.new(logo.outputs[1],mix.inputs[0])
            t.links.new(emit.inputs[0].links[0].from_socket,mix.inputs[2])
            t.links.new(mix.outputs[0],emit.inputs[0])
        target = t.nodes.new('ShaderNodeTexImage')
        target.image = img
        t.nodes.active = target
    assert bpy.ops.object.bake(type='EMIT', uv_layer='Bake') == {'FINISHED'}
    img.filepath_raw = str(out/f"{label}.png")
    img.file_format = 'PNG'
    img.save()
    print("BAKED", img.filepath_raw, flush=True)
