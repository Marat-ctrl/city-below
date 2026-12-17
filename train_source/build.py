"""Reduce the packed two-car R62A, preserve the mechanisms and export both variants in one GLB."""
from collections import defaultdict
from pathlib import Path
from math import pi, radians
import json
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, str(Path(__file__).parent))
from atlas import key, tile

work = Path(sys.argv[sys.argv.index("--")+1]).resolve()
skills = Path(sys.argv[sys.argv.index("--")+2]).resolve()
sys.path.extend([str(skills/s/'scripts') for s in ('blender-asset-qa', 'blender-game-optimization')])
import qa_check, mesh_stats

PITCH = 15.6464
TURN = Matrix.Rotation(pi/2,4,'Z')  # original +X becomes -Z in the engine
scene = bpy.context.scene
source = [o for o in scene.objects if o.type == 'MESH']
out = bpy.data.collections.new('R62A')
scene.collection.children.link(out)
steel = bpy.data.materials.new('R62A_Skin')
glass = bpy.data.materials.new('R62A_Glass')
for m in (steel,glass):
    m.use_backface_culling = True
    t = m.node_tree
    p = next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED')
    if m == glass:
        p.inputs["Base Color"].default_value = (.08,.18,.23,1)
        p.inputs["Roughness"].default_value = .14
        p.inputs["Metallic"].default_value = .15
        p.inputs["Alpha"].default_value = .2
        m.surface_render_method = 'BLENDED'
        continue
    for i, name in enumerate(("R62A_Albedo","R62A_ERM")):
        im = bpy.data.images.load(str(work/(name+".png")))
        if i: im.colorspace_settings.name = "Non-Color"
        tex = t.nodes.new('ShaderNodeTexImage')
        tex.location = (-650,250-i*410)
        tex.image = im
        if i:
            sep = t.nodes.new('ShaderNodeSeparateColor')
            sep.location = (-330,-160)
            t.links.new(tex.outputs[0],sep.inputs[0])
            t.links.new(sep.outputs[1],p.inputs["Roughness"])
            t.links.new(sep.outputs[2],p.inputs["Metallic"])
        else:
            t.links.new(tex.outputs[0],p.inputs["Base Color"])

def simplify(o, ratio):
    # Lock lettering and its rectangular borders. Do the reduction before merging
    # materials, so window seals, trim strips and numbers keep their own UVs.
    fixed = {i for f in o.data.polygons if o.data.materials[f.material_index].name.startswith("NYCT") for i in f.vertices}
    mod = o.modifiers.new("QEM","DECIMATE")
    mod.ratio = ratio
    mod.use_collapse_triangulate = True
    if fixed:
        group = o.vertex_groups.new(name="Signs")
        group.add(list(fixed),1.0,'REPLACE')
        mod.vertex_group = group.name
        mod.invert_vertex_group = True
        mod.vertex_group_factor = 1000
    bpy.context.view_layer.update()
    eo = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    reduced = eo.to_mesh()
    bm = bmesh.new()
    bm.from_mesh(reduced)
    if bm.verts.layers.deform.active:
        bm.verts.layers.deform.remove(bm.verts.layers.deform.active)
    eo.to_mesh_clear()
    o.modifiers.remove(mod)
    return bm

def cleanup(bm, name):
    # Remove tiny, collapsed shells left by QEM (fasteners and ventilation teeth).
    # Preserve the separate seals, door thresholds and axle centre lines.
    remove = []
    for seed in bm.verts:
        if seed.tag: continue
        seed.tag = True
        group = [seed]
        for v in group:
            for e in v.link_edges:
                adj = e.other_vert(v)
                if not adj.tag:
                    adj.tag = True
                    group.append(adj)
        low, high = [Vector(f(axis) for axis in zip(*(v.co for v in group))) for f in (min,max)]
        c = (low + high)*.5
        span = high-low
        if name.startswith("Slide") and span.z > 1.7 and span.x < .05:
            # Replace the compressed gasket with a continuous, square-ended seal.
            remove.extend(group)
            continue
        if len(group)<5 or (name.startswith('Underframe') and len(group)<7) or ('Cast truck' in name and len(group)<8 and span.length<.15):
            remove.extend(group)
            continue
        if name.startswith('Lamps'):
            # Fold the outboard guards in by 6 cm to clear the tight Battery Park bend.
            for v in group:
                if abs(v.co.y) > .84 and abs(v.co.x) > 7.56:
                    v.co.x *= (7.56+.68*(abs(v.co.x)-7.56))/abs(v.co.x)
        if name.startswith('Air tanks') and abs(abs(c.x)-1.134)<.01 and span.z>.4:
            # Extend the top of the equipment box to the deck. Its separate
            # mounting tabs are below the reduction threshold.
            for v in group:
                if v.co.z > c.z: v.co.z = .985
        if name.startswith('Roof') and 5.55<abs(c.x)<6.5 and span.x<.04:
            # The four louvred covers now use the intake bake.
            remove.extend(group)
            continue
        if name.startswith('Side') and abs(c.y)>1.30 and span.z>1.8 and span.x<.05:
            for v in group: v.co.x += .004 if c.x-round(c.x/4.8006)*4.8006>0 else -.004
        if name.startswith('Roof') and abs(c.x)>5.55 and .8<span.x<.9:
            for v in group: v.co.z += .003
        if name.startswith('Storm') and .38<abs(c.y)<.42:
            for v in group:
                v.co.y = (1 if c.y>0 else -1)*(.394+(abs(v.co.y)-abs(c.y))*1.45)
        if name.startswith('Slide') and c.z<1.17:
            for v in group: v.co.y += .003 if c.y<0 else -.003
        if 'Cast truck' in name and .69<abs(c.y)<.82 and .41<c.z<.49 and span.z>.20 and span.y<.16:
            for v in group: v.co.x += .008 if abs(c.x)>5.4864 else -.008
    if remove:
        bmesh.ops.delete(bm,geom=remove,context='VERTS')
    if name.startswith("Slide"):
        sign = 1 if obj["slide_X_m"] > 0 else -1
        side = 1 if "Left" in name else -1
        center = round(obj.matrix_world.translation.x/4.8006)*4.8006
        seal = bmesh.ops.create_cube(bm,size=1)["verts"]
        for v in seal:
            v.co.x = center + sign*.013 + v.co.x*.03
            v.co.y = side*(1.248+v.co.y*(.068 if sign>0 else .064))
            v.co.z = 2.062+v.co.z*(1.879 if sign>0 else 1.875)
            for f in v.link_faces:
                f.material_index = obj.data.materials.find('Elastomer')
    for v in bm.verts:
        v.tag = False

