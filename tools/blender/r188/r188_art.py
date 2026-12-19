"""Original R188 raster signs and material maps; no reference pixels are reused."""
import math
import random

import bpy
import r142_surface as raster

from build_r211 import mat, box, cyl
from r188_body import BASE,CROWN,END,SIDE,INNER,CAB_WALL,DOORS,quad

raster.FONT.update({"X":(17,17,10,4,10,17,17),"Q":(14,17,17,17,21,18,13),
                    "Z":(31,1,2,4,8,16,31),"-":(0,0,0,31,0,0,0),
                    "/":(1,2,2,4,8,8,16),".":(0,0,0,0,0,4,4),
                    ">":(16,8,4,2,4,8,16),"<":(1,2,4,8,4,2,1)})

CABS = (7811,7815,7816,7821)
B = (7813,7814,7817,7818,7819)
C = (7812,7820)
SERIAL = {"A":7811,"B":7813,"C":7812}
LED = (.95,.311,.043)
PORCELAIN = (.709,.727,.700)
DOT_OFF = (.012,.014,.014)


def bitmap(material,data,emission=False,repeat=False):
    node=raster.attach(material,data)
    node.extension="REPEAT" if repeat else "EXTEND"
    if emission:
        shade=material.node_tree.nodes["Principled BSDF"]
        material.node_tree.links.new(node.outputs["Color"],shade.inputs["Emission Color"])


def gray(value):
    return value*.978,value*.998,value*1.024


