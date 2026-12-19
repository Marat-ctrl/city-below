"""Model the closed-gangway R211A from dimensions in NYCT R34211."""
import importlib.util
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

END = 8.97
SIDE = 1.492
FLOOR = 1.1557
SILL = 1.09
SHOULDER = 3.255
DOOR_WIDTH = 1.4732
DOOR_TOP = FLOOR + 1.905
DOORS = {
    "A": (6.0902, 1.7722, -2.5458, -6.8638),
    "B": (6.7678, 2.2560, -2.2558, -6.7677),
}

def mat(name, rgba, metal=0, rough=.4, emission=0):
    material = bpy.data.materials.get(name)
    if material:
        return material
    color = tuple(rgba) if len(rgba) == 4 else (*rgba, 1.0)
    material = bpy.data.materials.new(name)
    material.diffuse_color = color
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color[:3], 1)
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Alpha"].default_value = color[3]
    if color[3] < 1:
        material.surface_render_method = "DITHERED"
    if emission:
        shader.inputs["Emission Color"].default_value = color
        shader.inputs["Emission Strength"].default_value = emission
    return material

def box(name, loc, dimensions, material, bevel=0):
    x,y,z=(length*.5 for length in dimensions)
    verts=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),
           (-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    part=mesh(name,verts,faces,material)
    part.location=loc
    if bevel:
        rounding = part.modifiers.new("Edge radius", "BEVEL")
        rounding.width = min(bevel, min(dimensions)*.44)
        rounding.segments = 2 if bevel < .015 else 3
        rounding.harden_normals = True
        normals = part.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return part

def cyl(name, a, b, radius, material, vertices=12):
    delta = Vector(b) - Vector(a)
    verts=[(radius*math.cos(i*math.tau/vertices),radius*math.sin(i*math.tau/vertices),z)
           for z in (-delta.length*.5,delta.length*.5) for i in range(vertices)]
    faces=[tuple(reversed(range(vertices))),tuple(range(vertices,2*vertices))]
    faces.extend((i,(i+1)%vertices,(i+1)%vertices+vertices,i+vertices)
                 for i in range(vertices))
    part=mesh(name,verts,faces,material)
    part.location=(Vector(a)+Vector(b))*.5
    part.rotation_euler=delta.to_track_quat("Z", "Y").to_euler()
    for face in part.data.polygons[2:]:
        face.use_smooth=True
    return part

def mesh(name, verts, faces, material, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    recalc = bmesh.new()
    recalc.from_mesh(data)
    bmesh.ops.recalc_face_normals(recalc, faces=recalc.faces)
    recalc.to_mesh(data)
    recalc.free()
    data.update()
    part = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(part)
    data.materials.append(material)
    if smooth:
        for face in data.polygons:
            face.use_smooth = True
    return part

def rounded(y, z, width, height, radius):
    corners = ((1,1,0),( -1,1,90),(-1,-1,180),(1,-1,270))
    outline = []
    for side, up, start in corners:
        corner_y = y + side * (width*.5 - radius)
        corner_z = z + up * (height*.5 - radius)
        for step in range(5):
            angle = math.radians(start + step*22.5)
            outline.append((corner_y+radius*math.cos(angle), corner_z+radius*math.sin(angle)))
    return outline

def surround(name, x, y, z, w, h, radius, border, depth, material, rectangular=False):
    outer = rounded(y,z,w,h,.001 if rectangular else radius)
    inner = rounded(y,z,w-2*border,h-2*border,max(.002,radius-border))
    n = len(outer)
    verts = [(layer,u,v) for layer in (x-depth*.5,x+depth*.5) for loop in (outer,inner) for u,v in loop]
    faces = []
    for i in range(n):
        j = (i+1) % n
        faces += [(i,j,n+j,n+i),(2*n+i,3*n+i,3*n+j,2*n+j),
                  (i,2*n+i,2*n+j,j),(n+i,n+j,3*n+j,3*n+i)]
    return mesh(name, verts, faces, material)

def pane(name, x, y, z, w, h, radius, material):
    outline = rounded(y,z,w,h,radius)
    n = len(outline)
    verts = [(layer,u,v) for layer in (x-.002,x+.002) for u,v in outline]
    faces = [tuple(reversed(range(n))),tuple(range(n,n*2))]
    faces += [(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    return mesh(name, verts, faces, material)

def wall_strip(name, sign, y0, y1, z0, z1, material):
    if y1-y0 > .002 and z1-z0 > .002:
        return box(name,(sign*(SIDE-.036),(y0+y1)/2,(z0+z1)/2),(.072,y1-y0,z1-z0),material)

def windows_for(kind, edges):
    windows=[]
    for lo,hi in zip(edges[1::2],edges[2::2]):
        span=hi-lo
        width=min(1.085,span-1.54)
        windows.append(((lo+hi)*.5,width,2.434,1.015,"Passenger"))
    for low,high,cab in [(-END,edges[0],False),(edges[-1],END,kind=="A")]:
        span=high-low
        # The end bays leave room behind the wall for a full open door leaf.
        start=low if low<0 else low+.745
        end=high-.745 if low<0 else high
        if cab:
            windows.append((8.106,.565,2.406,1.025,"Crew"))
        elif end-start>.51:
            windows.append(((start+end)*.5,min(.56,end-start-.15),2.434,.944,"Passenger"))
    return windows

def roof():
    half=[(0,3.6652),(.33,3.6644),(.65,3.661),(1.05,3.642),(1.30,3.592),
          (1.427,3.50),(1.485,3.36),(1.492,SHOULDER)]
    arch=[(-x,z) for x,z in reversed(half[1:])]+half
    n=len(arch)
    # A thin, closed metal section keeps the ceiling cavity open.
    cross=arch+[(x*.994,z-.033) for x,z in reversed(arch)]
    verts=[(x,y,z) for y in (-END,END) for x,z in cross]
    nn=len(cross)
    faces=[(i,(i+1)%nn,nn+(i+1)%nn,nn+i) for i in range(nn)]
    faces.extend((i,2*n-1-i,2*n-2-i,i+1) for i in range(n-1))
    faces.extend((nn+i,nn+i+1,nn+2*n-2-i,nn+2*n-1-i) for i in range(n-1))
    shell=mesh("Crowned_Roof",verts,faces,mat("Roof_Steel",(.36,.39,.42,1),.68,.37),True)
    for face in shell.data.polygons[nn:]:
        face.use_smooth=False
    for side in (-1,1):
        for x,z in ((.67,3.659),(.79,3.654),(1.20,3.606)):
            box("Roof_Longitudinal_Seam",(side*x,0,z),(.016,17.70,.008),mat("Roof_Seam",(.25,.28,.30,1),.6,.41),.005)
    for y in (-7.66,-3.3,1.08,5.46,8.35):
        box("Flush_Roof_Panel",(.00,y,3.657),(.63,.42,.016),mat("Roof_Panel",(.29,.32,.34,1),.56,.43),.007)

def model_doors(kind, sign, centers, glass, seal, threshold):
    side_name="L" if sign<0 else "R"
    door_steel = mat("Door_Steel",(.37,.40,.45,1),.72,.31)
    cab_blue=mat("Service_Blue",(.012,.036,.091,1),.38,.29)
    guide=mat("Door_Guide",(.16,.18,.20,1),.58,.44)
    pin=mat("Door_Pin",(.28,.29,.31,1),.7,.32)
    boot=mat("Door_Warning_Yellow",(.90,.56,.035,1),.02,.52)
    for index, center in enumerate(centers,1):
        for local_side in (-1,1):
            y = center + local_side*(DOOR_WIDTH/2+.033)
            box("Door_Jamb",(sign*1.468,y,2.122),(.097,.057,1.98),seal,.008)
            box("Door_Status_Housing",(sign*1.515,y,2.210),(.015,.020,1.45),guide,.005)
            for cell in range(8):
                box("Door_Status_Segment",(sign*1.5198,y,1.571+cell*.182),(.007,.013,.128),pin,.003)
        box("Door_Threshold",(sign*1.475,center,FLOOR-.019),(.097,DOOR_WIDTH,.038),threshold,.004)
        box("Door_Header",(sign*1.477,center,DOOR_TOP+.045),(.073,DOOR_WIDTH+.03,.079),guide,.007)
        for rim in (-1,1):
            box("Interior_Door_Edge",(sign*1.351,center+rim*.624,FLOOR+.0035),(.30,.078,.007),boot,.003)
        box("Interior_Door_Floor_Band",(sign*1.217,center,FLOOR+.0035),(.035,1.177,.007),boot,.003)
        for leaf,direction in (("F",1),("R",-1)):
            door_y=center + direction*DOOR_WIDTH/4
            name=f"Door_{side_name}_{index:02d}_{leaf}"
            pivot=bpy.data.objects.new(name,None)
            bpy.context.collection.objects.link(pivot)
            pivot.location=(0,door_y,0)
            w=.7306
            bottom,top=FLOOR+.008,DOOR_TOP-.015
            # Door pockets sit inward of the side skin so a leaf can slide into a wall bay.
            x=sign*1.459
            parts=[]
            for y0,y1,z0,z1 in (
                (-w/2,w/2,bottom,1.770),(-w/2,w/2,2.850,top),
                (-w/2,-.227,1.770,2.850),(.227,w/2,1.770,2.850),
            ):
                panel=box("Leaf_Panel",(x,door_y+(y0+y1)/2,(z0+z1)/2),
                           (.055,y1-y0,z1-z0),door_steel,.008)
                if kind=="A" and index==1:
                    panel.data.materials.append(cab_blue)
                    for face in panel.data.polygons:
                        if face.normal.x*sign>.9:
                            face.material_index=1
                parts.append(panel)
            parts.append(surround("Leaf_Window_Seal",x,door_y,2.310,.476,1.107,.097,.034,.064,seal,True))
            parts.append(pane("Leaf_Window_Glass",x,door_y,2.310,.414,1.042,.065,glass))
            parts.append(box("Leaf_Center_Seal",(x,door_y-direction*(w/2-.008),2.103),
                       (.058,.013,1.87),seal,.003))
            parts.append(box("Leaf_Lower_Kickplate",(x-sign*.027,door_y,1.31),
                      (.010,.66,.17),door_steel,.006))
            bpy.context.view_layer.update()
            for part in parts:
                world=part.matrix_world.copy()
                part.parent=pivot
                part.matrix_world=world
            pivot["travel_m"]=.744
            pivot["godot_z_sign"]=-direction

def floor_surface(deck):
    import random
    from array import array
    n=256
    rng=random.Random(211)
    chip_colors=((.29,.34,.40),(.43,.48,.51),(.21,.26,.33),(.49,.40,.23))
    pixels=array("f")
    for _ in range(n*n):
        shade=rng.uniform(-.014,.014)
        color=rng.choice(chip_colors) if rng.random()<.028 else (.18+shade,.221+shade,.287+shade)
        pixels.extend((*color,1.0))
    image=bpy.data.images.new("R211_Speckled_Vinyl",width=n,height=n,alpha=False)
    image.colorspace_settings.name="sRGB"
    image.pixels.foreach_set(pixels)
    image.pack()
    tree=deck.data.materials[0].node_tree
    tex=tree.nodes.new("ShaderNodeTexImage")
    tex.image=image
    tex.interpolation="Linear"
    tree.links.new(tex.outputs["Color"],tree.nodes["Principled BSDF"].inputs["Base Color"])
    uv=deck.data.uv_layers.new(name="Vinyl_Tiling")
    for loop in deck.data.loops:
        pos=deck.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=(pos.x*.90,pos.y*.90)

def body(kind):
    steel=mat("Stainless",(.37,.41,.45,1),.74,.34)
    belt=mat("Stainless_Belt",(.34,.38,.42,1),.68,.35)
    inner=mat("Interior_Wall",(.66,.69,.71,1),.06,.37)
    sill=mat("Sill_Steel",(.23,.27,.31,1),.62,.42)
    rubber=mat("Window_Seal",(.025,.034,.043,1),.03,.69)
    sash=mat("Window_Sash",(.48,.53,.58,1),.71,.31)
    glass=mat("Smoked_Glazing",(.12,.19,.24,.15),.018,.12)
    floor=mat("Saloon_Floor",(.099,.128,.166,1),.01,.71)
    tread=mat("Threshold_Stainless",(.48,.49,.50,1),.41,.4)
    service=mat("Service_Blue",(.012,.036,.091,1),.38,.29)
    amber=mat("Cab_Marker_Yellow",(.81,.46,.017,1),.08,.32)
    roof()
    floor_surface(box("Floor_Deck",(0,0,FLOOR-.055),(2.92,17.925,.11),floor,.012))
    box("Underbody_Sill",(0,0,.982),(2.70,17.92,.17),sill,.019)
    box("Ceiling_Skin",(0,0,3.326),(2.63,17.84,.045),inner,.01)
    centers=DOORS[kind]
    edges=sorted(val for y in centers for val in (y-DOOR_WIDTH/2,y+DOOR_WIDTH/2))
    window_boxes=windows_for(kind,edges)
    for sign in (-1,1):
        openings=[(y-DOOR_WIDTH/2,y+DOOR_WIDTH/2,FLOOR,DOOR_TOP) for y in centers]
        openings.extend((y-w/2,y+w/2,z-h/2,z+h/2) for y,w,z,h,_ in window_boxes)
        last=-END
        for lo,hi,low,high in sorted(openings):
            wall_strip("Stainless_Pillar",sign,last,lo,SILL,SHOULDER,steel)
            wall_strip("Stainless_Below_Aperture",sign,lo,hi,SILL,low,steel)
            wall_strip("Stainless_Above_Aperture",sign,lo,hi,high,SHOULDER,steel)
            last=hi
        wall_strip("End_Pillar",sign,last,END,SILL,SHOULDER,steel)
        for lo,hi in zip([-END]+edges[1::2], edges[::2]+[END]):
            length=hi-lo
            y=(lo+hi)/2
            box("Sill_Top_Rail",(sign*1.495,y,1.203),(.014,length-.020,.079),belt,.005)
            box("Brushed_Belt_Seam",(sign*1.495,y,1.895),(.010,length-.036,.021),belt,.003)
            box("Interior_Dado",(sign*1.415,y,1.72),(.025,length-.025,.39),inner,.009)
            box("Interior_Header",(sign*1.412,y,3.109),(.036,length-.024,.244),inner,.015)
            box("Sill_Base",(sign*1.465,y,1.119),(.055,length-.022,.061),sill,.006)
        for y,w,z,h,tag in window_boxes:
            surround(tag+"_Outer_Sash",sign*1.5,y,z,w+.055,h+.049,.084,.025,.013,sash)
            surround(tag+"_Gasket",sign*1.454,y,z,w+.030,h+.030,.085,.044,.089,rubber,True)
            surround(tag+"_Interior_Frame",sign*1.423,y,z,w+.038,h+.032,.086,.038,.045,inner,True)
            pane(tag+"_Glazing",sign*1.465,y,z,w-.051,h-.051,.046,glass)
            transom_z=z+(h*.18 if tag=="Passenger" else 0)
            for x in (sign*1.419,sign*1.494):
                box(tag+"_Transom",(x,y,transom_z),(.015,w-.066,.041),belt,.004)
        if kind=="A":
            x=sign*1.496
            orient=[(0,1,2,3) if sign>0 else (3,2,1,0)]
            mesh("Cab_Blue_Aft_Wedge",[(x,y,z) for y,z in
                 ((4.917,1.155),(5.3536,1.155),(5.3536,3.257),(4.447,3.257))],
                 orient,service)
            mesh("Cab_Blue_Front_Wedge",[(x,y,z) for y,z in
                 ((6.8268,1.155),(7.587,1.155),(7.160,3.257),(6.8268,3.257))],
                 orient,service)
            x=sign*1.499
            mesh("Cab_Yellow_Stripe",[(x,y,z) for y,z in
                 ((7.557,1.159),(7.623,1.159),(7.196,3.256),(7.130,3.256))],
                 orient,amber)
            box("Cab_Threshold_Label",(sign*1.505,7.71,2.121),(.016,.40,.101),belt,.008)
            surround("Crew_Door_Seam",sign*1.493,8.106,2.156,1.016,1.975,.069,.009,.009,rubber)
            box("Crew_Door_Latch",(sign*1.500,8.518,2.141),(.014,.056,.127),sill,.006)
            cyl("Crew_Door_Grab",(sign*1.514,7.70,1.584),(sign*1.514,7.70,1.887),
                .009,steel,10)
            for z in (1.584,1.887):
                box("Crew_Grab_Base",(sign*1.500,7.70,z),(.028,.028,.027),steel,.004)
        model_side_signs(kind,sign,window_boxes)
        for y in (-7.82,.0,7.95):
            box("Sill_Lift_Plate",(sign*1.496,y,1.323),(.012,.25,.09),sill,.008)
        for y in (-7.4,-3.3,1.1,5.48,8.3):
            box("Exterior_Drain_Cap",(sign*1.470,y,3.238),(.058,.093,.037),sill,.006)
        model_doors(kind,sign,centers,glass,rubber,tread)

def label(name, content, loc, rotation, size, material):
    lettering=bpy.data.curves.new(name,"FONT")
    lettering.body=content
    lettering.align_x="CENTER"
    lettering.align_y="CENTER"
    lettering.size=size
    lettering.resolution_u=4
    part=bpy.data.objects.new(name,lettering)
    bpy.context.collection.objects.link(part)
    part.location=loc
    part.rotation_euler=rotation
    lettering.materials.append(material)

def model_side_signs(kind,sign,windows):
    frame=mat("Side_Sign_Frame",(.025,.034,.043,1),.23,.31)
    ink=mat("Car_Number_Ink",(.87,.90,.92,1),.04,.46)
    led=mat("Destination_Pixels",(.50,.75,.98,1),.0,.37,1.6)
    turn=(math.pi/2,0,sign*math.pi/2)
    for y in (-8.05,4.92 if kind=="A" else 8.00):
        box("Car_Number_Plate",(sign*1.499,y,2.952),(.013,.41,.178),frame,.009)
        label("Car_Number","4065" if kind=="A" else "4066",
              (sign*1.507,y,2.951),turn,.137,ink)
    center=windows[1][0]
    box("Side_Destination",(sign*1.499,center,2.984),(.012,.87,.179),frame,.01)
    label("Side_Destination_Text","A  207 ST",(sign*1.507,center,2.987),turn,.117,led)

def passenger_signs(kind):
    frame=mat("Passenger_Display_Frame",(.022,.031,.045,1),.18,.38)
    plastic=mat("Safety_Panel_Plastic",(.53,.57,.60,1),.02,.43)
    letters=mat("Passenger_Display_Letters",(.47,.65,.90,1),.01,.36,1.25)
    paint=mat("Intercom_High_Contrast",(.83,.46,.014,1),.03,.47)
    for end in (-1,1):
        y=(-7.97 if end<0 else (6.90 if kind=="A" else 7.97))
        box("Passenger_Overhead_Sign",(0,y,3.151),(1.36,.134,.126),frame,.013)
        for side in (-1,1):
            rot=(math.pi/2 if side<0 else -math.pi/2,0,0 if side<0 else math.pi)
            label("Passenger_Overhead_Destination","A   207 ST",(0,y+side*.070,3.149),
                  rot,.084,letters)
        for sign in (-1,1):
            yy=-7.90 if end<0 else (4.38 if kind=="A" else 7.86)
            if any(abs(yy-door)<.93 for door in DOORS[kind]):
                continue
            box("Passenger_Intercom",(sign*1.379,yy,2.405),(.047,.23,.27),plastic,.013)
            box("Passenger_Intercom_Label",(sign*1.353,yy,2.482),(.011,.164,.071),paint,.006)
            for i in range(5):
                box("Passenger_Intercom_Speaker",(sign*1.350,yy,2.414-i*.012),(.011,.112,.006),frame,.002)
            cyl("Passenger_Intercom_Button",(sign*1.350,yy,2.327),(sign*1.335,yy,2.327),.018,paint,10)

def driver_cab():
    seat=mat("Cab_Seat",(.060,.074,.082,1),.0,.49)
    console=mat("Cab_Console",(.12,.15,.17,1),.05,.44)
    dark=mat("Cab_Instruments",(.027,.036,.040,1),.14,.42)
    panel=mat("Cab_Screen",(.084,.20,.27,1),.05,.44,.28)
    for sign in (-1,1):
        cx=sign*.86
        box("Cab_Lower_Console",(cx,8.535,1.79),(.78,.45,.54),console,.05)
        top=box("Cab_Desk",(cx,8.55,2.075),(.79,.49,.11),console,.033)
        top.rotation_euler.x=.100
        gauge=box("Cab_Display",(cx,8.639,2.149),(.43,.209,.017),panel,.016)
        gauge.rotation_euler.x=.120
        box("Cab_Desk_Trim",(cx,8.351,2.127),(.64,.041,.018),dark,.006)
        for i in range(4):
            x=cx-.21+i*.085
            cyl("Cab_Key",(x,8.426,2.137),(x,8.426,2.158),.017,dark,8)
    cx=.84
    cyl("Driver_Seat_Post",(cx,7.80,FLOOR),(cx,7.80,1.566),.064,dark,16)
    box("Driver_Seat_Base",(cx,7.80,1.613),(.48,.44,.096),seat,.052)
    back=box("Driver_Seat_Back",(cx,7.602,1.875),(.48,.086,.51),seat,.041)
    back.rotation_euler.x=.10
    for side in (-1,1):
        box("Driver_Seat_Arm",(cx+side*.213,7.76,1.79),(.046,.27,.043),dark,.014)
    box("Cab_Opaque_Back",(0,7.28,3.21),(2.70,.052,.15),console,.018)

def section(name, build):
    before=set(bpy.context.scene.objects)
    build()
    group=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    for part in set(bpy.context.scene.objects)-before:
        group.objects.link(part)
        for source in list(part.users_collection):
            if source!=group:
                source.objects.unlink(part)

def set_edit_view():
    from mathutils import Quaternion
    direction=(Vector((0,0,1.7))-Vector((9,13,6))).to_track_quat("-Z","Y")
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=="VIEW_3D":
                view=area.spaces.active.region_3d
                view.view_location=(0,0,1.7)
                view.view_rotation=Quaternion(direction)
                view.view_distance=21
                area.spaces.active.shading.color_type="MATERIAL"

def module(name, kind, is_required):
    path = Path(__file__).with_name(name+".py")
    if not path.exists():
        path = Path("/tmp")/(name+".py")
    if not path.exists() and not is_required:
        print("Not included:",name)
        return
    spec = importlib.util.spec_from_file_location(name,path)
    section = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(section)
    params = (kind,DOORS[kind]) if name=="r211_saloon" else (kind,)
    section.build(*params,box,cyl,mat)

def collect_meshes():
    for part in list(bpy.context.scene.objects):
        if part.type != "FONT":
            continue
        bpy.ops.object.select_all(action="DESELECT")
        part.select_set(True)
        bpy.context.view_layer.objects.active=part
        bpy.ops.object.convert(target="MESH")
    selected = list(bpy.context.scene.objects)
    return [part for part in selected if part.type in {"MESH","EMPTY"}]

def validate_model(kind, parts):
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    triangles=0
    outermost=[]
    bounds=[[],[],[]]
    for part in parts:
        if part.type!="MESH":
            continue
        evaluated=part.evaluated_get(graph)
        geom=evaluated.to_mesh()
        geom.calc_loop_triangles()
        triangles+=len(geom.loop_triangles)
        for v in geom.vertices:
            world=evaluated.matrix_world @ v.co
            if abs(world.x)>1.525:
                outermost.append((part.name,world.x))
            for axis in range(3):
                bounds[axis].append(world[axis])
        evaluated.to_mesh_clear()
    assert len([p for p in parts if p.type=="EMPTY" and p.name.startswith("Door_")])==16
    print("R211_OUTER", sorted(set(outermost),key=lambda p:-abs(p[1]))[:12])
    print("R211_QA",kind,triangles,[(round(min(x),4),round(max(x),4)) for x in bounds])
    assert 2.975 < max(bounds[0])-min(bounds[0]) < 3.05
    assert abs(max(bounds[2])-3.6652) < .001
    assert min(bounds[1]) >= -9.225 and max(bounds[1]) <= 9.225

def main():
    args=sys.argv[sys.argv.index("--")+1:]
    kind=args[0]
    output=Path(args[1])
    output.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1
    scene.name="R211A cab car" if kind=="A" else "R211A intermediate car"
    scene["coupling_pitch_m"]=18.4404
    scene["truck_centers_m"]=13.589
    scene["rail_to_floor_m"]=FLOOR
    scene["rail_to_crown_m"]=3.6652
    section("Carbody and passenger doors",lambda: body(kind))
    for section_name,name in (("End faces","r211_cab"),("Passenger saloon","r211_saloon"),
                              ("Trucks and underfloor","r211_running")):
        section(section_name,lambda: module(name,kind,"--draft" not in args))
    section("Passenger signs and intercoms",lambda: passenger_signs(kind))
    if kind=="A":
        section("Driver cab",driver_cab)
    set_edit_view()
    parts=collect_meshes()
    validate_model(kind,parts)
    stem="r211a-cab" if kind=="A" else "r211a-intermediate"
    bpy.ops.object.select_all(action="DESELECT")
    scene.render.fps=30
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(output/(stem+".blend")),compress=True)
    if "--blend-only" not in args:
        from r211_export import export_glb
        export_glb(output/(stem+".glb"),parts)

if __name__=="__main__":
    sys.path.insert(0,str(Path(__file__).parent))
    main()
