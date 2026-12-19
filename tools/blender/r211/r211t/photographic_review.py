"""Frame the production asset in a neutral subway light rig, not a station reconstruction."""
import os
from pathlib import Path
import sys
import bpy
import math

HERE=Path(__file__).parent
sys.path.insert(0,str(HERE.parent))
sys.path.insert(0,str(HERE))
from build_r211 import box,mat,mesh
from render_r211 import area,camera,setup
from render_r211t import append_car,walkway

def tactile_strip():
    studs=mat("Review_Tactile",(.69,.46,.017,1),.01,.67)
    box("Tactile_Panel",(1.969,-1.7,1.154),(.57,35,.036),studs,.004)
    vertices=[]; faces=[]
    for row in range(5):
        cx=1.768+.10*row
        for column in range(323):
            cy=-18.98+.108*column
            start=len(vertices)
            for radius,z in ((.018,1.169),(.013,1.177)):
                for index in range(8):
                    angle=index*math.tau/8
                    vertices.append((cx+radius*math.cos(angle),cy+radius*math.sin(angle),z))
            faces.extend((start+i,start+(i+1)%8,start+8+(i+1)%8,start+8+i) for i in range(8))
            faces.append(tuple(range(start+8,start+16)))
    mesh("Tactile_Domes",vertices,faces,studs,True)

def concourse(source):
    append_car(source,-18.4404,"Intermediate car")
    # These are neutral lighting/reference surfaces, not shipped with the vehicle.
    ties=mat("Review_Painted_Track_Composition",(.095,.077,.064,1),.03,.86)
    rail=mat("Review_Rail",(.26,.26,.25,1),.85,.30)
    concrete=mat("Review_Concrete",(.24,.232,.211,1),.015,.82)
    tile=mat("Review_Glazed_Wall_Tile",(.46,.45,.408,1),.08,.29)
    dark=mat("Review_Ceiling",(.047,.050,.056,1),.13,.77)
    brick=mat("Review_Ceramic_Band",(.055,.122,.163,1),.065,.51)
    ballast=mat("Review_Track_Bed",(.045,.044,.042,1),.02,.92)
    lamp=mat("Review_Platform_Diffuser",(.94,.91,.80,1),.02,.31,3.8)
    box("Rail_Pit",(0,-11.1,-.38),(10,60,.18),ballast,.02)
    for x in (-.747,.747):
        box("Rail_Head",(x,-10,-.019),(.067,58,.038),rail,.007)
        box("Rail_Web",(x,-10,-.105),(.041,58,.132),rail,.006)
    for index in range(69):
        box("Track_Tie",(0,16.3-index*.73,-.235),(2.55,.215,.121),ties,.008)
    floor_shader=concrete.node_tree.nodes.get("Principled BSDF")
    stains=concrete.node_tree.nodes.new("ShaderNodeTexNoise")
    stains.inputs["Scale"].default_value=34
    stains.inputs["Detail"].default_value=3
    shades=concrete.node_tree.nodes.new("ShaderNodeValToRGB")
    shades.color_ramp.elements[0].position=.16
    shades.color_ramp.elements[0].color=(.16,.154,.143,1)
    shades.color_ramp.elements[1].position=.84
    shades.color_ramp.elements[1].color=(.25,.236,.209,1)
    concrete.node_tree.links.new(stains.outputs["Fac"],shades.inputs["Fac"])
    concrete.node_tree.links.new(shades.outputs["Color"],floor_shader.inputs["Base Color"])
    box("Edge_Paving",(5.67,-1.7,.533),(7.965,35.0,1.204),concrete,.017)
    floor_joint=mat("Review_Paving_Joint",(.105,.099,.085,1),.01,.92)
    for i in range(22):
        box("Floor_Joint",(5.96,15.4-i*1.49,1.136),(7.40,.012,.002),floor_joint)
    for x in (4.72,7.33):
        box("Long_Paving_Joint",(x,-1.7,1.136),(.010,35,.002),floor_joint)
    tactile_strip()
    box("Far_Platform",(5.67,-25.5,.533),(7.965,12.6,1.204),concrete,.017)
    box("Dark_Ceiling",(2.25,-8.5,5.48),(15,59,.29),dark,.01)
    box("Non_Reflective_Track_Wall",(-4.52,-8.5,2.50),(.23,59,5.55),dark,.02)
    box("Platform_Wall",(9.745,-8.5,2.55),(.12,59,5.0),concrete,.015)
    seam_mesh=[]; faces=[]
    for row in range(10):
        for col in range(118):
            yy=-37.75+.50*col+(.25 if row%2 else 0)
            zz=1.155+.304*row
            size=len(seam_mesh)
            seam_mesh.extend((9.676,yy+u,zz+v) for u,v in ((0,0),(.491,0),(.491,.295),(0,.295)))
            faces.append((size+3,size+2,size+1,size))
    mesh("Neutral_Ceramic_Panel_Field",seam_mesh,faces,tile)
    box("Ceramic_Band",(9.653,-8.5,4.290),(.043,59,.25),brick,.010)
    for i,y in enumerate((16.0,12.3,8.6,4.9,1.2,-2.5,-6.2,-9.9,-13.6,-17.3,-21,-24.7,-28.4)):
        box("Fixture_Volume",(3.73,y,4.812),(.51,2.94,.104),dark,.018)
        box("LED_Ceiling_Diffuser",(3.73,y,4.739),(.34,2.78,.039),lamp,.011)
        area("Platform_Light",(3.71,y,4.710),(1.2,y,1.55),220,2.77,(.97,.91,.78),.17)
        if i%2==0:
            area("Rail_Bay_Bounce",(-1.95,y,4.43),(0,y,1.51),123,2.8,(.67,.77,1),.18)
    area("Reflector_Near_Cab",(3.8,12.8,3.48),(0,8.1,2.27),145,4.15,(1,.89,.73),.52)
    area("Front_Nose_Fill",(-2,10.7,3.85),(0,8.97,2.5),110,2.55,(.76,.86,1),.51)
    camera((5.72,14.95,2.76),(0.14,3.25,1.99),38)