def material_set(role,tier):
    close=tier!="far"
    p={
        "steel":mat("R188 Kawasaki Brushed Stainless",(.548,.576,.595,1),metal=.61,rough=.33),
        "face":mat("R188 Black Fiberglass and Silver Lower Mask",(.020,.022,.023,1),metal=.17,rough=.33),
        "sheet_seam":mat("R188 Folded Sheet Joints",(.112,.131,.143,1),metal=.36,rough=.42),
        "leaf":mat("R188 Sliding Steel",(.542,.578,.602,1),metal=.60,rough=.32),
        "trim":mat("R188 Polished Steel",(.616,.643,.663,1),metal=.70,rough=.27),
        "satin":mat("R188 Satin Steel",(.404,.426,.435,1),metal=.54,rough=.36),
        "warm_trim":mat("R188 Warm Satin Window Return",(.521,.533,.493,1),metal=.44,rough=.34),
        "seal":mat("R188 EPDM Roof and End Seals",(.019,.024,.027,1),rough=.46),
        "door_rubber":mat("R188 Soft Window and Door Gasket",(.031,.041,.046,1),rough=.54),
        "glass":mat("R188 Flushing Passenger Glazing",(.154,.204,.186,.23),metal=.05,rough=.16),
        "cab_glass":mat("R188 Laminated Cab Glass",(.120,.187,.178,.33),metal=.04,rough=.18),
        "opaque_glass":mat("R188 Dark Distant Glass",(.059,.091,.092,1),metal=.30,rough=.20),
        "wall":mat("R188 Off-White Saloon Lining",(*PORCELAIN,1),rough=.49),
        "ceiling":mat("R188 Ceiling Enamel",(.639,.665,.667,1),rough=.44),
        "seat":mat("R188 Powder Blue Formed Benches",(.271,.389,.581,1),rough=.29),
        "floor":mat("R188 Anthracite Anti-Slip Floor",(.183,.168,.146,1),rough=.47),
        "dark":mat("R188 Black Equipment Enamel",(.046,.060,.064,1),metal=.15,rough=.56),
        "frame":mat("R188 Weathered Truck Frame",(.119,.123,.119,1),metal=.46,rough=.58),
        "rust":mat("R188 Rust-Tinted Cast Iron",(.222,.158,.104,1),metal=.38,rough=.58),
        "tread":mat("R188 Rolled Wheel Tread",(.314,.330,.337,1),metal=.59,rough=.31),
        "safety":mat("R188 Warm-Yellow Sill",(.747,.512,.083,1),rough=.62),
        "red_panel":mat("R188 Crimson Lamp Carrier",(.254,.034,.029,1),metal=.19,rough=.38),
        "headlamp":mat("R188 Warm White Headlight",(.91,.855,.682,1),rough=.23,emission=2.2),
        "marker":mat("R188 Dark Red Lens",(.211,.018,.012,1),rough=.29),
        "status":mat("R188 Door Status Beacon",(.292,.020,.013,1),rough=.27),
        "light":mat("R188 Opal Saloon Diffuser",(.892,.912,.872,1),rough=.34,emission=1.6),
        "roof":mat("R188 Kawasaki Roof Equipment",(.263,.302,.328,1),metal=.42,rough=.52),
        "hose":mat("R188 Flexible Conduit",(.047,.036,.027,1),rough=.57),
        "bullet":mat("R188 Flushing Front Indicator",(.018,.019,.018,1),rough=.32,emission=.8),
    }

    def mask(x,y):
        band=(y+.5)/128.0
        z=BASE+band*(CROWN-BASE)
        # Real black fiberglass brow spans the outside windows; lower sill stays silver.
        tone=(.589,.610,.617) if z<2.039+.082*(abs(x-63.5)/63.5)**1.5 else (.066,.079,.086)
        return tuple(v*(.984+.022*math.cos(x/16.0)) for v in tone)
    bitmap(p["face"],raster.image("R188 Cab Two-Tone Original",128,128,mask))
    def ring_pixel(x,y):
        dx,dy=x-63.5,y-63.5
        r=math.hypot(dx,dy)
        a=(x-45)//8
        b=(93-y)//9
        if (47<r<53 or (0<=a<5 and 0<=b<7 and raster.FONT["7"][b]&(16>>a)))                 and (x%5!=4 and y%5!=4):
            return .97,.293,.177
        return DOT_OFF
    bitmap(p["bullet"],raster.image("R188 Original Route 7 LED",128,128,ring_pixel),True)

    if close:
        def brushed(x,y):
            stripe=(((y*1151+y*y*761)%1231)/1230.-.5)*.045
            broad=math.sin(.020*x+.9*math.sin(y*.241))*.023
            fade=.047*max(0,1-y/70)+.025*max(0,(y-223)/32)
            return gray(.737+stripe+broad-fade)
        bitmap(p["steel"],raster.image("R188 Kawasaki Stainless Patina",256,256,brushed),repeat=True)
        rng=random.Random(1887811)
        def speckle(x,y):
            rough=.225+rng.uniform(-.041,.051)+(rng.uniform(.06,.22) if rng.random()<.028 else 0)
            return rough*1.021,rough*.980,rough*.949
        bitmap(p["floor"],raster.image("R188 Anthracite Original Tread",128,128,speckle),repeat=True)
        p.update({
            "serial":mat("R188 Serial Plate",(.028,.028,.028,1),rough=.48),
            "side_display":mat("R188 Amber Destination",(.024,.017,.013,1),rough=.39,emission=.85),
            "saloon_display":mat("R188 Flushing Interior LED",(.019,.017,.013,1),rough=.40,emission=.72),
            "strip":mat("R188 Flushing Strip Map",(.040,.049,.051,1),rough=.54),
            "warning":mat("R188 Door Notice Raster",(.025,.027,.028,1),rough=.55),
            "flag":mat("R188 Recreated US Flag",(.415,.419,.415,1),rough=.54),
            "numbering":mat("R188 Rail Equipment Labels",(.129,.129,.125,1),rough=.52),
            "poster":mat("R188 Original Wayfinding Panel",(.221,.244,.268,1),rough=.53),
        })
        def text(mat_key,name,wh,texts,fg,bg,emission=False):
            bitmap(p[mat_key],raster.pixel_text(*wh,texts,fg,bg,name),emission)
        bitmap(p["serial"],number_bitmap(SERIAL[role]))
        text("side_display","R188 Side LED Original",(256,64),
             [("7  FLUSHING",13,8,3),("MAIN ST",13,39,2)],LED,DOT_OFF,True)
        text("saloon_display","R188 Saloon LED Original",(256,64),
             [("THIS IS A 7 TRAIN",10,8,2),("FLUSHING MAIN ST",10,38,2)],LED,DOT_OFF,True)
        text("warning","R188 Door Safety Original",(128,32),
             [("DO NOT LEAN",8,5,1),("ON THE DOORS",8,19,1)],(.905,.915,.919),(.071,.077,.081))
        text("numbering","R188 Original Equipment Disclaimer",(128,48),
             [("KAWASAKI",11,10,2),("EQUIPMENT",12,29,1)],(.718,.743,.751),(.124,.139,.140))
        text("poster","R188 NYC Transfer Info Original",(256,128),
             [("FLUSHING LINE",17,15,2),("LOCAL AND EXPRESS",18,46,2),
              ("KEEP AISLES CLEAR",17,80,2)],(.85,.89,.93),(.099,.112,.170))
        def strip_pixel(x,y):
            dot=min(abs(x-(21+17*j)) for j in range(28))
            if 24<y<36 and dot*dot+(y-30)**2<16: return .909,.919,.931
            if abs(y-30)<2 and 19<x<482: return .666,.246,.521
            if 12<y<17 and 17<x<490 and ((x-15)%17)<9: return .441,.471,.494
            return .075,.088,.100
        bitmap(p["strip"],raster.image("R188 Original Flushing Strip Layout",512,64,strip_pixel))
        def flag(x,y):
            stripe=int(y*13/63)
            if x<54 and y>28:
                row=(y-28)//5
                dx=(x-2-2*(row%2))%8
                if dx in (1,2) and y%5 in (0,1): return .95,.94,.88
                return .18,.26,.45
            return (.85,.836,.81) if stripe%2 else (.604,.180,.178)
        bitmap(p["flag"],raster.image("R188 Original Small US Flag",104,63,flag))
    return p


