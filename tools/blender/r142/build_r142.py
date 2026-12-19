"""Build the Bombardier R142 A/B sources and three Godot mesh tiers."""
import argparse
import math
from pathlib import Path
import sys

import bmesh
import bpy

HERE = Path(__file__).parent
sys.path.insert(0,str(HERE))
sys.path.insert(0,str(HERE.parent/"r211"))
from build_r211 import box, cyl, mat
from r211_export import pack_meshes, route_material_uvs, slide_pivot

import r142_geometry as g
import r142_detail as detail
import r142_detail_art as detail_art
import r142_surface as surface


def _side_frames(kind,tier,p):
    steps = 7 if tier=="near" else 4 if tier=="mid" else 2
    for side in (-1,1):
        for i,(y,z,w,h,opening) in enumerate(g.windows(kind,side),1):
            tag = f"R142_Window_{side:+d}_{i}"
            shape = g.rounded(y,z,w,h,.091,steps)
            gasket_inner = g.rounded(y,z,w-.054,h-.054,.069,steps)
            sash = g.rounded(y,z,w+.023,h+.024,.106,steps)
            g.ring(tag+"_Sash",sash,shape,lambda yy,zz:(side*(g.SIDE+.0007),yy,zz),p["trim"],.010)
            g.ring(tag+"_Gasket",shape,gasket_inner,lambda yy,zz:(side*(g.SIDE-.014),yy,zz),p["seal"],.021)
            g.lens(tag+"_Glass",gasket_inner,lambda yy,zz:(side*(g.SIDE-.027),yy,zz),p["glass"])
            if tier!="far":
                g.ring(tag+"_Interior_Frame",g.rounded(y,z,w+.061,h+.061,.113,steps),
                       g.rounded(y,z,w-.028,h-.028,.081,steps),
                       lambda yy,zz:(side*(g.INNER_X-.009),yy,zz),p["wall"],.019)
            if opening:
                box(tag+"_Transom",(side*(g.SIDE-.015),y,z+.207),(.035,w-.041,.038),p["trim"],.005 if tier=="near" else 0)


