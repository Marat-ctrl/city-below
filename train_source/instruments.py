"""Draw print on the three small cab gauges. Needles move in Godot."""
from math import cos, sin, radians
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

image = Image.new("RGBA",(1536,512))
pen = ImageDraw.Draw(image)
def font(size):
    return ImageFont.truetype(sys.argv[1], size)

for i,(label,limit,major) in enumerate([("BRAKE", 60, 6),("MPH",60,6),("POWER",100,5)]):
    x,y = 256+512*i,256
    def disc(radius,color):
        pen.ellipse((x-radius,y-radius,x+radius,y+radius),color)
    disc(177,"#142029")
    disc(170,"#848e91")
    disc(165,"#273036")
    disc(154,"#fcf1d5")
    disc(147,"#353837")
    disc(144,"#fcf1d5")
    for k in range(major*5+1):
        a = radians(140 + 260*k/(major*5))
        def at(r):
            return (x+cos(a)*r,y+sin(a)*r)
        bold = k%5==0
        col = "#c43020" if k>=major*5-3 else "#142029"
        pen.line((at(142), at(119 if bold else 130)),col,6 if bold else 3)
        if bold: pen.text(at(99), str(round(limit*k/(major*5))),fill=col,font=font(26),anchor='mm')
    pen.text((x,y+60),label,fill="#222629",font=font(25),anchor="mm")
    pen.text((x,y+90),["PSI","NYCT","%"][i],fill="#7a4c35",font=font(17),anchor="mm")
    disc(15,"#292725")
image.save(Path(__file__).resolve().parents[1]/"assets/trains/r62a_dials.png")