def interior(source):
    walkway(source)
    camera((.302,-4.76,2.603),(-.012,-17.9,2.361),23)
    # Light the actual materials from the real fixture positions; not baked into game.
    for y in (-7.4,-3.15,.85,4.1):
        for flank in (-1,1):
            area("Cove_Fill",(flank*.89,y,3.203),(flank*.40,y,1.26),27,2.6,(.93,.97,1),.16)

def step_view(source):
    append_car(source,-18.4404,"Intermediate car")
    camera((.38,-8.32,2.35),(.034,-16.3,2.54),25)
    for y in (-4.8,-8,-10,-13,-16,-19,-22,-25):
        area("Ceiling_Bounce",(0,y,3.19),(0,y,1.32),52,2.4,(.96,.97,1),.32)

def shell_view(_source):
    shell=bpy.data.objects["Welded_Outer_Shell"]
    for part in bpy.context.scene.objects:
        part.hide_render=part!=shell
    shell.data.materials[0]=mat("Review_Bare_Shell",(.42,.46,.54,1),.25,.47)
    shell.data.materials[1]=mat("Review_Shell_Return",(.22,.26,.33,1),.20,.46)
    camera((11.3,-16.3,6.45),(.02,-.35,1.96),44)
    area("Shell_Softbox",(1,1,7.8),(0,0,1.19),2600,14,(.80,.91,1),.60)
    area("Open_End_Fill",(4.6,-11,3.8),(0,-8,2.1),420,4.2,(.89,.94,1),.64)
    area("Shell_Bounce",(-4,1,2.9),(0,0,1.6),705,7.1,(1,.80,.62),.44)
    box("Review_Floor",(0,0,-.091),(48,57,.15),mat("Review_Shell_Ground",(.071,.083,.105,1),.02,.86))

def main():
    mode,filename,reference=sys.argv[sys.argv.index("--")+1:]
    cameras={"exterior":concourse,"interior":interior,"joint":step_view,"shell":shell_view}
    cameras[mode](Path(reference))
    setup(bpy.context.scene,filename)
    scene=bpy.context.scene
    scene.render.resolution_x=1440
    scene.render.resolution_y=960
    if mode=="exterior":
        scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.023
    if scene.render.engine=="CYCLES":
        scene.cycles.samples=36
        scene.cycles.adaptive_threshold=.033
        scene.cycles.max_bounces=6
    bpy.ops.render.render(write_still=True)

if __name__=="__main__":
    main()