def _door_leaves(kind,tier,p):
    steps = 6 if tier=="near" else 4 if tier=="mid" else 2
    leaf_width = (g.DOOR_WIDTH-.006)*.5
    bottom,top = g.FLOOR+.005,g.DOOR_TOP-.012
    for side,letter in ((-1,"L"),(1,"R")):
        for index,y in enumerate(reversed(g.DOORS[kind][side]),1):
            tag = f"R142_Bay_{letter}_{index:02d}"
            outer = g.rounded(y,g.FLOOR+g.DOOR_HEIGHT*.5,g.DOOR_WIDTH+.033,g.DOOR_HEIGHT+.035,
                               (.085,.085,.029,.029),steps)
            mouth = g.doorway(y,steps)
            g.ring(tag+"_Sash",outer,mouth,lambda yy,zz:(side*(g.SIDE-.0007),yy,zz),p["trim"],.008)
            if tier!="far":
                in_outer = g.rounded(y,g.FLOOR+g.DOOR_HEIGHT*.5,g.DOOR_WIDTH+.040,g.DOOR_HEIGHT+.040,
                                     (.090,.090,.034,.034),steps)
                g.ring(tag+"_Inner_Jamb",in_outer,mouth,lambda yy,zz:(side*(g.INNER_X-.006),yy,zz),p["wall"],.015)
                for k in (-1,1):
                    box(tag+f"_Jamb_Seal_{k:+d}",(side*1.286,y+k*(g.DOOR_WIDTH*.5+.011),2.087),
                        (.061,.018,1.872),p["seal"])
            width = g.THRESHOLD_X-1.228
            box(tag+"_Threshold",(side*(1.228+width*.50),y,g.FLOOR-.019),(width,g.DOOR_WIDTH,.038),
                p["trim"])
            if tier=="near":
                box(tag+"_Warning_Tread",(side*1.225,y,g.FLOOR+.0017),(.035,g.DOOR_WIDTH-.040,.0034),p["warning"])
            if tier!="far":
                light_y = y+.729
                box("Door_Status_Housing",(side*1.329,light_y,2.986),(.014,.064,.043),p["trim"],.008)
                box("Door_Status_Segment",(side*1.338,light_y,2.986),(.008,.028,.022),p["dark"],.004)
            for direction,code in ((1,"F"),(-1,"R")):
                center = y + direction * (leaf_width+.006)*.5
                pivot = None
                if tier=="near":
                    pivot = bpy.data.objects.new(f"Door_{letter}_{index:02d}_{code}",None)
                    bpy.context.collection.objects.link(pivot)
                    pivot.location.y = center
                    pivot["travel_m"] = g.DOOR_TRAVEL
                    pivot["godot_z_sign"] = -direction
                outline = g.rounded(center,(bottom+top)*.50,leaf_width,top-bottom,.021,steps)
                cut = g.rounded(center,2.562,.379,.941,.086,steps)
                insert = g.rounded(center,2.562,.342,.899,.071,steps)
                locx = side*1.294
                leaf = g.panel(tag+f"_Leaf_{code}",outline,[cut],lambda yy,zz:(locx,yy,zz),p["leaf"],.047)
                gasket = g.ring(tag+f"_Window_Seal_{code}",cut,insert,
                                lambda yy,zz:(locx,yy,zz),p["seal"],.054)
                pane = g.lens(tag+f"_Glass_{code}",insert,lambda yy,zz:(locx,yy,zz),p["glass"])
                seam = box(tag+f"_Leaf_Edge_{code}",(locx,center-direction*(leaf_width*.5-.004),2.081),
                           (.050,.010,1.877),p["seal"])
                parts = [leaf,gasket,pane,seam]
                if tier=="near":
                    for z,h in ((1.302,.162),(2.975,.031)):
                        parts.append(box(tag+f"_Inner_Plate_{code}_{z:.2f}",(locx-side*.021,center,z),
                                         (.008,leaf_width-.111,h),p["trim"],.006))
                    parts.extend(detail.door_leaf(side,center,box,p,p["detail_atlas"],p["detail_scuffs"]))
                    bpy.context.view_layer.update()
                    for obj in parts:
                        world = obj.matrix_world.copy()
                        obj.parent = pivot
                        obj.matrix_world = world


def _end_faces(kind,tier,p):
    steps = 7 if tier=="near" else 4 if tier=="mid" else 2
    for end in (-1,1):
        cab = kind=="A" and end>0
        place = (lambda x,z:(x,g.cab_y(x,z),z)) if cab else (lambda x,z:(x,g.END*end,z))
        holes = g.end_holes(cab,steps)
        slots = ((-.867,2.564,.563,1.048),(0,2.586,.473,.919),(.867,2.564,.563,1.048)) if cab else (
            (-.92,2.568,.443,.966),(-.216,2.568,.267,1.077),(.216,2.568,.267,1.077),(.92,2.568,.443,.966))
        if cab:
            holes = [holes[0],holes[2],holes[1]]
            for side in (-1,1):
                mask = [(side*x,z) for x,z in ((.41,2.07),(1.267,2.125),(1.305,2.98),(1.193,3.126),(.43,3.146))]
                pane = holes[0 if side==-1 else 2]
                g.panel(f"R142_Black_Windscreen_Brow_{side:+d}",mask,[pane],
                        lambda x,z:(x,g.cab_y(x,z)+.011,z),p["seal"],.012)
            door_skin = g.rounded(0,2.091,.817,1.888,.075,steps)
            g.panel("R142_Cab_Storm_Door",door_skin,[holes[1]],
                    lambda x,z:(x,g.cab_y(x,z)+.017,z),p["lower_bonnet"],.017)
        else:
            box("R142_End_Split",(0,end*(g.END+.007),2.089),(.022,.016,1.886),p["seal"])
            for side in (-1,1):
                box("R142_End_Door_Reveal",(side*.419,end*(g.END+.009),2.144),(.022,.033,1.934),p["trim"])
        for i,(shape,(x,z,w,h)) in enumerate(zip(holes,slots),1):
            lens = g.rounded(x,z,w-.044,h-.045,.080,steps)
            g.ring(f"R142_End_{end:+d}_Window_{i}_Gasket",shape,lens,
                   lambda xx,zz:(xx,place(xx,zz)[1]+end*.007,zz),p["seal"],.017)
            g.lens(f"R142_End_{end:+d}_Window_{i}_Glass",lens,
                   lambda xx,zz:(xx,place(xx,zz)[1]-end*.032,zz),p["glass"])
        for side in (-1,1):
            for x in (side*.485,side*1.22):
                if tier!="far":
                    cyl("R142_End_Grab",(x,end*(g.END+.006),1.284),(x,end*(g.END+.006),2.107),
                        .014,p["trim"],vertices=10)
        _end_tread(end,p)
        if cab:
            _cab_lamps(tier,p)
        elif tier!="far":
            for side in (-1,1):
                _cord_curve(f"R142_Intercar_Guard_{end:+d}_{side:+d}",side*.58,side*1.14,
                            end*(g.END+.045),1.365,p["dark"],3)
    if kind=="A" and tier!="far":
        _cab_equipment(tier,p)


