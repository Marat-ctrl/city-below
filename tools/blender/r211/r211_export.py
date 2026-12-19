"""Pack fixed meshes and one mesh per sliding door, keeping Blender source editable."""
import bpy

def slide_pivot(part):
    head=part.parent
    while head:
        if head.name.startswith("Door_") and "travel_m" in head:
            return head
        head=head.parent
    return None

def align_uv_layer(geom):
    # The source pieces have independent UV labels. Godot needs one common
    # channel after joining unlike pieces; all source maps are single-set.
    layers=list(geom.uv_layers)
    if not layers:
        return
    keep=next((layer for layer in layers if layer.active_render),None)
    if keep is None:
        keep=geom.uv_layers.active
    if keep is None:
        keep=layers[0]
    name=keep.name
    for layer in list(geom.uv_layers):
        if layer.name!=name:
            geom.uv_layers.remove(layer)
    layer=geom.uv_layers[0]
    layer.name="UVMap"
    geom.uv_layers.active=layer
    layer.active_render=True

def pack_meshes(name, original_parts, graph, parent=None, canonical_uv=False):
    if not original_parts:
        return None
    copies=[]
    frame=parent.matrix_world.inverted() if parent else None
    for part in original_parts:
        evaluated=part.evaluated_get(graph)
        geom=bpy.data.meshes.new_from_object(evaluated, depsgraph=graph)
        if canonical_uv:
            align_uv_layer(geom)
        transform=evaluated.matrix_world if frame is None else frame @ evaluated.matrix_world
        geom.transform(transform)
        copy=bpy.data.objects.new(name,geom)
        bpy.context.collection.objects.link(copy)
        copies.append(copy)
    bpy.ops.object.select_all(action="DESELECT")
    for copy in copies:
        copy.select_set(True)
    lead=copies[0]
    bpy.context.view_layer.objects.active=lead
    if len(copies)>1:
        bpy.ops.object.join()
    lead.name=name
    if canonical_uv:
        align_uv_layer(lead.data)
    if parent:
        lead.parent=parent
    return lead

def route_material_uvs(exports):
    materials={material for part in exports if part and part.type=="MESH"
               for material in part.data.materials if material and material.node_tree}
    for material in materials:
        tree=material.node_tree
        textures=[node for node in tree.nodes if node.type=="TEX_IMAGE" and node.image]
        if not textures:
            continue
        uv=tree.nodes.new("ShaderNodeUVMap")
        uv.uv_map="UVMap"
        for texture in textures:
            tree.links.new(uv.outputs["UV"],texture.inputs["Vector"])
        for node in tree.nodes:
            if node.type=="NORMAL_MAP":
                node.uv_map="UVMap"

def export_glb(path, parts, leaf_filter=None, separate_serials=False, canonical_uv=False):
    trucks={}
    for end,along in (("Front",6.7945),("Rear",-6.7945)):
        pivot=bpy.data.objects.new("Truck_"+end,None)
        bpy.context.collection.objects.link(pivot)
        pivot.location.y=along
        trucks[end]=pivot
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    truck_parts={end:[] for end in trucks}
    door_roots=[part for part in parts if part.type=="EMPTY" and "travel_m" in part]
    fixed=[]
    door_parts={door:[] for door in door_roots}
    for part in parts:
        if part.type!="MESH":
            continue
        pivot=slide_pivot(part)
        if pivot:
            door_parts[pivot].append(part)
        else:
            end=next((end for end in trucks if part.name.startswith("Truck_"+end+"_")),None)
            if end:
                truck_parts[end].append(part)
            else:
                fixed.append(part)
    # Separate transparent surfaces from opaque joined segments.
    glass=[]
    solid=[]
    indicators=[]
    serials=[]
    for part in fixed:
        if part.name.startswith("Door_Status_Segment"):
            indicators.append(part)
        elif separate_serials and part.name.startswith("Car_Number") and not part.name.startswith("Car_Number_Plate"):
            serials.append(part)
        elif part.data.materials and all(m and m.diffuse_color[3]<.999 for m in part.data.materials):
            glass.append(part)
        else:
            solid.append(part)
    exports=[pack_meshes(name,meshes,graph,canonical_uv=canonical_uv) for name,meshes in
             (("Carbody",solid),("Glazing",glass),("Door_Status",indicators),("Serial_Plates",serials))]
    for end,pivot in trucks.items():
        if truck_parts[end]:
            exports.extend((pivot,pack_meshes(pivot.name+"_Mesh",truck_parts[end],graph,pivot,canonical_uv)))
    for door,meshes in door_parts.items():
        leaf=pack_meshes(door.name+"_Mesh",meshes,graph,door,canonical_uv)
        if leaf_filter:
            leaf_filter(leaf)
        exports.extend((door,leaf))
    if canonical_uv:
        route_material_uvs(exports)
    bpy.ops.object.select_all(action="DESELECT")
    for part in exports:
        if part:
            part.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB",
        use_selection=True, export_yup=True, export_extras=True,
        export_animations=False, export_cameras=False, export_lights=False,
        export_materials="EXPORT", export_normals=True,
    )
