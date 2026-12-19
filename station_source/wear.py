"""Generate periodic, linear shader channels. Run with uv run --with numpy --with scipy --with pillow station_source/wear.py."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom

OUT = Path(__file__).resolve().parents[1] / "materials"
rng = np.random.default_rng(1877)


def field(n, rows, cols=None):
    cols = cols or rows
    samples = rng.standard_normal((rows, cols), dtype="f")
    if n == rows == cols:
        return samples
    return zoom(samples, (n/rows, n/cols), mode="grid-wrap", grid_mode=True)


def slopes(h):
    return [(np.roll(h, 1, i) - np.roll(h, -1, i)) * .5 for i in (1, 0)]


def pack(name, *channels):
    pixels = np.stack(channels, axis=2)
    Image.fromarray(np.uint8(255 * pixels.clip(0, 1))).save(OUT / (name + ".png"))


def patina():
    n = 1024
    # Long shallow ripples left by rolling and welding sheet steel.
    h = field(n, 6, 9) + .28*field(n, 13, 24) + .07*field(n, 30, 53)
    dx, dy = slopes(h)
    wash = .52*field(n, 4, 27) + .45*field(n, 9, 108) + .32*field(n, 21, 320)
    grime = sum(field(n, k)*w for k, w in zip((6, 16, 51, 132, 394, n), (.4, .38, .36, .34, .33, .3)))
    pack("patina", .5+dx*8, .5+dy*10, .5+wash*.23, .5+grime*.22)


def damage(n, pitch):
    cracks = Image.new("L", (n, n))
    draw = ImageDraw.Draw(cracks)
    # Displace the centre of each segment recursively to get branching hairline fractures.
    for _ in range(14):
        a = rng.integers(1, 7, 2)*pitch
        b = a + rng.uniform(-.86, .86, 2)*pitch
        line = np.array([a, b])
        for i in range(6):
            middle = (line[:-1] + line[1:])*.5
            middle += rng.normal(0, 9*.6**i, middle.shape)
            line = np.vstack((np.stack((line[:-1], middle), axis=1).reshape(-1, 2), b))
        draw.line([tuple(p) for p in line], fill=189, width=1)
    spots = Image.new("L", (n, n))
    draw = ImageDraw.Draw(spots)
    for _ in range(1150):
        x, y = rng.integers(10, n-10, 2)
        r = 1 + rng.exponential(1.65)
        draw.ellipse((x-r, y-.75*r, x+r, y+.75*r), fill=int(rng.uniform(35, 205)))
    return (np.asarray(cracks, "f")/255, np.asarray(spots, "f")/255)


def slabs():
    pitch = 192
    n = pitch*8
    y, x = np.indices((n, n))
    grain = field(n, n)
    grit = field(n, 712)
    fines = field(n, 231)
    dirt = field(n, 53)*.55 + field(n, 19)*.55 + field(n, 7)*.5
    cracks, spots = damage(n, pitch)
    gap = pitch/2 - np.maximum(abs((x+.5) % pitch - pitch/2), abs((y+.5) % pitch - pitch/2))
    chips = np.maximum(0, .6*grit + .7*fines + .5*dirt - 1.15)
    dist = np.maximum(gap - chips*2.7 - .18*grain, 0)
    joint = np.exp(-(dist/1.17)**2)
    stain = gaussian_filter(spots, .9, mode="wrap") * (1 + .26*grit)
    scuff = np.maximum(0, .48*dirt + .27*fines - .32)
    pits = np.maximum(0, .74*grit + .63*grain - 1.67)
    colour = rng.normal(.55, .054, (8, 8))[y//pitch, x//pitch]
    colour += .039*dirt + .022*fines + .034*grit + .038*grain
    colour -= .37*joint + .08*np.exp(-dist/6) + .43*cracks + .34*stain + .13*pits
    height = .06*fines + .024*grit + .012*grain + .31*dirt - .1*pits - 1.18*joint - .41*cracks
    dx, dy = slopes(height)
    roughness = .49 + .045*grain - .056*dirt + .18*scuff + .29*joint + .16*stain
    pack("slabs", .5+dx*.74, .5-dy*.74, colour, roughness)


if __name__ == "__main__":
    patina()
    slabs()
