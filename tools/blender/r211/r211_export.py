"""Pack fixed meshes and one mesh per sliding door, keeping Blender source editable."""
import bpy

def slide_pivot(part):
    head=part.parent
    while head:
        if head.name.startswith("Door_") and "travel_m" in head:
            return head
        head=head.parent
    return None

def pack_meshes(name, original_parts, graph, parent=None):
    if not original_parts:
        return None
    copies=[]
    frame=parent.matrix_world.inverted() if parent else None
    for part in original_parts:
        evaluated=part.evaluated_get(graph)
        geom=bpy.data.meshes.new_from_object(evaluated, depsgraph=graph)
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
    if parent:
        lead.parent=parent
    return lead

def export_glb(path, parts):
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
    for part in fixed:
        if part.name.startswith("Door_Status_Segment"):
            indicators.append(part)
        elif part.data.materials and all(m and m.diffuse_color[3]<.999 for m in part.data.materials):
            glass.append(part)
        else:
            solid.append(part)
    exports=[pack_meshes("Carbody",solid,graph),pack_meshes("Glazing",glass,graph),
             pack_meshes("Door_Status",indicators,graph)]
    for end,pivot in trucks.items():
        if truck_parts[end]:
            exports.extend((pivot,pack_meshes(pivot.name+"_Mesh",truck_parts[end],graph,pivot)))
    for door,meshes in door_parts.items():
        exports.extend((door,pack_meshes(door.name+"_Mesh",meshes,graph,door)))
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