def _end_tread(end,p):
    for i,(width,z) in enumerate(((2.618,1.115),(2.596,1.069),(2.543,1.025))):
        box(f"R142_Anticlimber_{end:+d}_{i}",(0,end*(g.END+.005-i*.005),z),(width,.100,.039),
            p["trim"],.007)


def _cord_curve(name,left,right,y,z,material,segments=5):
    curve = [(left+(right-left)*i/segments,y+.029*math.sin(math.pi*i/segments),
              z-.145*math.sin(math.pi*i/segments)) for i in range(segments+1)]
    for i,(a,b) in enumerate(zip(curve,curve[1:]),1):
        cyl(f"{name}_{i}",a,b,.012,material,vertices=8)


def _cab_lamps(tier,p):
    steps = 8 if tier=="near" else 4 if tier=="mid" else 3
    for side in (-1,1):
        lens_x = side*.895
        visor = g.rounded(lens_x,1.692,.499,.682,.107,steps)
        g.panel(f"R142_Cab_Tail_Lamp_Carrier_{side:+d}",visor,[],
                lambda x,z:(x,g.cab_y(x,z)+.016,z),p["lamp_back"],.025)
        for name,z,m in (("Headlight",1.518,p["headlight"]),("Marker",1.832,p["marker"])):
            y = g.cab_y(lens_x,z)
            cyl(f"R142_Cab_{name}_Steel_Cup",(lens_x,y+.021,z),(lens_x,y+.074,z),.109,p["trim"],vertices=20)
            cyl(f"R142_Cab_{name}_Lens",(lens_x,y+.072,z),(lens_x,y+.079,z),.085,m,vertices=20)
        if tier=="near":
            u0,u1 = side*.867-.231,side*.867+.088
            z0,z1 = 2.170,2.666
            cyl("R142_Wiper_Arm",(u0,g.cab_y(u0,z0)+.036,z0),(u1,g.cab_y(u1,z1)+.052,z1),
                .013,p["seal"],vertices=8)
            cyl("R142_Wiper_Blade",(u1,g.cab_y(u1,z1)+.058,z1-.143),(u1,g.cab_y(u1,z1)+.058,z1+.171),
                .011,p["seal"],vertices=8)
    if tier!="far":
        for i,z in enumerate((1.764,2.059,2.358),1):
            _cord_curve(f"R142_Storm_Safety_Chain_{i}",-.49,.49,g.END+.065,z,p["dark"])
    if p.get("route"):
        width,bottom,top = .330,3.241,3.571
        y = g.END+.012
        g.quad("R142_Front_Route_Atlas",[(width*.5,y,bottom),(-width*.5,y,bottom),
                (-width*.5,y,top),(width*.5,y,top)],p["route"])


