"""Render the closed-end car on a neutral platform set and inside the saloon."""
from pathlib import Path
import sys
import bpy
root = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(root/"r211t"), str(root)]
from photographic_review import concourse
from render_r211 import area, camera, setup

target, source, mode = sys.argv[sys.argv.index("--")+1:]
source = Path(source)
if mode == "exterior":
    concourse(source)
else:
    for y in (-7.25,-4.5,-1.3,1.9,5.25):
        area("Ceiling bounce",(0,y,3.17),(0,y,1.53),66,2.4,(.92,.97,1),.29)
    area("End fill",(1,-6.8,2.89),(0,-8.5,2.3),35,1.6,(.96,.90,.77),.47)
    camera((.60,-5.7,2.47),(-.08,-8.97,2.44),28)
scene = bpy.context.scene
setup(scene,target)
scene.render.resolution_x = 990
scene.render.resolution_y = 660
scene.cycles.samples = 18
scene.cycles.adaptive_threshold = .05
scene.cycles.max_bounces = 5
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
if mode == "exterior":
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .023
bpy.ops.render.render(write_still=True)
