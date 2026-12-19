"""Close the three South Ferry platform flights at the raised mezzanine levels."""
from math import ceil, floor, hypot
from itertools import pairwise

import vertical_profile as levels


def _volume(b, material, left, right, a, end, bottom, top):
    """A curved, tapered solid with one-metre chord breaks like the platform."""
    points = [a, *range(floor(a) + 1, ceil(end)), end]
    px, py = b.TILE.get(material, (1, 1))
    for s0, s1 in pairwise(points):
        b0, b1, t0, t1 = bottom(s0), bottom(s1), top(s0), top(s1)
        width = (right - left) / px
        travel = (s1 - s0) / px
        height = ((t0 - b0) + (t1 - b1)) * .5 / py
        b.face(material, [(left,s0,b0), (left,s1,b1), (right,s1,b1), (right,s0,b0)],
               hypot(s1-s0, b1-b0)/py, width, (s0-a)/px)
        b.face(material, [(left,s0,t0), (right,s0,t0), (right,s1,t1), (left,s1,t1)],
               width, hypot(s1-s0, t1-t0)/py, v=(s0-a)/py)
        for x, flip in ((left,True), (right,False)):
            corners = [(x,s0,b0), (x,s1,b1), (x,s1,t1), (x,s0,t0)]
            b.face(material, corners, travel, height, (s0-a)/px, reverse=flip)
            if material == "enamel":
                # Grout follows the station's level courses, not the stair pitch.
                b.uvs[-4:] = [(s/px, z/py) for _,s,z in (corners[::-1] if flip else corners)]
    for s, flip in ((a,False),(end,True)):
        lo, hi = bottom(s), top(s)
        corners = [(left,s,lo), (right,s,lo), (right,s,hi), (left,s,hi)]
        b.face(material, corners, (right-left)/px, (hi-lo)/py, reverse=flip)
        if material == "enamel":
            b.uvs[-4:] = [(x/px, z/py) for x,_,z in (corners[::-1] if flip else corners)]


def build(b):
    if not b.sf:
        return
    b.layer("18 | South Ferry stair enclosure")
    for start, direction, key in ((-45,-1,"plaza"),(-7,1,"middle"),(39,1,"battery")):
        count, rise = levels.flight(key)
        run = count * .286
        end = start + direction * run
        left = -2.681 if key != "middle" else -1.221
        right = 1.221

        def step(s):
            fraction = max(0, min(1, (s-start)*direction/run))
            return b.level + rise*fraction

        def roof(s):
            return max(4.505, step(s)+2.51)

        def wall_base(s):
            return min(4.41, step(s)-.235)

        back_a, back_b = sorted((start, end+direction*.025))
        _volume(b, "concrete", left+.038, right-.038, back_a, back_b,
                lambda s: step(s)-.268, lambda s: step(s)-.140)

        a, finish = sorted((start+direction*1.15, end+direction*.025))
        for edge, dx in ((left,-1),(right,1)):
            x1, x2 = sorted((edge, edge+.135*dx))
            _volume(b,"enamel",x1,x2,a,finish,wall_base,lambda s: roof(s)+.16)
        _volume(b, "ivory", left, right, a, finish, roof, lambda s: roof(s)+.16)
        b.flush("Closed platform stair shaft")

        # Low-profile fixtures are above the clear envelope, not in the walk path.
        for offset in range(3, int(run), 4):
            s = start + direction*offset
            x = (left+right)/2
            b.box("aluminium",x,s,roof(s)-.041,.84,.18,.063)
            b.box("lamp",x,s,roof(s)-.077,.75,.12,.021)
        b.flush("Stair soffit light fittings")