def number_bitmap(serial):
    return raster.pixel_text(128,48,[(str(serial),19,10,4)],(.904,.922,.926),(.038,.044,.052),
                             f"R188 Fleet Number {serial}")


def save_serials(target):
    for serial in range(7811,7822):
        pic=number_bitmap(serial)
        pic.filepath_raw=str(target/f"r188-number-{serial}.png")
        pic.file_format="PNG"
        pic.save()


def side_quad(name,side,x,y,z,width,height,material):
    return quad(name,[(side*x,y-side*width*.5,z-height*.5),
                      (side*x,y+side*width*.5,z-height*.5),
                      (side*x,y+side*width*.5,z+height*.5),
                      (side*x,y-side*width*.5,z+height*.5)],material)


def markings(role,tier,p):
    if tier=="far":
        return
    for side in (-1,1):
        handed=1 if role=="A" or side==1 else -1
        for anchor in (-6.218,5.984):
            y=handed*anchor
            if any(abs(y-d)<.885 for d in DOORS[role][side]):
                y-=handed*.164
            side_quad("Car_Number",side,SIDE+.006,y,2.966,.390,.143,p["serial"])
        flag_y=handed*5.648
        side_quad("R188 Flag Vinyl",side,SIDE+.005,flag_y,2.674,.244,.150,p["flag"])
        y=handed*1.866
        z=3.085
        box("R188 Side Destination Recess",(side*(SIDE-.004),y,z),
            (.036,1.286,.177),p["seal"],.006)
        side_quad("R188 Side Destination Raster",side,SIDE+.016,y,z,1.227,.129,p["side_display"])
        if tier=="near":
            for y in DOORS[role][side]:
                side_quad("R188 Aperture Safety Instructions",side,INNER-.016,y+.736,2.944,
                          .176,.075,p["warning"])
            for dy in (-2.890,2.038):
                y=handed*dy
                side_quad("R188 Concession-Free Wayfinding",side,INNER-.017,y,3.092,.682,.211,p["poster"])
                box("R188 Window Poster Retainer",(side*(INNER-.003),y,3.092),
                    (.020,.701,.230),p["warm_trim"],.005)
            side_quad("R188 Cab Subsystem Identification",side,SIDE+.006,-handed*6.765,1.378,
                      .272,.091,p["numbering"])
    y=-(END-.117) if role=="A" else -(END-.129)
    box("R188 Saloon Bulkhead Readout Housing",(0,y,3.087),(1.105,.075,.169),p["seal"],.011)
    quad("R188 Saloon Readout Atlas",[(-.519,y+.038,3.014),(.519,y+.038,3.014),
                                     (.519,y+.038,3.160),(-.519,y+.038,3.160)],p["saloon_display"])