def remap(bm, o):
    uv = bm.loops.layers.uv.active
    bm.normal_update()
    for f in bm.faces:
        m = o.data.materials[f.material_index].name
        label = key(m)
        if 'Lamps' in o.name and f.calc_center_median().x > 7.5:
            if label == 'Warm white light':
                label = 'Headlamp'
            elif label == 'Ruby lens':
                label = 'Rear marker'
        vent = label == 'Fluted grille' and o.name.startswith('Roof') and f.normal.z > .4
        if vent: label = 'Intake'
        x,y,w,h = tile(label)
        f.material_index = int(label == "Safety glass")
        if vent:
            coords = [((abs(v.co.x)-6.02)/.796+.5, (abs(v.co.y)-.883)/.321) for v in f.verts]
        elif m.startswith("NYCT"):
            coords = [l[uv].uv.copy() for l in f.loops]
        else:
            # Planar material tiles in car coordinates, including opposite flanks.
            axis = max(range(3),key=lambda i: abs(f.normal[i]))
            a,b = ((1,2),(0,2),(0,1))[axis]
            def norm(p):
                return ((p.x+8)/16,(p.y+1.6)/3.2,(p.z+.15)/4)
            points = [norm(v.co) for v in f.verts]
            coords = [(p[a],p[b]) for p in points]
        for l,(u,v) in zip(f.loops,coords):
            l[uv].uv = (x+w*max(0,min(u,1)),y+h*max(0,min(v,1)))
        f.smooth = True
    for e in bm.edges:
        e.smooth = e.is_manifold and e.calc_face_angle(0) < radians(44)

