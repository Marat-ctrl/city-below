"""Render a train source on a neutral platform. Does not save the modified Blender scene."""
import argparse
from pathlib import Path
import sys

import bpy

TRAIN_TOOLS = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(TRAIN_TOOLS / "r211"), str(TRAIN_TOOLS / "r211/r211t")]
from build_r211 import box, mat
from render_r211 import area, camera, setup
from render_r211t import append_car


def platform_frame(pitch, width, floor, coach):
    if coach:
        append_car(coach, -pitch, "Second car")
    platform_edge = width * .5 + .13
    rail = mat("Review rail", (.24, .26, .27, 1), .84, .32)
    concrete = mat("Review concrete", (.26, .246, .22, 1), 0, .85)
    ceiling = mat("Review ceiling", (.044, .049, .055, 1), .04, .71)
    tread = mat("Review yellow edge", (.60, .40, .031, 1), .02, .66)
    tile = mat("Review white tiles", (.39, .393, .365, 1), .04, .42)
    light = mat("Review fluorescent diffuser", (.91, .94, 1.0, 1), 0.0, .31, 2.8)
    box("Track bed", (0, -6.0, -.34), (11.0, 49.0, .26), concrete)
    for x in (-.745, .745):
        box("Rail head", (x, -6.0, -.02), (.067, 48, .04), rail, .006)
        box("Rail web", (x, -6.0, -.096), (.045, 48, .12), rail, .004)
    for i in range(-39, 27):
        box("Rail tie", (0, i * .72, -.215), (2.49, .21, .11), ceiling, .018)
    box("Platform slab", (platform_edge + 3.80, -5.0, floor - .57), (7.60, 49, 1.13), concrete)
    box("Safety edge", (platform_edge + .25, -5.0, floor + .002), (.49, 49, .013), tread, .005)
    for i in range(-18, 12):
        box("Paving joint", (platform_edge + 4.0, 1.44 * i, floor - .002), (6.99, .012, .009), ceiling)
    box("Dark ceiling", (1.1, -6.0, 5.32), (14.2, 52, .32), ceiling)
    box("Far platform tiles", (8.95, -6.0, 2.58), (.2, 52, 4.7), tile)
    box("Track wall", (-5.85, -7, 2.57), (.25, 52, 4.95), concrete)
    for i in range(-8, 6):
        y = i * 3.8
        box("Striplight", (platform_edge + 2.1, y, 4.77), (.34, 3.02, .074), light, .012)
        area("Platform fixture", (platform_edge + 2.1, y, 4.70), (0, y, 1.65),
             215, 2.95, (.96, .90, .80), .12)
        if i % 2 == 0:
            area("Soft reflected light", (-2.4, y, 4.26), (0, y, 2.33),
                 125, 3.09, (.72, .81, 1.0), .25)
    area("Nose reflection", (1.5, pitch/2 + 5.0, 4.31), (0, pitch/2, 2.4),
         190, 4.4, (.85, .91, 1.0), .56)
    camera((platform_edge + 4.18, pitch/2 + 6.05, 2.80),
           (.16, pitch/2 - 5.36, floor + .80), 39)


def saloon_frame(pitch, floor):
    # The cab is at +Y. Shoot from the first passenger bay toward the closed rear end.
    camera((.21, pitch * .22, floor + 1.45), (-.03, -pitch * .49, floor + 1.25), 21)
    for i in range(-2, 3):
        y = i * pitch * .185
        for sign in (-1, 1):
            area("Soft ceiling fill", (sign * .70, y, floor + 1.97),
                 (sign * .39, y, floor + .21), 41, 2.38, (.96, .96, .92), .24)


def cab_frame(pitch, width, floor, coach):
    platform_frame(pitch, width, floor, coach)
    camera((width*.5+2.42, pitch*.5+4.43, floor+1.46),
           (.16, pitch*.5-.98, floor+.94), 39)


def saloon_detail(pitch, floor):
    saloon_frame(pitch,floor)
    camera((.60, pitch*.21, floor+1.38),(-.66, -pitch*.17, floor+1.17), 24)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("exterior", "interior", "cab", "saloon_detail"))
    parser.add_argument("output", type=Path)
    parser.add_argument("--pitch", type=float, required=True)
    parser.add_argument("--width", type=float, required=True)
    parser.add_argument("--floor", type=float, required=True)
    parser.add_argument("--coach", type=Path)
    parser.add_argument("--size", type=int, default=1280)
    parser.add_argument("--samples", type=int, default=22)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.mode == "exterior":
        platform_frame(args.pitch, args.width, args.floor, args.coach)
    elif args.mode == "cab":
        cab_frame(args.pitch, args.width, args.floor, args.coach)
    elif args.mode == "saloon_detail":
        saloon_detail(args.pitch,args.floor)
    else:
        saloon_frame(args.pitch, args.floor)
    args.output.parent.mkdir(exist_ok=True, parents=True)
    setup(bpy.context.scene, args.output.as_posix())
    scene = bpy.context.scene
    scene.render.resolution_x = args.size
    scene.render.resolution_y = round(args.size * 9 / 16)
    scene.cycles.samples = args.samples
    scene.cycles.adaptive_threshold = .05
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .035
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
