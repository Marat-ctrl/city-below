"""Original packed PBR field for weathered NYC stainless at full car scale."""
import numpy as np
import bpy

PBR_SCALE=(1024,512)

def image_buffer(name,pixels,is_data=False):
    height,width=pixels.shape[:2]
    packed=bpy.data.images.new(name,width=width,height=height,alpha=False)
    if is_data:
        packed.colorspace_settings.name="Non-Color"
    if pixels.ndim==2:
        pixels=np.repeat(pixels[:,:,None],3,axis=2)
    if pixels.shape[2]==3:
        pixels=np.concatenate((pixels,np.ones((height,width,1),dtype=np.float32)),axis=2)
    packed.pixels.foreach_set(np.ascontiguousarray(pixels,dtype=np.float32).reshape(-1))
    packed.pack()
    return packed

def low_noise(rng,width,height,x_cells,y_cells):
    seeds=rng.normal(size=(y_cells,x_cells))
    along=np.linspace(0,x_cells-1,width)
    across=np.linspace(0,y_cells-1,height)
    rows=np.array([np.interp(along,np.arange(x_cells),row) for row in seeds])
    return np.array([np.interp(across,np.arange(y_cells),col) for col in rows.T]).T

def finish_textures():
    width,height=PBR_SCALE
    rng=np.random.default_rng(94211)
    u,v=np.meshgrid(np.linspace(0,1,width),np.linspace(0,1,height))
    macro=low_noise(rng,width,height,11,8)
    fine=low_noise(rng,width,height,28,140)
    brush=low_noise(rng,width,height,19,350)
    smudge=low_noise(rng,width,height,41,23)
    grain=rng.normal(0,1,(height,width))
    bottom=(1-np.clip(v*2.35,0,1))**1.7
    grime=bottom*np.clip(.064 + .024*macro + .019*smudge,0,.136)
    drip=np.zeros_like(u)
    for center,stage,decay,spread in zip(rng.uniform(.025,.975,48),
                                         rng.uniform(.26,.96,48),rng.uniform(.10,.59,48),rng.uniform(.0005,.0031,48)):
        extent=np.maximum(0,stage-v)
        drip += np.exp(-((u-center)/(spread*(.64+.50*extent)))**2)             * np.exp(-extent/decay) * (v<stage) * np.minimum(1,extent*65) * rng.uniform(.004,.023)
    belt=np.exp(-((v-.329)/.0019)**2) + .55*np.exp(-((v-.357)/.0017)**2)
    bright=np.clip(.678+macro*.016+fine*.005+brush*.0025+grain*.0033-grime-drip-belt*.032,.45,.79)
    base=np.stack((bright*(.968+.022*bottom),bright*(.989+.006*bottom),bright*1.012),axis=2)
    roughness=np.clip(.323+.040*macro+.026*smudge+grime*.72+drip*.72+fine*.009,.22,.52)
    # Subtle rolled highlight ripples, not photography baked into the color map.
    physical_height=macro*.24+fine*.014+brush*.0020 - belt*.013
    dy,dx=np.gradient(physical_height)
    nx=-dx*.31
    ny=-dy*.13
    nz=np.sqrt(np.clip(1-nx*nx-ny*ny,.0,1.0))
    normal=np.stack((.5+.5*nx,.5+.5*ny,.5+.5*nz),axis=2)
    return (image_buffer("R211T_Steel_Albedo",base),image_buffer("R211T_Steel_Roughness",roughness,True),
            image_buffer("R211T_Steel_Normal",normal,True))

def steel_material():
    material=bpy.data.materials.get("R211T_Brushed_Stainless")
    if material:
        return material
    material=bpy.data.materials.new("R211T_Brushed_Stainless")
    material.diffuse_color=(.42,.45,.49,1)
    material.use_nodes=True
    nodes=material.node_tree.nodes
    links=material.node_tree.links
    bsdf=nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value=.79
    bsdf.inputs["Roughness"].default_value=.33
    if "Anisotropic IOR Level" in bsdf.inputs:
        bsdf.inputs["Anisotropic IOR Level"].default_value=.26
    normal=nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value=.68
    links.new(normal.outputs["Normal"],bsdf.inputs["Normal"])
    for pic,target in zip(finish_textures(),(bsdf.inputs["Base Color"],bsdf.inputs["Roughness"],normal.inputs["Color"])):
        texture=nodes.new("ShaderNodeTexImage")
        texture.image=pic
        texture.interpolation="Linear"
        links.new(texture.outputs["Color"],target)
    return material

def leaf_atlas():
    material=bpy.data.materials.get("R211T_Leaf_Opaque_Atlas")
    if material:
        return material
    width,height=512,256
    image=np.empty((height,width,3),dtype=np.float32)
    y,x=np.meshgrid(np.arange(height),np.arange(width),indexing="ij")
    rng=np.random.default_rng(4040)
    unrolled=.613+.082*(y/height)-.019*np.exp(-y/55.)+rng.normal(0,.0027,(height,width))
    u=x/width
    image[:,:,:]=np.stack((unrolled*.98,unrolled,unrolled*1.024),axis=2)
    palettes=((.115,.143,.170),(.058,.095,.165),(.63,.67,.70))
    for index,(red,green,blue) in enumerate(palettes):
        mask=(u>=.50+index/6)&(u<.50+(index+1)/6)
        image[mask]=np.stack((np.full(mask.sum(),red),np.full(mask.sum(),green),np.full(mask.sum(),blue)),axis=1)
    gloss=np.full((height,width),.33,dtype=np.float32)
    gloss[(u>=.5)&(u<.6667)]=.64
    atlas=image_buffer("R211T_Door_Atlas_Color",image)
    sheen=image_buffer("R211T_Door_Atlas_Roughness",gloss,True)
    material=bpy.data.materials.new("R211T_Leaf_Opaque_Atlas")
    material.use_nodes=True
    tree=material.node_tree
    bsdf=tree.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value=.64
    for pic,slot in ((atlas,"Base Color"),(sheen,"Roughness")):
        tex=tree.nodes.new("ShaderNodeTexImage")
        tex.image=pic
        tree.links.new(tex.outputs["Color"],bsdf.inputs[slot])
    return material

def atlas_leaf(packed):
    if not packed:
        return
    atlas=leaf_atlas()
    data=packed.data
    prior=list(data.materials)
    materials=[atlas]
    choices=[]
    uv=data.uv_layers.get("UVMap")
    if uv is None:
        uv=data.uv_layers.new(name="UVMap",do_init=False)
    data.uv_layers.active=uv
    uv.active_render=True
    for polygon in data.polygons:
        material=prior[polygon.material_index]
        if material.diffuse_color[3] < .99:
            if material not in materials:
                materials.append(material)
            choices.append(materials.index(material))
            continue
        choices.append(0)
        name=material.name
        if "Seal" in name or "Rubber" in name:
            tile=.584
        elif "Blue" in name:
            tile=.749
        elif "Stainless" in name and "Brushed" not in name:
            tile=.909
        else:
            tile=None
        for loop_index in polygon.loop_indices:
            vertex=data.vertices[data.loops[loop_index].vertex_index].co
            u=.011+.475*max(0,min(1,(vertex.y+.365)/.73)) if tile is None else tile
            uv.data[loop_index].uv=(u,.006+.987*max(0,min(1,(vertex.z-1.1557)/1.905)))
    data.materials.clear()
    for material in materials:
        data.materials.append(material)
    for polygon,choice in zip(data.polygons,choices):
        polygon.material_index=choice