def _cab_equipment(tier,p):
    # Observable shelf and padded seat silhouette behind the driver's left windscreen.
    x = -.816
    box("R142_Driver_Console_Shelf",(x,7.286,1.996),(.735,.427,.126),p["dark"],.035)
    box("R142_Driver_Seat_Base",(x,6.808,1.579),(.424,.400,.104),p["cab_seat"],.045)
    box("R142_Driver_Backrest",(x,6.613,1.870),(.454,.099,.457),p["cab_seat"],.043)
    cyl("R142_Driver_Seat_Pedestal",(x,6.808,g.FLOOR),(x,6.808,1.516),.053,p["trim"],vertices=12)
    if tier=="near":
        box("R142_Driver_Gauge_Bezel",(x,7.384,2.103),(.449,.143,.078),p["dark"],.016)
        for dx in (-.134,-.067,0,.067,.134):
            box("R142_Discrete_Driver_Switch",(x+dx,7.133,2.068),(.034,.033,.016),p["trim"],.004)


def _serials_and_led(kind,p):
    if not p.get("serial"):
        return
    for side in (-1,1):
        mirrors = -1 if kind=="B" and side==-1 else 1
        for anchor in (-6.504,5.847):
            y = mirrors*anchor
            if any(abs(y-d)<g.DOOR_WIDTH*.5+.18 for d in g.DOORS[kind][side]):
                y -= mirrors*.20
            ux = side*(g.SIDE+.004)
            g.quad("Car_Number",[(ux,y-side*.207,2.902),(ux,y+side*.207,2.902),
                                 (ux,y+side*.207,3.056),(ux,y-side*.207,3.056)],p["serial"])
        y = mirrors*2.00
        x = side*(g.SIDE-.039)
        z,h,w = 2.820,.139,1.207
        g.quad("R142_Side_Amber_Atlas",[(x,y-side*w*.5,z-h*.5),(x,y+side*w*.5,z-h*.5),
                                      (x,y+side*w*.5,z+h*.5),(x,y-side*w*.5,z+h*.5)],p["display"])
        box("R142_Side_Destination_Housing",(x-side*.012,y,z),(.020,w+.015,h+.019),p["dark"],.006)
    y = -g.END+.031
    g.quad("R142_Saloon_Amber_Atlas",[(.49,y,3.061),(-.49,y,3.061),(-.49,y,3.210),(.49,y,3.210)],p["display"])


def _roof_and_floor(kind,tier,p):
    if tier!="far":
        floor = box("R142_Speckled_Walk_Floor",(0,0,g.FLOOR-.055),(2.614,2*g.END-.035,.11),
                    p["floor"],.010)
        surface.uv_planar(floor,0,1,.98,.98)
        g.cabin_liner(kind,p["wall"])
        profile = [(-g.INNER_X,g.LOW_CEILING),(-.852,g.HIGH_CEILING-.013),
                   (.852,g.HIGH_CEILING-.013),(g.INNER_X,g.LOW_CEILING)]
        for i,((x0,z0),(x1,z1)) in enumerate(zip(profile,profile[1:])):
            g.panel(f"R142_Saloon_Top_{i}",[(x0,-g.END+.035),(x1,-g.END+.035),
                     (x1,g.END-.088),(x0,g.END-.088)],[],
                    lambda x,y:(x,y,z0+(z1-z0)*(x-x0)/(x1-x0)),p["wall"],.018)
    roofline = 3.532
    for end in (-1,1):
        box("R142_Roof_Air_Conditioner",(0,end*5.40,roofline),
            (1.486,1.272,.156),p["roof"],.016 if tier!="far" else 0)
        if tier=="near":
            for side in (-1,1):
                for i in range(5):
                    box("R142_Roof_Air_Slot",(side*.466,end*5.40+(i-2)*.172,roofline+.076),
                        (.456,.032,.008),p["seal"])