# Doors sharing a travel direction are batched. B uses the common A shell,
# door leaves and running gear but its own windows, 48-seat saloon and end walls.
groups = defaultdict(list)
pivots = {}
for obj in source:
    n = obj.name
    trailer = n.startswith('B ')
    name = n.removeprefix("B ")
    if name.startswith(('Contoured','Bench frames','• End windows')):
        part = 'InteriorB' if trailer else 'InteriorA'
        ratio = .135 if name.startswith('Contoured') else .207
    elif trailer:
        continue
    elif name.startswith(('Cab and','Windscreens')):
        part = 'InteriorA'
        ratio = .48 if name.startswith('Cab') else .33
    elif name.startswith('Slide'):
        part = 'Doors'+('L' if 'Left' in name else 'R')+('F' if obj['slide_X_m'] > 0 else 'R')
        ratio = .43
    elif name.startswith(('T1','T2')):
        part = 'Truck' + name[1]
        pivot = Vector((5.4864 if name.startswith("T2") else -5.4864,0, .4318))
        ratio = .15
        if 'Wheelset' in name:
            part += 'Axle'+name[-1]
            pivot.x += 1.0414 if name.endswith("2") else -1.0414
            ratio = .16
        pivots[part] = pivot
    elif name.startswith('Coupler'):
        sign = -1 if name.endswith('-1') else 1
        part = 'LinkR' if sign < 0 else 'LinkF'
        pivots[part] = Vector((sign*7.24, 0, .771525))
        ratio = .28
    elif name.startswith(('Ceiling', 'Centre')):
        part = 'Fixtures'
        ratio = .19
    elif name.startswith(('Underframe','Air tanks','Undersill')):
        part = 'Underfloor'
        ratio = .17 if name.startswith('Air tanks') else .13
    else:
        part = 'Body'
        ratio = next((r for k,r in [('A •',.23),('Side',.22),('Lamps',.175),('Roof',.17),('Storm',.32)] if name.startswith(k)), .17)
    bm = simplify(obj,ratio)
    bm.transform(Matrix.Translation((PITCH if trailer else 0,0,0)) @ obj.matrix_world)
    cleanup(bm,name)
    if name == "Cab and controls • 1":
        # Separate only the hinged panel, window trim and handle. Keep the
        # longitudinal wall, driver's seat and instrument stand stationary.
        door = bm.copy()
        for mesh, moving in [(bm,False),(door,True)]:
            discard = []
            for seed in mesh.verts:
                if seed.tag: continue
                group = [seed]
                seed.tag = True
                for v in group:
                    for edge in v.link_edges:
                        adj = edge.other_vert(v)
                        if not adj.tag:
                            adj.tag = True
                            group.append(adj)
                if (max(v.co.x for v in group)<6.52) != moving:
                    discard.extend(group)
            bmesh.ops.delete(mesh,geom=discard,context='VERTS')
        pivots['CabDoor'] = Vector((6.443,-1.19,0))
        remap(door,obj)
        door.transform(TURN @ Matrix.Translation(-pivots['CabDoor']))
        panel = bpy.data.meshes.new('Panel')
        door.to_mesh(panel)
        door.free()
        groups['CabDoor'].append(panel)
    remap(bm,obj)
    bm.transform(TURN @ Matrix.Translation(-pivots.get(part,Vector())))
    me = bpy.data.meshes.new('Part')
    bm.to_mesh(me)
    bm.free()
    groups[part].append(me)

meshes = {}
for part, pieces in groups.items():
    bm = bmesh.new()
    for me in pieces:
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    bmesh.ops.triangulate(bm,faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.normal_update()
    me = bpy.data.meshes.new('R62A_'+part)
    me.materials.append(steel)
    if any(f.material_index==1 for f in bm.faces):
        me.materials.append(glass)
    bm.to_mesh(me)
    bm.free()
    assert not me.validate(verbose=True), part
    me.update()
    meshes[part] = me
    print("MESH",part,len(me.loop_triangles),flush=True)

def node(name, parent=None, mesh=None, pos=Vector()):
    ob = bpy.data.objects.new(name,mesh)
    out.objects.link(ob)
    ob.parent = parent
    ob.location = TURN @ pos
    return ob

for obj in list(scene.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
cars = {}
for letter in 'AB':
    root = node('Car'+letter, pos=Vector((0 if letter=='A' else -PITCH,0,0)))
    parts = {}
    for part, me in meshes.items():
        if part == 'CabDoor' and letter == 'B': continue
        if part.startswith('Interior') and part[-1]!=letter: continue
        parent = part[:6] if 'Axle' in part else ''
        pos = pivots.get(part,Vector()) - pivots.get(parent,Vector())
        parts[part] = node(letter+'_'+part,parts.get(parent,root),me,pos)
    cars[letter] = [o.name for o in parts.values()]
bpy.context.view_layer.update()
bpy.context.preferences.filepaths.save_version=0
# Show the two templates together in a clean, material-preview viewport.
for c in list(scene.collection.children):
    if c != out:
        scene.collection.children.unlink(c)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type != 'VIEW_3D': continue
        space = area.spaces.active
        space.region_3d.view_location = (0, -PITCH/2, 1.75)
        space.region_3d.view_distance = 34.0
        space.region_3d.view_rotation = Vector((-.87,-1,-.32)).to_track_quat('-Z','Y')
        space.region_3d.view_perspective = 'PERSP'
        space.shading.type = 'MATERIAL'
        space.shading.use_scene_world = False
        space.shading.use_scene_lights = False
        space.overlay.show_overlays = False
for ob in scene.objects: ob.select_set(False)
bpy.context.view_layer.objects.active = bpy.data.objects['A_Body']
for im in bpy.data.images:
    if im.name.startswith('R62A_'): im.pack()
bpy.data.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=str(work/"R62A_Game.blend"),compress=True,copy=True)
for letter, names in cars.items():
    stats = mesh_stats.run(objects=names, budget="pc")
    qa = qa_check.run(objects=names,profile="game")
    (work/f"game_{letter}.json").write_text(json.dumps(dict(stats=stats,qa=qa),indent=2))
    print(letter,stats['total_tris'],stats['draw_calls_est'],len(qa['errors']),qa['errors'][:20],qa['warnings'][:5],flush=True)
    if not qa['pass']:
        raise RuntimeError(f'QA failed for {letter}')
glb = work / "r62a.glb"
assert bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',export_animations=False,
        export_tangents=False,export_cameras=False,export_lights=False,export_yup=True,
        export_image_format='AUTO',export_keep_originals=False)=={'FINISHED'}
print("GLB",glb,glb.stat().st_size)
