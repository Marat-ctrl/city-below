"""Bake floor visibility from the station GLBs. Run after rebuilding station geometry.

uv run --with trimesh --with embreex --with scipy --with pillow station_source/platform_shadows.py
"""
from pathlib import Path

import numpy as np
import trimesh
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.stats import qmc

ROOT = Path(__file__).resolve().parents[1]
# Station-local XZ metres, shared with platform.gdshader.
SPAN = np.array([24, 192])
WIDTH, HEIGHT = 512, 4096


def trace(scene, origins, vectors):
    return scene.run(origins, vectors.astype("f"), output=1)["tfar"]


def bake(station, level, ferry):
    source = trimesh.load_scene(ROOT / "assets/stations" / f"{station}.glb", process=False, skip_materials=True)
    for name in list(source.geometry):
        if name.startswith("Walk slope"):
            source.delete_geometry(name)
    mesh = source.to_mesh()
    scene = EmbreeScene()
    TriangleMesh(scene, mesh.vertices.astype("f"), mesh.faces.astype("i"))

    z, x = np.indices((HEIGHT, WIDTH), dtype="f") + .5
    x = (x / WIDTH - .5) * SPAN[0]
    z = (z / HEIGHT - .5) * SPAN[1]
    # The South Ferry piers and lights follow the same two arcs as build.axis.
    if ferry:
        radius = np.where(z < 0, 224., 455.)
        run = z - z.clip(-44., 32.)
        center = radius - np.sqrt(radius**2 - run**2)
        mask = abs(x - center) < 4.12
    else:
        center = np.zeros_like(x)
        mask = (abs(x) > 3.12) & (abs(x) < 7.12)
    points = np.column_stack((x[mask], np.full(mask.sum(), level + .008), z[mask])).astype("f")
    center = center[mask]
    side = np.sign(points[:, 0] - center)
    samples = qmc.Sobol(2, seed=231).random_base2(6)
    indirect = np.zeros(len(points), "f")
    direct = np.zeros_like(indirect)
    weight = np.zeros_like(indirect)
    target = np.empty_like(points)
    for u, v in samples:
        angle = 2*np.pi*v
        ray = [np.sqrt(u)*np.cos(angle), np.sqrt(1-u), np.sqrt(u)*np.sin(angle)]
        distance = trace(scene, points, np.tile(ray, (len(points), 1)))
        indirect += 1 - np.exp(-distance / .82)

        # Sample the luminous strips along the length of the platform.
        lane = (1.69 if v < .5 else 3.06) if ferry else 4.894
        target[:, 0] = center + side * lane
        target[:, 1] = 4.34 if ferry else 3.75
        target[:, 2] = points[:, 2] + (u - .5)*10
        delta = target - points
        illum = 1 / np.sum(delta**2, axis=1)**2
        direct += illum * (trace(scene, points, delta) >= .998)
        weight += illum
    exposure = np.ones_like(x)
    exposure[mask] = (indirect / len(samples))**1.65 * (.45 + .55 * direct/weight)
    exposure = gaussian_filter(exposure, .85)
    Image.fromarray(np.uint8(255 * exposure)).save(ROOT / "materials" / f"{station}_shadow.png")
    print(station, len(points), np.percentile(exposure[mask], (1, 10, 50, 90)), flush=True)


if __name__ == "__main__":
    bake("south_ferry", 1.0922, True)
    bake("rector_st", 1.076325, False)
