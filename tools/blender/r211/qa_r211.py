"""Run GLB QA: python3 qa_r211.py [asset-directory].

Run native QA as well: Blender -b -t 1 --python-exit-code 1
    -P qa_r211.py -- --native [asset-directory]
No rendering, modifications, import or export. Native ray checks use only the
saved files; GLB checks decode the actual exported accessors and coordinates.
"""

import argparse
from collections import Counter, defaultdict
import json
from math import isfinite, sqrt
from pathlib import Path
import re
import struct
import sys

STEMS = {'A':'r211a-cab', 'B':'r211a-intermediate'}
CENTERS = {'A':(6.0902,1.7722,-2.5458,-6.8638), 'B':(6.7678,2.2560,-2.2558,-6.7677)}
PITCH = 18.4404
TRUCK = 6.7945
FLOOR = 1.1557
HEIGHT = 3.6652
DOOR_WIDTH = 1.4732
DOOR_TOP = FLOOR+1.905
SLIDE = .744
PIVOT = re.compile(r'^Door_([LR])_(0[1-4])_([FR])$')
MAGIC = 0x46546C67
JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942
COMPONENT = {5121:'B',5123:'H',5125:'I',5126:'f'}
ARITY = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}


def almost(a,b,epsilon=1e-4):
    return abs(a-b)<=epsilon


def bounds(points):
    return tuple((min(p[axis] for p in points),max(p[axis] for p in points)) for axis in range(3))


def scale_area(a,b,c):
    ux,uy,uz=b[0]-a[0],b[1]-a[1],b[2]-a[2]
    vx,vy,vz=c[0]-a[0],c[1]-a[1],c[2]-a[2]
    return (uy*vz-uz*vy)**2+(uz*vx-ux*vz)**2+(ux*vy-uy*vx)**2


class Glb:
    def __init__(self,path):
        blob=path.read_bytes()
        magic,version,length=struct.unpack_from('<III',blob)
        assert magic==MAGIC and version==2 and length==len(blob),path
        cursor=12
        chunks={}
        while cursor<length:
            size,kind=struct.unpack_from('<II',blob,cursor)
            chunks[kind]=memoryview(blob)[cursor+8:cursor+8+size]
            cursor+=size+8
        self.doc=json.loads(chunks[JSON_CHUNK].tobytes())
        self.binary=chunks[BIN_CHUNK]
        self._arrays={}

    def read(self,index):
        if index in self._arrays:
            return self._arrays[index]
        doc=self.doc
        accessor=doc['accessors'][index]
        view=doc['bufferViews'][accessor['bufferView']]
        assert view['buffer']==0 and 'sparse' not in accessor
        codec=struct.Struct('<'+COMPONENT[accessor['componentType']]*ARITY[accessor['type']])
        stride=view.get('byteStride',codec.size)
        count=accessor['count']
        start=view.get('byteOffset',0)+accessor.get('byteOffset',0)
        end=start+stride*(count-1)+codec.size
        assert end<=view.get('byteOffset',0)+view['byteLength']<=len(self.binary)
        if stride==codec.size:
            stream=list(codec.iter_unpack(self.binary[start:end]))
        else:
            stream=[codec.unpack_from(self.binary,start+stride*i) for i in range(count)]
        if accessor['type']=='SCALAR':
            stream=[v[0] for v in stream]
        self._arrays[index]=stream
        return stream

    def instances(self):
        scene=self.doc['scenes'][self.doc.get('scene',0)]
        def visit(index,parent_offset,door=None):
            node=self.doc['nodes'][index]
            name=node.get('name','')
            # This asset is authored as translation-only pivots with baked rigid transforms.
            assert 'rotation' not in node and 'matrix' not in node and 'scale' not in node,(name,node)
            here=tuple(a+b for a,b in zip(parent_offset,node.get('translation',(0.,0.,0.))))
            door=name if PIVOT.fullmatch(name) else door
            if 'mesh' in node:
                yield name,here,self.doc['meshes'][node['mesh']]['primitives'],door
            for child in node.get('children',[]):
                yield from visit(child,here,door)
        for index in scene['nodes']:
            yield from visit(index,(0.,0.,0.))


