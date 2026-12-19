"""Nonstructural R211T cabin side finish and concealed sliding door pockets."""
import bpy

import build_r211 as car
from monocoque import Skin, door_cut


INNER_FACE = 1.398
PANEL_THICKNESS = .008


def build(kind, material):
    """Fit the ceiling-height liner, retaining every door and glazing aperture."""
    door_half = car.DOOR_WIDTH * .5
    centers = car.DOORS[kind]
    edges = sorted(v for center in centers for v in (center-door_half,center+door_half))
    windows = car.windows_for(kind,edges)
    aperture_loops = [door_cut(center) for center in centers]
    aperture_loops.extend(car.rounded(y,z,w+.014,h+.014,.067)
                          for y,w,z,h,_ in windows)
    lo,hi = -car.END+.012,car.END-.012
    bottom,top = car.FLOOR-.006,3.301
    perimeter = [(lo,bottom),(hi,bottom),(hi,top),(lo,top)]

    skin = Skin()
    for side in (-1,1):
        skin.cut_face(perimeter,aperture_loops,
                      lambda y,z:(side*INNER_FACE,y,z),"Cabin side")
    faces = []
    for face in skin.faces:
        p,q,r = (skin.vertices[i] for i in face[:3])
        normal_x = (q[1]-p[1])*(r[2]-p[2])-(q[2]-p[2])*(r[1]-p[1])
        faces.append(face if normal_x*p[0] < 0 else tuple(reversed(face)))

    data = bpy.data.meshes.new("R211T Painted Cabin Liner")
    data.from_pydata(skin.vertices,[],faces)
    data.materials.append(material)
    data.update()
    liner = bpy.data.objects.new("Passenger_Inner_Liner",data)
    bpy.context.collection.objects.link(liner)
    closed = liner.modifiers.new("Painted liner and cut edges","SOLIDIFY")
    closed.thickness = PANEL_THICKNESS
    closed.offset = -1
    closed.use_rim = True
    liner["cabin_face_x_m"] = INNER_FACE
    liner["cabin_liner_thickness_m"] = PANEL_THICKNESS
    liner["door_cutouts"] = 2*len(centers)
    liner["window_cutouts"] = 2*len(windows)
    return liner
