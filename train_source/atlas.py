"""Baked material tiles. Coordinates in pixels from the bottom left, before glTF's V flip."""
RES = 2048
BORDER = 10
NUMBERS = [2411, 2412, 2413, 2414, 2415, 1876, 1877, 1878, 1879, 1880]
RECTS = {
    "nyct": (0, 0, 1024, 1280),
    "301": (0, 1280, 1024, 512),
    "Forged steel": (0, 1792, 256, 256),
    "Truck • casting": (256, 1792, 256, 256),
    "Parkerised steel": (512, 1792, 256, 256),
    "Speckled non-slip floor": (768, 1792, 256, 256),
    "Terminals": (1024, 0, 1024, 256),
    "One": (1024, 256, 384, 576),
    "MTA": (1408, 256, 384, 384),
    "US": (1408, 640, 320, 192),
    "Fibreglass": (1024, 832, 512, 384),
    "Priority": (1536, 832, 512, 160),
    "Redband": (1792, 256, 256, 96),
    "Intake": (1792, 448, 256, 192),
    "Trim": (1792, 352, 256, 96),
}
for i, n in enumerate(NUMBERS):
    RECTS[str(n)] = (1024 + 256*(i//5), 1248 + 112*(i%5), 256, 112)
for i, name in enumerate(["Keep", "Lean", "Hold", "Feet", "Cross"]):
    RECTS[name] = (1536, 992 + i*72, 512, 72)
for i, name in enumerate([
        "Amber polyester", "Bright machined edge", "Brushed nickel", "Elastomer",
        "Fluted grille", "Moulding", "Rear marker", "Ruby lens",
        "Safety glass", "Safety ochre", "Satin trim", "Truck • weathered",
        "Unlit destination box", "Vermilion polyester", "Warm white light", "Headlamp"]):
    RECTS[name] = (1024 + 128*(i%8), 1792 + 128*(i//8), 128, 128)


def key(name):
    return name.removeprefix("NYCT • ").split(" • ")[0] if not name.startswith("Truck") else name


def tile(label):
    x, y, w, h = RECTS[label]
    return ((x+BORDER)/RES, (y+BORDER)/RES, (w-2*BORDER)/RES, (h-2*BORDER)/RES)