def test_glb(path,kind):
    glb=Glb(path)
    doc=glb.doc
    nodes={n['name']:n for n in doc['nodes']}
    mats={m['name']:m for m in doc['materials']}
    scene=doc['scenes'][doc.get('scene',0)]
    assert almost(scene['extras']['coupling_pitch_m'],PITCH)
    assert almost(scene['extras']['truck_centers_m'],2*TRUCK)
    assert almost(scene['extras']['rail_to_floor_m'],FLOOR)
    assert almost(scene['extras']['rail_to_crown_m'],HEIGHT)
    assert all(not image.get('uri') and 'bufferView' in image for image in doc.get('images',[]))
    assert not doc.get('animations') and not doc.get('skins')
    for key in ('Carbody','Door_Status','Glazing','Truck_Front','Truck_Rear'):
        assert key in nodes,key
    assert almost(nodes['Truck_Front']['translation'][2],-TRUCK)
    assert almost(nodes['Truck_Rear']['translation'][2],TRUCK)
    assert all(PIVOT.fullmatch(name) is None for name in ('Carbody','Door_Status','Glazing'))
    assert len([n for n in nodes if PIVOT.fullmatch(n)])==16
    is_through='pilot_gangway_geometry' in scene['extras']
    cab_glass='Cab_Laminated_Smoke' if 'Cab_Laminated_Smoke' in mats else 'End_Glass'
    glazing=('Smoked_Glazing',) if is_through and kind=='B' else ('Smoked_Glazing',cab_glass)
    for name in glazing:
        assert mats[name]['alphaMode']=='BLEND',(name,mats[name])
    if is_through:
        atlas_labels=[m for n,m in mats.items() if n.startswith('R211T_Sign_')]
        lettering=atlas_labels or [m for n,m in mats.items() if n.startswith('Text_')]
        assert len(lettering)>=(2 if atlas_labels else (7 if kind=='A' else 5))
        assert all('baseColorTexture' in m['pbrMetallicRoughness'] for m in lettering)
    if 'body_skin_topology' in scene['extras']:
        body_pbr=mats['R211T_Brushed_Stainless']
        assert 'baseColorTexture' in body_pbr['pbrMetallicRoughness']
        assert 'metallicRoughnessTexture' in body_pbr['pbrMetallicRoughness']
        assert 'normalTexture' in body_pbr
        assert 'baseColorTexture' in mats['R211T_Leaf_Opaque_Atlas']['pbrMetallicRoughness']
        for leaf_name,leaf in nodes.items():
            if PIVOT.fullmatch(leaf_name):
                mesh_index=doc['nodes'][leaf['children'][0]]['mesh']
                assert len(doc['meshes'][mesh_index]['primitives'])==2,leaf_name
    assert mats['R211 LED Diffuser']['extensions']['KHR_materials_emissive_strength']['emissiveStrength']>1.0
    assert 'baseColorTexture' in mats['Saloon_Floor']['pbrMetallicRoughness']
    nodes_and_materials=[]
    all_points=[]
    door_points=defaultdict(list)
    nose_points=[]
    degenerate=Counter()
    triangles=0
    primitive_count=0
    near_vertices=0
    for name,offset,primitives,door in glb.instances():
        for p in primitives:
            primitive_count+=1
            assert p.get('mode',4)==4
            attrs=p['attributes']
            pos=glb.read(attrs['POSITION'])
            normals=glb.read(attrs['NORMAL'])
            assert len(pos)==len(normals) and all(all(isfinite(n) for n in v) for v in pos)
            assert all(.97<=sum(n*n for n in v)<=1.03 for v in normals),(name,'normal length')
            record=doc['materials'][p['material']]
            material=record['name']
            if 'body_skin_topology' in scene['extras'] and material in {
                'R211T_Brushed_Stainless','R211T_Sign_display','R211T_Sign_print',
                'Saloon_Floor','R211T_Leaf_Opaque_Atlas',
            }:
                pbr=record['pbrMetallicRoughness']
                for binding in (pbr.get('baseColorTexture'),pbr.get('metallicRoughnessTexture'),
                                record.get('normalTexture'),record.get('emissiveTexture')):
                    if binding:
                        assert binding.get('texCoord',0)==0,(name,material,binding)
                uv=glb.read(attrs['TEXCOORD_0'])
                spread=bounds([(*point,0.0) for point in uv])
                assert all(high-low>.01 for low,high in spread[:2]),(name,material,spread)
            nodes_and_materials.append((name,material))
            ixs=glb.read(p['indices']) if 'indices' in p else range(len(pos))
            assert len(ixs)%3==0 and 0<=min(ixs)<=max(ixs)<len(pos)
            world=[tuple(a+b for a,b in zip(v,offset)) for v in pos]
            all_points.extend(world)
            near_vertices+=len(pos)
            if door:
                door_points[door].extend(world)
            if material == 'Cab_Deep_Blue':
                nose_points.extend(world)
            triangles+=len(ixs)//3
            for i,j,k in zip(ixs[::3],ixs[1::3],ixs[2::3]):
                if scale_area(pos[i],pos[j],pos[k])<1e-20:
                    degenerate[(name,material)]+=1
    extent=bounds(all_points)
    nose_span=bounds(nose_points)[2] if nose_points else None
    if kind=='A':
        assert nose_span is not None and nose_span[1]<-8.88,nose_span
    else:
        assert nose_span is None,nose_span
    assert almost(extent[0][1]-extent[0][0],3.048,.025),extent
    assert almost(extent[1][1],HEIGHT,.010) and -.035 < extent[1][0] < -.015,extent
    assert almost(extent[2][1]-extent[2][0],PITCH,.040),extent
    cases=[]
    for side,sign in [('L',-1),('R',1)]:
        for n,center in enumerate(CENTERS[kind],1):
            forward=f'Door_{side}_{n:02d}_F'
            rear=f'Door_{side}_{n:02d}_R'
            p,q=nodes[forward],nodes[rear]
            for leaf,direction in ((p,-1),(q,1)):
                assert leaf['extras']['godot_z_sign']==direction
                assert almost(leaf['extras']['travel_m'],SLIDE)
                assert len(leaf['children'])==1
            assert almost(-(p['translation'][2]+q['translation'][2])*.5,center)
            l,r=bounds(door_points[forward]),bounds(door_points[rear])
            assert l[0][0]*sign>1.30 and r[0][0]*sign>1.30
            closed_gap=r[2][0]-l[2][1]
            open_gap=closed_gap+2*SLIDE
            assert -.004<closed_gap<.020,(forward,closed_gap)
            assert open_gap>=DOOR_WIDTH-.006,(forward,open_gap)
            cases.append({'pair':f'{side}{n}','closed_gap_m':round(closed_gap,5),'open_gap_m':round(open_gap,5)})
    return {'file':path.name,'nodes':len(nodes),'meshes':len(doc['meshes']),'primitives':primitive_count,
            'triangles':triangles,'vertices':near_vertices,'materials':len(mats),'embedded_images':len(doc.get('images',[])),
            'extents_xyz':extent,'cab_blue_longitudinal_z':nose_span,'door_pairs':cases,
            'degenerate_triangles':sum(degenerate.values()),'degenerate_by_mesh_material':{str(k):v for k,v in degenerate.items()},
            'runtime_slots':{name:sum(k==name for k,_ in nodes_and_materials) for name in ('Carbody','Glazing','Door_Status')}}