def _collect_modules(kind,tier):
    import r142_running
    r142_running.build(kind,tier,box,cyl,mat)
    if tier!="far":
        import r142_saloon
        r142_saloon.build(kind,tier,g.DOORS[kind],box,cyl,mat)


def _build_scene(kind,tier):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.unit_settings.system = "METRIC"
    s.unit_settings.scale_length = 1.0
    s.name = "Bombardier R142 "+kind+" "+tier
    s["coupling_pitch_m"] = g.PITCH
    s["truck_centers_m"] = g.TRUCK * 2
    s["truck_wheelbase_m"] = g.WHEELBASE
    s["rail_to_floor_m"] = g.FLOOR
    s["rail_to_crown_m"] = g.CROWN
    s["side_door_clear_m"] = g.DOOR_WIDTH
    s["door_center_method"] = "Scaled NYCT side elevation; side symmetry from NYCT seating study."
    s["door_center_godot_z_left_m"] = [-x for x in reversed(g.DOORS[kind][-1])]
    s["door_center_godot_z_right_m"] = [-x for x in reversed(g.DOORS[kind][1])]
    steel,floor = surface.finish(mat,tier)
    p = {
        "steel":steel,"floor":floor,
        "bonnet":surface.bonnet_finish(mat,g.BASE,g.CROWN) if kind=="A" else steel,
        "lower_bonnet":mat("R142 Bonnet Brushed Door",(.56,.57,.566,1),metal=1,rough=.39),
        "trim":mat("R142 Stainless Trim",(.62,.640,.651,1),metal=1,rough=.30),
        "leaf":mat("R142 Stainless Door Sheet",(.662,.673,.688,1),metal=1,rough=.32),
        "seal":mat("R142 Black EPDM",(.026,.028,.027,1),rough=.56),
        "glass":mat("R142 Passenger Glazing",(.134,.184,.174,1 if tier=="far" else .23),rough=.17),
        "wall":mat("R142 Ivory Passenger Liner",(.663,.677,.626,1),rough=.45),
        "dark":mat("R142 Dark Mechanism",(.063,.074,.072,1),rough=.62),
        "warning":mat("R142 Threshold Yellow",(.782,.509,.027,1),rough=.54),
        "headlight":mat("R142 Clear Headlamp",(.89,.92,.89,1),rough=.27,emission=1.8),
        "marker":mat("R142 Red Marker Lens",(.263,.039,.037,1),rough=.31),
        "lamp_back":mat("R142 Bronze Marker Bezel",(.354,.174,.149,1),metal=1,rough=.41),
        "roof":mat("R142 Dark Roof Casings",(.251,.265,.266,1),metal=.66,rough=.53),
        "cab_seat":mat("R142 Operator Seat Vinyl",(.046,.057,.061,1),rough=.53),
    }
    if tier!="far":
        p["serial"],p["display"],p["route"] = surface.signs(mat,kind)
    if tier=="near":
        p["detail_atlas"] = detail_art.atlas_material(mat)
        p["detail_scuffs"] = detail_art.scuff_material(mat)
        floor.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .31
    g.skin(kind,tier,p["steel"],p["bonnet"])
    _roof_and_floor(kind,tier,p)
    _side_frames(kind,tier,p)
    _door_leaves(kind,tier,p)
    _end_faces(kind,tier,p)
    _serials_and_led(kind,p)
    _collect_modules(kind,tier)
    if tier=="near":
        detail.outside(kind,box,cyl,mat,p,p["detail_atlas"],p["detail_scuffs"])
        detail.inside(kind,box,cyl,mat,p,p["detail_atlas"])
    return list(s.objects)


