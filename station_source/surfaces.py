"""Generate original tile, metal, stone, safety and wayfinding maps for the station meshes."""

import csv
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

out = Path(__file__).parent / "maps"
out.mkdir(exist_ok=True)
fonts = Path("/System/Library/Fonts/Supplemental")
rng = np.random.default_rng(411)
cream = "#f3dfaf"
ink = "#15171a"
white = "#f6f5f0"
red = "#b6352e"


def label(im, box, word, color=white, font="Helvetica"):
    x, y, w, h = box
    signage = font in ("Helvetica","Arial Narrow Bold")
    path = Path("/System/Library/Fonts/HelveticaNeue.ttc") if signage else fonts / (font + ".ttf")
    ft = ImageFont.truetype(str(path), int(max(100, h * 1.6)), index=10 if signage else 0)
    bounds = ft.getbbox(word)
    mask = Image.new("L", (bounds[2] - bounds[0], bounds[3] - bounds[1]))
    ImageDraw.Draw(mask).text((-bounds[0], -bounds[1]), word, font=ft, fill=255)
    if signage:
        scale = min(w/mask.width,h/mask.height)
        ww,hh = max(1,round(scale*mask.width)),max(1,round(scale*mask.height))
        im.paste(color,(x,y+(h-hh)//2,x+ww,y+(h-hh)//2+hh),mask.resize((ww,hh),Image.Resampling.LANCZOS))
    else:
        im.paste(color,(x,y,x+w,y+h),mask.resize((w,h),Image.Resampling.LANCZOS))


def save(name, im):
    im.save(out / (name + ".png"))


def byte(a):
    return Image.fromarray(np.uint8(np.clip(a, 0, 255)))


def normal(name, h, amount=1):
    y, x = [(np.roll(h, 1, k) - np.roll(h, -1, k)) * amount for k in (0, 1)]
    vec = np.stack((x, -y, np.ones_like(h)), axis=2)
    save(name + "_n", byte(127.5 + 127.5 * vec / np.linalg.norm(vec, axis=2, keepdims=True)))


def clouds(n, sz):
    return np.asarray(
        Image.fromarray(rng.normal(size=(sz, sz)).astype("f")).resize((n, n), Image.Resampling.BICUBIC)
    )


def tile(name, base, count, speck, shine):
    n = 512
    y, x = np.indices((n, n))
    pitch = n // count
    gap = np.minimum.reduce([x % pitch, y % pitch, pitch - 1 - x % pitch, pitch - 1 - y % pitch])
    color = np.array(base, dtype=float) + rng.normal(0, 4, (count, count, 1))[y // pitch, x // pitch]
    grain = rng.normal(size=(n, n)) + clouds(n, 230) * 0.8
    if name == "rose":
        grain += np.where(grain < -1.5, -1.7, 0)
    if name == "porcelain":
        color[(y // pitch + x // pitch * 3) % 11 == 4] -= 25
    tone = grain * speck + clouds(n, 12) * 2 - 35 * np.exp(-gap / 1.6)
    save(name, byte(np.where((gap < 1)[:, :, None], np.array(base) * 0.54, color) + tone[:, :, None]))
    normal(name, 1 - np.exp(-gap / 2) + grain * 0.002 * speck + clouds(n, 24) * 0.013, shine)


tile("rose", (153, 130, 113), 4, 17, 0.47)
tile("porcelain", (195, 188, 171), 4, 5, 0.65)
tile("china", (231, 230, 222), 8, 1, 0.62)
tile("sage", (131, 145, 128), 8, 1, 0.62)
tile("enamel", (226, 225, 217), 2, 1, 0.42)
tile("charcoal", (76, 69, 65), 4, 6, 0.45)
for name, col, noise in [
    ("concrete", (148, 145, 133), 10),
    ("oxide", (103, 72, 54), 12),
    ("invert", (77, 75, 69), 14),
    ("paint", (83, 101, 83), 3),
    ("wood", (126, 82, 53), 9),
    ("iron", (59, 56, 53), 5),
]:
    n = 512
    g = clouds(n, 8) * 0.55 + clouds(n, 52) * 0.44 + clouds(n, 270) * 0.6 + rng.normal(size=(n, n)) * 0.7
    if name == "wood":
        g += np.asarray(Image.fromarray(clouds(n, 230)).resize((n, 7)).resize((n, n))) * 2
        g += np.sin(np.indices((n, n))[1] * 0.54 + clouds(n, 8)) * 0.4
    save(name, byte(col + (g * noise)[:, :, None]))

# 2 ft warning strip with a periodic raised dome pattern and panel joints.
y, x = np.indices((512, 512))
r = np.hypot((x + 0.5) % 42.666667 - 21.333, (y + 0.5) % 42.666667 - 21.333)
gap = np.minimum.reduce((x, y, 511 - x, 511 - y))
bump = np.clip((11 - r) / 3.8, 0, 1)
h = bump * 2 + np.clip(gap / 3, 0, 1)
save(
    "edge",
    byte(
        (235, 175, 39)
        + (
            rng.normal(0, 4, r.shape)
            + 9 * bump
            - 32 * np.exp(-gap / 2)
            - 19 * np.exp(-(((r - 12) / 2) ** 2))
        )[:, :, None]
    ),
)
normal("edge", h, 0.8)


# Glass tesserae laid over the name tablet and ornamental frieze.
def mosaic(name, im, pitch):
    a = np.asarray(im).astype(float)
    sy, sx = a.shape[:2]
    y, x = np.indices((sy, sx))
    light = np.mean(a, axis=2)
    g = rng.normal(size=(sy // pitch + 1, sx // pitch + 1))[y // pitch, x // pitch]
    a += (g * np.where(light < 102, 23, 12) + rng.normal(0, 3, size=light.shape))[:, :, None]
    lines = ((x % pitch == 0) | (y % pitch == 0))[:, :, None]
    a = np.where(lines, a * 0.38 + 56, a)
    a += np.where((y % pitch == 1) | (x % pitch == 1), 11, 0)[:, :, None]
    save(name, byte(a))


im = Image.new("RGB", (2048, 448), "#9d8271")
d = ImageDraw.Draw(im)
for offset, col in [(6, "#ad9381"), (48, "#813f34"), (78, "#303447"), (96, "#ceba90"), (108, "#515743")]:
    d.rectangle((offset, offset, 2047 - offset, 447 - offset), col)
for i in range(0, 2048, 48):
    for j in (0, 400):
        d.rectangle((i, j, i + 47, j + 47), outline="#634e44", width=3)
for j in range(0, 448, 48):
    for i in (0, 2000):
        d.rectangle((i, j, i + 47, j + 47), outline="#634e44", width=3)
label(im, (152, 131, 1750, 202), "RECTOR ST.", "#202522", "Times New Roman")
label(im, (146, 124, 1750, 202), "RECTOR ST.", cream, "Times New Roman")
mosaic("tablet", im, 12)
for show_r in (True, False):
    im = Image.new("RGB", (1536, 256), "#cbb38e")
    d = ImageDraw.Draw(im)
    for a, b, col in [
        (0, 18, "#682e25"),
        (18, 42, "#eed09b"),
        (42, 54, "#662d2a"),
        (54, 66, "#292d3c"),
        (232, 244, "#2c303f"),
        (244, 256, "#722f23"),
    ]:
        d.rectangle((0, a, 1536, b - 1), col)
    for i in range(0, 1536, 64):
        d.rectangle((i, 18, i + 9, 43), "#753629")
    for cx in [585, 951] if show_r else [768]:
        for w, h, col in [(135, 82, "#27263c"), (117, 82, "#e1c66e")]:
            d.polygon([(cx - w, 149 - h), (cx + w, 149 - h), (cx, 149 + h)], col)
            d.polygon([(cx - w, 149 + h), (cx + w, 149 + h), (cx, 149 - h)], col)
        for w, h, col in [(61, 83, "#30253c"), (47, 64, "#89392c")]:
            d.polygon([(cx - w, 149), (cx, 149 - h), (cx + w, 149), (cx, 149 + h)], col)
    if show_r:
        for w, h, col in [(146, 121, "#232336"), (137, 113, cream), (124, 105, "#313b2d")]:
            d.polygon(
                [
                    (768 + w, 134),
                    (768 + w // 2, 134 - h),
                    (768 - w // 2, 134 - h),
                    (768 - w, 134),
                    (768 - w // 2, 134 + h),
                    (768 + w // 2, 134 + h),
                ],
                col,
            )
        label(im, (690, 58, 158, 150), "R", cream, "Times New Roman")
    mosaic("monogram" if show_r else "trim", im, 10)

im = Image.new("RGB", (1024, 256), "#e1e0d9")
label(im, (58, 70, 908, 116), "South Ferry", "#25242b", "Arial Narrow Bold")
save("south", im)
im = Image.new("RGB", (1024, 128), "#e1e0d9")
for i in range(-1, 8):
    x = i * 128
    ImageDraw.Draw(im).polygon([(x, 127), (x + 61, 127), (x + 113, 0), (x + 52, 0)], "#a62c26")
save("stripe", im)
for key, words in [("rc", ("Rector", "Street")), ("sf", ("South", "Ferry"))]:
    im = Image.new("RGB", (384, 384), ink)
    d = ImageDraw.Draw(im)
    d.line((0, 35, 384, 35), fill="#747578", width=2)
    label(im, (14, 47, 334, 85), words[0])
    label(im, (14, 147, 324 if key == "rc" else 282, 98), words[1])
    save(key, im)
for key, a, b in [
    ("rector", "Rector St", "Greenwich St"),
    ("edgar", "Edgar St", "Morris St"),
    ("park", "Battery Park", "State St"),
    ("ferry", "Staten Island", "Ferry"),
]:
    im = Image.new("RGB", (1024, 224), ink)
    d = ImageDraw.Draw(im)
    d.rectangle((188, 15, 388, 223), "#c32428")
    d.polygon(
        [
            (80, 190),
            (80, 88),
            (36, 131),
            (12, 108),
            (99, 23),
            (185, 108),
            (161, 131),
            (117, 88),
            (117, 190),
        ],
        white,
    )
    label(im, (197, 27, 178, 70), "Exit")
    lines = ("South Ferry","Whitehall St","State St, Battery Park") if key=="park" else (a,b)
    step = 60 if len(lines)==3 else 85
    for j, word in enumerate(lines):
        label(im,(407,26+step*j,min(570,len(word)*46),step-8),word)
    d.line((0, 15, 1024, 15), "#e0e0e0", 3)
    save(key, im)
im = Image.new("RGB", (1024, 244), ink)
d = ImageDraw.Draw(im)
d.ellipse((25, 28, 210, 213), "#cb2639")
label(im, (86, 52, 55, 128), "1")
label(im, (243, 26, 737, 72), "To Van Cortlandt Pk")
label(im, (243, 103, 491, 62), "242 Street")
label(im, (243, 171, 286, 45), "all times")
save("uptown", im)

# Station information: a local diagram derived from this project's MTA stop list.

rows = list(csv.DictReader((out.parents[1] / "data" / "line-1-stations.csv").open()))
im = Image.new("RGB", (768, 1056), "#f6f1e8")
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 767, 176), ink)
d.ellipse((35, 35, 142, 142), "#d22635")
label(im, (69, 54, 30, 70), "1")
label(im, (182, 41, 476, 61), "Broadway – 7 Av")
label(im, (182, 115, 237, 33), "Local service")
d.line((74, 212, 74, 993), fill="#c52b36", width=14)
for i, row in enumerate(reversed(rows[:14])):
    y = 227 + i * 58
    d.ellipse((61, y - 13, 87, y + 13), fill=white, outline=ink, width=4)
    d.text((127, y - 22), row["name"], font=ImageFont.truetype(str(fonts / "Arial Bold.ttf"), 35), fill=ink)
    d.line((126, y + 29, 724, y + 29), fill="#aaa99e", width=1)
save("diagram", im)
im = Image.new("RGB", (512, 706), "#163458")
d = ImageDraw.Draw(im)
label(im, (33, 39, 430, 54), "Staten Island", white)
label(im, (33, 107, 223, 70), "Ferry", "#ffc550")
d.ellipse((190, 220, 444, 474), fill="#f18f48")
for x in range(0, 512, 24):
    top = int(476 - rng.random() * 80)
    if x == 96:
        top = 275
        d.line((x + 10, 219, x + 10, 294), "#56859e", 3)
    d.rectangle((x, top, x + 20, 507), "#56859e")
d.rectangle((0, 504, 512, 705), "#0a6b80")
for i in range(50):
    x, y = rng.integers(0, 512), rng.integers(517, 702)
    d.line((x, y, x + 41, y), fill="#3596a8", width=3)
d.polygon([(43, 505), (470, 505), (408, 572), (96, 572)], "#e7652b")
d.rectangle((92, 431, 420, 505), "#f5ae41")
for x in range(100, 409, 28):
    for y in (441, 474):
        d.rectangle((x, y, x + 19, y + 20), "#172e46")
d.rectangle((187, 384, 305, 430), "#f5ae41")
d.line((240, 317, 240, 385), "#181f32", 5)
for x in range(196, 286, 23):
    d.rectangle((x, 393, x + 17, 416), "#172e46")
label(im, (36, 630, 437, 39), "Whitehall Terminal", white)
save("poster", im)
im = Image.new("RGB", (384, 896), "#eeede6")
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 384, 210), "#1676a5")
label(im, (29, 27, 321, 65), "Help", white)
label(im, (29, 102, 321, 65), "Point", white)
for i in range(12):
    for j in range(7):
        x = 52 + i * 25
        y = 244 + j * 22
        d.ellipse((x, y, x + 10, y + 10), fill=ink)
for y, word, col in [(430, "Emergency", "#cf3536"), (657, "Information", "#298449")]:
    label(im, (25, y, 334, 52), word, ink)
    d.ellipse((130, y + 70, 254, y + 194), fill=col, outline=ink, width=5)
save("help", im)
im = Image.new("RGB", (448, 576), "#ece9e1")
d = ImageDraw.Draw(im)
label(im, (28, 25, 364, 81), "Trash", ink)
label(im, (28, 119, 394, 61), "is a problem.", ink)
label(im, (30, 236, 369, 46), "Please use the", ink)
label(im, (30, 304, 285, 45), "litter bins.", ink)
d.rectangle((22, 489, 426, 541), fill="#223957")
save("trash", im)

# Street level globe entrances and overhead station signs.
tile("paving", (166, 162, 154), 4, 9, 0.6)
for key, name, line in [
    ("headhouse", "South Ferry Subway Station", ""),
    ("greenwich", "Rector Street Station", "Uptown & The Bronx"),
    ("southbound", "Rector Street Station", "To South Ferry"),
    ("exitonly", "Exit Only", "Rector Street Station"),
]:
    im = Image.new("RGB", (1024, 320), "#101315")
    d = ImageDraw.Draw(im)
    d.rectangle((0, 15, 1024, 21), "#fcfdfc")
    label(im, (28, 42, 470 if key != "headhouse" else 566, 89), name)
    if line:
        label(im, (31, 188, 726, 62), line)
    d.ellipse((795, 62, 993, 260), "#e52b29")
    label(im, (858, 100, 54, 117), "1")
    save(key, im)

def route_bullet(im, x, y, letter, diameter=96):
    color = "#ee352e" if letter=="1" else "#fccc0a"
    text = "#fafafa" if letter=="1" else "#171717"
    ImageDraw.Draw(im).ellipse((x,y,x+diameter,y+diameter),fill=color)
    ft = ImageFont.truetype("/System/Library/Fonts/HelveticaNeue.ttc", round(.71*diameter), index=10)
    ImageDraw.Draw(im).text((x+diameter/2,y+diameter/2),letter,fill=text,font=ft,anchor="mm")


def portal_plate(key, rows, width, routes):
    im = Image.new("RGB",(width,320),"#101315")
    ImageDraw.Draw(im).rectangle((0,13,width,20),fill="#f3f4f3")
    for x,y,w,h,word in rows:
        label(im,(x,y,w,h),word)
    for x,letter in routes:
        route_bullet(im,x,98,letter,103)
    save(key, im)


portal_plate("plaza_portal", [
    (24,95,540,95,"South Ferry Station"),(698,95,232,95,"Subway"),
    (965,95,590,95,"Whitehall St Station"),
], 1820,[(565,"1"),(1558,"R"),(1684,"W")])
portal_plate("battery_portal", [
    (24,65,780,98,"South Ferry Subway Station"),(24,178,460,74,"Elevator"),
],1024,[(881,"1")])
portal_plate("whitehall_portal", [(25,83,725,92,"Whitehall St Station"),(25,175,450,62,"Subway")],
             1024,[(770,"R"),(895,"W")])

source = out.parent / "poster_originals"
poster_ids = ["53230882647","53232055978","53232056028","53232251465","53232251470","53232251500"]
for index,poster_id in enumerate(poster_ids):
    path = source/(poster_id+".jpg")
    if not path.is_file():
        continue
    art = ImageOps.contain(Image.open(path).convert("RGB"),(520,748),Image.Resampling.LANCZOS)
    mount = Image.new("RGB",(544,768),"#242528")
    mount.paste(art,((544-art.width)//2,(768-art.height)//2))
    save(f"advert_{index}",mount)


# Cast-in-place tunnel lining. U climbs the wall, V follows the chainage.
n = 1024
v,u = np.indices((n,n))
cast = clouds(n, 12)*9 + clouds(n, 41)*6 + clouds(n, 275)*8 + rng.normal(size=(n,n))*6
streak = np.asarray(Image.fromarray(rng.normal(size=(220,7)).astype("f")).resize((n,n),Image.Resampling.BICUBIC))
joint = np.minimum(v % 256, 256-v % 256)
panel = np.minimum(u % 128, 128-u % 128)
ties = np.hypot((u+64)%128 - 48, (v+64)%128 - 45)
cast += -46*np.exp(-joint/3) -22*np.exp(-panel/2) -58*np.exp(-ties/6)
cast -= 27*np.maximum(0,streak) + 35*(np.abs(u-512)/512)**3
img = byte(np.array([122,116,105]) + cast[:,:,None])
img.save(out.parent.parent / 'materials' / 'lining.jpg',quality=91)
