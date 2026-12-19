"""South Ferry's public connection to Whitehall, not a surveyed BMT model."""

from math import ceil

from vertical_profile import PLAZA, LOWER_RISE
import fare_fixtures
from south_seals import _volume

STREET = PLAZA
PAID_OPENING = (-61.76, -58.96)


def _tile_room(b, x1, x2, s1, s2, z, ceiling, west=(), south=(), north=()):
    """A continuous slab with openings in selected tile walls."""
    def spans(a, end, holes):
        for lo, hi in sorted(holes):
            if a < lo:
                yield a, lo
            a = max(a, hi)
        if a < end:
            yield a, end

    b.box("rose", (x1+x2)/2, (s1+s2)/2, z-.10, x2-x1, s2-s1, .20)
    b.box("ivory", (x1+x2)/2, (s1+s2)/2, ceiling+.065, x2-x1, s2-s1, .13)
    clear = ceiling-z
    for x, doors in [(x1,west),(x2,())]:
        for lo,hi in spans(s1,s2,doors):
            xx = x + (-.078 if x == x1 else .078)
            b.strip("enamel",xx,lo,hi,z+clear/2,.156,1.22,clear)
            b.strip("charcoal",x+(.005 if x == x1 else -.005),lo,hi,z+.075,.023,1.22,.15)
    for s, doors in [(s1,south),(s2,north)]:
        for lo,hi in spans(x1,x2,doors):
            ss = s+(-.078 if s == s1 else .078)
            b.box("enamel",(lo+hi)/2,ss,z+clear/2,hi-lo,.156,clear)
    for row in range(ceil((s2-s1)/3)):
        s = min(s1+1.3+row*3,s2-.38)
        for col in range(ceil((x2-x1)/4)):
            x = min(x1+1.3+col*4,x2-.38)
            b.box("aluminium",x,s,ceiling-.025,.92,.49,.068)
            b.box("lamp",x,s,ceiling-.066,.84,.41,.022)
    b.flush("Paid transfer concourse")


def _stair_walls(b,x,start,end,width,low,high):
    for side in [-1,1]:
        xx=x+side*(width/2+.086)
        b.strip("enamel",xx,min(start,end),max(start,end),(low+high)/2,.172,1.22,high-low)
        b.strip("charcoal",xx-side*.09,min(start,end),max(start,end),low+.075,.038,1.22,.15)
    b.flush("Whitehall stair walls")


def draw(b, roads, aperture, headhouse):
    b.layer("17 | South Ferry paid transfer and Whitehall landing")
    z = b.level + LOWER_RISE["plaza"]
    ceiling = z + 3.154
    lo,hi = PAID_OPENING
    # The 2011 survey confirms this connection and shared fare control, not its chainage.
    b.box("rose",13.475,(lo+hi)/2,z-.09,20.25,hi-lo,.18)
    b.strip("enamel",13.475,lo-.09,lo+.065,(z+ceiling)/2,20.25,1.22,ceiling-z)
    b.strip("enamel",13.475,hi-.065,hi+.09,(z+ceiling)/2,20.25,1.22,ceiling-z)
    b.box("ivory",13.475,(lo+hi)/2,ceiling+.08,20.25,hi-lo,.16)
    for x in [5,8.6,12.2,15.8,19.4,22.6]:
        b.box("lamp",x,(lo+hi)/2,ceiling-.026,1.78,.25,.031)
    b.flush("Whitehall transfer corridor")
    _tile_room(b,23.60,43.1,-66.82,-52.1,z,ceiling,
               west=((lo,hi),),south=((30.085,31.915),),north=((36.6,39.4),))
    # The street branch crosses fare control; the BMT branch stays behind it.
    for side in [-1,1]:
        x = 31.0+side*.80
        fare_fixtures.turnstile(b,x,-64.11,z,-1,arms=False)
    b.flush("Whitehall street fare control")
    steps = 35
    rise = (STREET-z)/steps
    x,start,width = 31.0,-65.2,6*.3048
    end = start-steps*.286
    _stair_walls(b,x,-66.82,end,width,z-.12,STREET+.15)
    b.stairs(x,start,-1,width,steps,z,rise,landing=False)
    roads.append(aperture(x,width+0.012,-66.68,end))
    headhouse(b,x,-66.68,end,width,-1,"whitehall_portal","ferry")

    # ES311 connects the upper and lower Whitehall public mezzanines.
    rise = 22*.3048
    steps = 39
    stair_x, low, width = 38.0,-52.1+steps*.286,2.80
    landing_y = z-rise
    _tile_room(b,33.8,42.2,low+.02,-25.5,landing_y,landing_y+3.1,south=((36.6,39.4),))
    _stair_walls(b,stair_x,low,-52.15,width,landing_y-.12,z+2.55)
    def underside(s):
        return z + 2.48 + (landing_y-z)*max(0.0,min(1.0,(s+52.1)/(low+52.1)))
    _volume(b,"ivory",stair_x-width/2-.14,stair_x+width/2+.14,
            -52.32,low+.24,underside,lambda s: underside(s)+.17)
    # Close the triangular daylight seams where the inclined soffit meets each deck.
    for at, depth, roof in [(-52.16,.22,ceiling),(low+.14,.19,landing_y+3.10)]:
        lip = underside(at)+.085
        high = roof+.045
        b.box("ivory",stair_x,at,(high+lip)/2,width+.28,depth,high-lip)
    b.flush("Whitehall solid stair soffit")
    b.stairs(stair_x,low,-1,width,steps,landing_y,rise/steps,landing=False)
    b.box("rose",stair_x,low,landing_y-.092,width,.43,.184)
    b.flush("Whitehall transfer landing")