def _export(path, parts, tier):
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    groups = {name:[] for name in ("Carbody","Glazing","Door_Status","Serial_Plates","Front","Rear")}
    leaf_parts = {part:[] for part in parts if part.type=="EMPTY" and "travel_m" in part}
    for obj in parts:
        if obj.type!="MESH":
            continue
        pivot = slide_pivot(obj)
        if pivot:
            leaf_parts[pivot].append(obj)
        elif obj.name.startswith("Truck_Front_"):
            groups["Front"].append(obj)
        elif obj.name.startswith("Truck_Rear_"):
            groups["Rear"].append(obj)
        elif obj.name.startswith("Car_Number"):
            groups["Serial_Plates"].append(obj)
        elif obj.name.startswith("Door_Status_Segment"):
            groups["Door_Status"].append(obj)
        elif obj.data.materials and all(m.diffuse_color[3] < .99 for m in obj.data.materials):
            groups["Glazing"].append(obj)
        else:
            groups["Carbody"].append(obj)
    exports = [pack_meshes(name,groups[name],graph,canonical_uv=True)
               for name in ("Carbody","Glazing","Door_Status","Serial_Plates")]
    for end,along in (("Front",g.TRUCK),("Rear",-g.TRUCK)):
        truck = bpy.data.objects.new("Truck_"+end,None)
        bpy.context.collection.objects.link(truck)
        truck.location.y = along
        bpy.context.view_layer.update()
        mesh = pack_meshes(truck.name+"_Mesh",groups[end],graph,truck,True)
        exports.extend((truck,mesh))
    for leaf,objects in leaf_parts.items():
        exports.extend((leaf,pack_meshes(leaf.name+"_Mesh",objects,graph,leaf,True)))
    route_material_uvs(exports)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in exports:
        if obj:
            obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,
                              export_yup=True,export_extras=True,export_animations=False,
                              export_cameras=False,export_lights=False,export_normals=True)


def _confirm_shell(parts):
    graph = bpy.context.evaluated_depsgraph_get()
    shell = next(o for o in parts if o.name=="R142_Welded_Stainless_Carbody")
    evaluated = shell.evaluated_get(graph)
    mesh = evaluated.to_mesh()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    open_edges = sum(not e.is_manifold or not e.is_contiguous for e in bm.edges)
    degenerate = sum(f.calc_area()<1e-10 for f in bm.faces)
    unvisited = set(bm.verts)
    islands = 0
    while unvisited:
        stack = [unvisited.pop()]
        islands += 1
        while stack:
            vertex = stack.pop()
            for edge in vertex.link_edges:
                other = edge.other_vert(vertex)
                if other in unvisited:
                    unvisited.remove(other)
                    stack.append(other)
    bm.free()
    evaluated.to_mesh_clear()
    assert (islands,open_edges,degenerate) == (1,0,0),(islands,open_edges,degenerate)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    parser.add_argument("--source",type=Path)
    parser.add_argument("--kind",choices=("A","B"))
    parser.add_argument("--tier",choices=("near","mid","far"))
    options = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    options.output.mkdir(parents=True,exist_ok=True)
    if options.source:
        options.source.mkdir(parents=True,exist_ok=True)
    for kind in (options.kind,) if options.kind else ("A","B"):
        stem = "r142-"+("cab" if kind=="A" else "intermediate")
        for tier in (options.tier,) if options.tier else ("near","mid","far"):
            parts = _build_scene(kind,tier)
            bpy.context.view_layer.update()
            _confirm_shell(parts)
            if options.source and tier=="near":
                bpy.context.preferences.filepaths.save_version = 0
                bpy.ops.wm.save_as_mainfile(filepath=str(options.source/(stem+".blend")),compress=True)
            suffix = {"near":"","mid":"-mid","far":"-lod"}[tier]
            _export(options.output/(stem+suffix+".glb"),parts,tier)
            print("R142",kind,tier,len(parts),"source objects; welded shell manifold",flush=True)
    surface.create_serial_textures(options.output)


if __name__=="__main__":
    main()