def test_native(path,kind):
    import bmesh
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.open_mainfile(filepath=str(path),load_ui=False)
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    totals=Counter()
    defects=defaultdict(list)
    verts=[]
    polys=[]
    owners=[]
    door_meshes=defaultdict(list)
    by_side=defaultdict(list)
    for part in bpy.context.scene.objects:
        if part.type!='MESH':
            continue
        totals['objects']+=1
        raw_degenerate=sum(not isfinite(f.area) or f.area<1e-10 for f in part.data.polygons)
        if raw_degenerate:
            defects['original_degenerate_faces'].append((part.name,raw_degenerate))
        evaluated=part.evaluated_get(graph)
        mesh=evaluated.to_mesh()
        mesh.calc_loop_triangles()
        totals['triangles']+=len(mesh.loop_triangles)
        mesh_bm=bmesh.new()
        mesh_bm.from_mesh(mesh)
        bad_faces=sum(not isfinite(f.calc_area()) or f.calc_area()<1e-10 for f in mesh_bm.faces)
        if bad_faces:
            defects['evaluated_degenerate_faces'].append((part.name,bad_faces))
        bad_edges=sum(not e.is_manifold or not e.is_contiguous for e in mesh_bm.edges)
        if bad_edges:
            defects['open_or_winding_edges'].append((part.name,bad_edges))
        mesh_bm.free()
        root=part.parent
        while root is not None and not PIVOT.fullmatch(root.name):
            root=root.parent
        world=[evaluated.matrix_world @ v.co for v in mesh.vertices]
        if root is not None:
            door_meshes[root.name].append((world,[tuple(t.vertices) for t in mesh.loop_triangles],part.name))
            evaluated.to_mesh_clear()
            continue
        lo=len(verts)
        verts.extend(world)
        for tri in mesh.loop_triangles:
            polys.append(tuple(lo+i for i in tri.vertices))
            owners.append(part.name)
        evaluated.to_mesh_clear()
    assert len(door_meshes)==16
    stationary=BVHTree.FromPolygons(verts,polys,all_triangles=True)
    leaf_bvhs={}
    for pose in (0.,.50,1.):
        moving_verts=[]
        moving_polys=[]
        names=[]
        for name,meshes in door_meshes.items():
            root=bpy.data.objects[name]
            dy=-float(root['godot_z_sign'])*float(root['travel_m'])*pose
            for coords,tris,leaf_name in meshes:
                lo=len(moving_verts)
                moving_verts.extend([v+Vector((0,dy,0)) for v in coords])
                for tri in tris:
                    moving_polys.append(tuple(lo+i for i in tri))
                    names.append((name,leaf_name))
        leaf_bvhs[pose]=BVHTree.FromPolygons(moving_verts,moving_polys,all_triangles=True),names
    closed,closed_names=leaf_bvhs[0.]
    half,_=leaf_bvhs[.50]
    opened,open_names=leaf_bvhs[1.]
    half_samples=0
    half_misses=[]
    solid_samples=0
    open_samples=0
    static_hits=[]
    leaf_hits=[]
    closed_misses=[]
    closed_samples=0
    exposed_pockets=[]
    for side,sign in [('L',-1),('R',1)]:
        direction=Vector((-sign,0,0))
        for n,center in enumerate(CENTERS[kind],1):
            for offset in (-.699,-.55,-.28,0,.28,.55,.699):
                for z in (1.21,1.39,1.71,2.10,2.55,2.91,3.012):
                    origin=Vector((sign*1.65,center+offset,z))
                    opened_body=stationary.ray_cast(origin,direction,.84)
                    opened_door=opened.ray_cast(origin,direction,.84)
                    open_samples+=1
                    if opened_body[0] is not None:
                        static_hits.append((side,n,offset,z,owners[opened_body[2]]))
                    if opened_door[0] is not None:
                        leaf_hits.append((side,n,offset,z,open_names[opened_door[2]]))
            for offset in (-.61,-.32,.19,.56):
                for z in (1.29,1.62,2.53,2.94):
                    origin=Vector((sign*1.65,center+offset,z))
                    closed_samples+=1
                    hit=closed.ray_cast(origin,direction,.84)
                    if hit[0] is None:
                        closed_misses.append((side,n,offset,z))
            for offset in (-.60,-.48,-.22,.22,.48,.60):
                origin=Vector((sign*1.65,center+offset,1.34))
                half_samples+=1
                side_blocked=half.ray_cast(origin,direction,.84)[0] is not None
                if side_blocked != (abs(offset)>.40):
                    half_misses.append((side,n,offset))
            # At full throw a leaf should hide behind the interior liner, not slide in front of it.
            for offset in (-1.331,-.939,.939,1.331):
                for z in (1.32,1.63,2.24,2.72,2.97):
                    origin=Vector((sign*.65,center+offset,z))
                    wall=stationary.ray_cast(origin,-direction,.94)
                    door=opened.ray_cast(origin,-direction,.94)
                    if door[0] is not None and (wall[0] is None or door[3]+.002<wall[3]):
                        exposed_pockets.append((side,n,offset,z,open_names[door[2]][1],
                                                owners[wall[2]] if wall[0] is not None else 'open'))
            for offset in (-.89,.89):
                for z in (1.30,1.65,2.93,3.09):
                    origin=Vector((sign*1.65,center+offset,z))
                    hit=stationary.ray_cast(origin,direction,.48)
                    solid_samples+=1
                    if hit[0] is None:
                        by_side[side].append((n,offset,z))
    return {'file':path.name,**dict(totals),'defective_geometry':dict(defects),
            'open_rays':open_samples,'static_aperture_hits':static_hits,'open_leaf_aperture_hits':leaf_hits,
            'closed_rays':closed_samples,'closed_leaf_ray_misses':closed_misses,'half_travel_rays':half_samples,
            'half_travel_mismatches':half_misses,'adjacent_skin_rays':solid_samples,
            'adjacent_skin_misses':dict(by_side),'exposed_pocket_rays':len(exposed_pockets),
            'exposed_pocket_examples':exposed_pockets[:16]}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--native',action='store_true')
    parser.add_argument('--open-gangway',action='store_true')
    parser.add_argument('--strict',action='store_true',help='fail on degenerate geometry or broken door/skin probes')
    parser.add_argument('--require-hidden-pockets',action='store_true',help='also fail on sampled aisle-visible open trim')
    parser.add_argument('directory',type=Path,nargs='?',default=Path('/tmp/r211-qa'))
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:])
    failures=[]
    if args.require_hidden_pockets and not args.native:
        parser.error('--require-hidden-pockets needs --native')
    for kind,a_stem in STEMS.items():
        stem=a_stem.replace('r211a','r211t') if args.open_gangway else a_stem
        exported=test_glb(args.directory/(stem+'.glb'),kind)
        print(json.dumps(exported,sort_keys=True),flush=True)
        if args.strict and exported['degenerate_triangles']:
            failures.append(stem+': GLB contains degenerate triangles')
        if args.native:
            model=test_native(args.directory/(stem+'.blend'),kind)
            print(json.dumps(model,sort_keys=True),flush=True)
            if args.strict:
                for key in ('static_aperture_hits','open_leaf_aperture_hits','closed_leaf_ray_misses',
                            'half_travel_mismatches','adjacent_skin_misses'):
                    if model[key]: failures.append(stem+': '+key)
                for key in ('original_degenerate_faces','evaluated_degenerate_faces'):
                    if model['defective_geometry'].get(key): failures.append(stem+': '+key)
            if args.require_hidden_pockets and model['exposed_pocket_rays']:
                failures.append(stem+': open trim still visible from aisle')
    if failures:
        raise SystemExit('QA failures: '+'; '.join(failures))


if __name__=='__main__':
    main()
