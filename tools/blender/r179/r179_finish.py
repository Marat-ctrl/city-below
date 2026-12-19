"""Packed stainless, vinyl and printed R179 surface finishes."""
from array import array
import math
import random

import bpy
from r160_mesh import Signs, material, texture


def surfaces(quality):
    specs = {
        "side": ("Stainless_Side", (.53,.55,.57,1), .63,.37),
        "roof": ("Rolled_Stainless_Roof", (.39,.423,.451,1), .49,.48),
        "sill": ("Underframe_Gray", (.108,.127,.144,1), .40,.55),
        "inner": ("Light_Ivory_Liner", (.64,.646,.621,1), .07,.49),
        "end": ("Silver_Bonnet", (.56,.58,.60,1), .30,.39),
        "reveal": ("Drawn_Door_Return", (.48,.49,.50,1), .46,.36),
        "trim": ("Polished_Stainless_Edges", (.61,.63,.64,1), .63,.27),
        "inner_metal": ("Brushed_Interior_Fittings", (.55,.565,.57,1), .57,.41),
        "graphite": ("Underbody_Graphite", (.035,.045,.055,1), .12,.68),
        "rubber": ("Window_Bellows", (.028,.033,.038,1), .04,.61),
        "mask": ("Black_Bombardier_Fascia", (.016,.023,.027,1), .18,.26),
        "glass": ("Tinted_Glass", (.113,.159,.178,.27 if quality=="near" else 1), .10,.17),
        "deck": ("Speckled_Charcoal_Vinyl", (.115,.109,.115,1), .02,.38),
        "seat": ("Lavender_Seat", (.371,.435,.584,1), .04,.32),
        "seat_edge": ("Seat_Shadow", (.281,.318,.424,1), .02,.45),
        "rails": ("Handrail", (.57,.602,.626,1), .70,.26),
        "ceiling": ("Ceiling_Cassette", (.70,.704,.673,1), .06,.53),
        "console": ("Driving_Desk", (.153,.183,.194,1), .09,.59),
        "lens": ("Headlight_Lens", (.75,.743,.649,1), .29,.25),
        "red": ("Marker_Red_Glass", (.41,.037,.018,1), .08,.22),
        "truck": ("B45P_Blackened_Cast_Steel", (.050,.055,.061,1), .28,.60),
        "wheel": ("Rail_Polished_Tread", (.267,.29,.315,1), .74,.27),
        "strip": ("Cove_Diffuser", (.99,.964,.896,1), 0,.39,.61),
        "warning": ("Amber_Door_Status", (.89,.49,.13,1), .02,.46,.39),
    }
    mats = {key: material("R179_" + name,rgba,metal,rough,*emission)
            for key,(name,rgba,metal,rough,*emission) in specs.items()}
    if quality != "far":
        finish_maps(mats)
    return mats


def finish_maps(mats):
    width, height = 256, 160
    rand = random.Random(179)
    steel, rough, deck = array("f"), array("f"), array("f")
    streaks = [rand.uniform(-.041,.039) for _ in range(height)]
    for y, line in enumerate(streaks):
        for x in range(width):
            mill = .554+line*.33+.012*math.cos(x*.031+y*.021)+.009*math.cos(x*.087)+rand.uniform(-.005,.005)
            steel.extend((mill*.975,mill,mill*1.022,1))
            grit = .15+rand.uniform(-.035,.035)
            if rand.random() < .091:
                grit += rand.uniform(.067,.234)
            deck.extend((grit*1.014,grit*.993,grit*1.029,1))
            polish = .335 + line*.30 + rand.uniform(-.019,.019)
            rough.extend((polish,polish,polish,1))
    for key, channel, pixels in (("side","Base Color",steel),("side","Roughness",rough),("deck","Base Color",deck)):
        image = bpy.data.images.new("R179_"+key+"_"+channel, width, height, alpha=False)
        if channel == "Roughness":
            image.colorspace_settings.name = "Non-Color"
        image.pixels.foreach_set(pixels)
        image.pack()
        texture(mats[key],image,channel)


class R179Signs(Signs):
    def stock(self,key,glow=0):
        name = "R179_Print_"+key
        mat = bpy.data.materials.get(name)
        if mat is not None:
            return mat
        mat = material(name,(.12,.13,.14,1),rough=.53,glow=glow)
        image = bpy.data.images.load(str(self.src/(key+".png")),check_existing=True)
        image.pack()
        bitmap = texture(mat,image)
        if glow:
            shader = next(node for node in mat.node_tree.nodes if node.type=="BSDF_PRINCIPLED")
            mat.node_tree.links.new(bitmap.outputs["Color"],shader.inputs["Emission Color"])
        return mat
