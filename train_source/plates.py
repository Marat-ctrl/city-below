"""Generate the other eight car numbers with the same type as the two source cars."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

font = ImageFont.truetype(sys.argv[1], 301)
for number in (2413, 2414, 2415, 1876, 1877, 1878, 1879, 1880):
    plate = Image.new("RGB", (768, 302), "#13151a")
    ImageDraw.Draw(plate).text((384, 137), str(number), "white", font=font, anchor="mm")
    plate.save(Path(sys.argv[2]) / f"{number}.png")
