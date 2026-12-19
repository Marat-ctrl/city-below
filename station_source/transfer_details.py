"""Wall and ceiling trim for the public Whitehall connection."""

from math import sin, tau

from public_access import PAID_OPENING
from vertical_profile import LOWER_RISE

# The Whitehall glazed blue bands and marine reliefs reference the station's
# Passages installation. The design here is new, not a copy of the artwork.
# https://www.mta.info/agency/arts-design/collection/passages

CORRIDOR_X = (3.44, 23.49)
UPPER_WALL = 43.10
LOWER_WALL = 42.20


def _wall_case(b, x, s, y, print_name, width=.82, height=1.17):
    b.box("gasket", x-.021,s,y,.043,width+.055,height+.055)
    b.box("blackgreen",x-.045,s,y,.026,width+.028,height+.028)
    b.rect(print_name,x-.059,s,y,width,height,"W")
    for dx in (-1,1):
        for dy in (-1,1):
            b.box("nickel",x-.060,s+dx*(width/2+.007),y+dy*(height/2+.008),.008,.008,.008)


def _crosswall_case(b, x, s, y, print_name):
    b.box("gasket",x,s-.022,y,.955,.047,1.30)
    b.box("blackgreen",x,s-.049,y,.913,.022,1.257)
    b.rect(print_name,x,s-.062,y,.857,1.19,"S")


def _corridor(b, floor, ceiling):
    left,right = CORRIDOR_X
    lo,hi = PAID_OPENING
    walls = (lo+.066,hi-.066)
    for side,wall in zip((1,-1),walls):
        for kind,offset,height in (("charcoal",.099,.186),("nickel",.202,.017),("teal",2.361,.066)):
            b.box(kind,(left+right)/2,wall+side*.008,floor+offset,right-left,.020,height)
        for x in (4.91,7.97,11.02,14.08,17.14,20.20,22.64):
            b.box("nickel",x,wall+side*.013,(floor+ceiling)/2,.029,.034,2.815)
        for x in ((7.15,14.30) if side>0 else (11.89,20.76)):
            b.box("dark",x,wall+side*.023,ceiling-.455,1.05,.046,.207)
            for slot in range(7):
                b.box("aluminium",x+(slot-3)*.135,wall+side*.049,ceiling-.455,.088,.010,.105)

    _crosswall_case(b,9.34,walls[1],floor+1.475,"diagram")
    _crosswall_case(b,16.22,walls[1],floor+1.475,"advert_2")
    _crosswall_case(b,21.36,walls[1],floor+1.475,"advert_4")
    for x in (3.58,23.43):
        for wall,side in zip(walls,(1,-1)):
            b.box("steel",x,wall+side*.023,(floor+ceiling)/2,.133,.050,ceiling-floor-.018)
        b.box("steel",x,(lo+hi)/2,ceiling-.037,.133,hi-lo-.138,.072)
    for x in (6.71,10.31,13.91,17.51,21.11):
        b.box("nickel",x,(lo+hi)/2,ceiling-.021,.027,hi-lo-.15,.037)
    b.flush("Whitehall passage trim and notice cases")


def _blue_course(b, wall, first, last, floor):
    colors = ("glass","teal","teal","glass","sage","teal","glass")
    for ind in range(int((last-first)/.119)):
        s = first+(ind+.5)*.119
        for row in range(3):
            glaze = colors[(ind * 3 + row * 2 + (ind//9)) % len(colors)]
            b.rect(glaze,wall-.018,s,floor+2.43+row*.075,.112,.070,"W")
    for y in (2.388,2.62):
        b.strip("nickel",wall-.006,first,last,floor+y,.025,1.22,.016)


def _harbor_relief(b, wall, s, floor):
    b.box("blackgreen",wall-.021,s,floor+1.486,.050,3.24,1.228)
    pitch = .095
    for row in range(12):
        for col in range(33):
            t = col/33
            tide = 4.1+1.15*sin(t*tau*1.4)+.53*sin(t*tau*4.1+1.2)
            if row>tide+1.1:
                glaze = "ivory" if (col+3*row)%13 else "sage"
            elif row>tide:
                glaze = "sage" if col%9 else "ivory"
            else:
                glaze = ("glass","teal","teal","glass","sage")[(2*col+row*3+(col//11))%5]
            lift = .047+.002*((col+row*2)%4)
            b.rect(glaze,wall-lift,s+(col-16)*pitch,floor+.961+row*pitch,.090,.090,"W")
    # Alternating wave crests give the panel a recognizable silhouette in side light.
    for y,phase in ((1.196,.3),(1.278,1.9)):
        for col in range(17):
            t0,t1 = col/17,(col+1)/17
            s0,s1=s-1.45+2.9*t0,s-1.45+2.9*t1
            y0,y1=(floor+y+.021*sin(t*tau*2.5+phase) for t in (t0,t1))
            b.face("bronze",[(wall-.061,s0,y0+.012),(wall-.061,s1,y1+.012),
                           (wall-.061,s1,y1),(wall-.061,s0,y0)],s1-s0,.012)


def _bin(b, x, s, floor):
    b.rod("blackgreen",(x,s,floor+.023),(x,s,floor+.786),.246,12)
    b.rod("charcoal",(x,s,floor+.774),(x,s,floor+.816),.25,12)
    b.rod("black",(x,s,floor+.815),(x,s,floor+.821),.170,12)


def _lobbies(b, upper, lower):
    _blue_course(b,UPPER_WALL,-65.20,-53.38,upper)
    _blue_course(b,LOWER_WALL,-39.10,-26.66,lower)
    for x,s,y in ((UPPER_WALL,-63.10,upper),(LOWER_WALL,-35.92,lower)):
        _wall_case(b,x,s,y+1.49,"diagram",.934,1.26)
        _bin(b,x-.38,s+1.27,y)
    _wall_case(b,UPPER_WALL,-55.21,upper+1.51,"advert_3")
    _wall_case(b,LOWER_WALL,-27.53,lower+1.49,"advert_5")
    _harbor_relief(b,UPPER_WALL,-58.88,upper)
    _harbor_relief(b,LOWER_WALL,-31.10,lower)
    b.flush("Whitehall glazed wall courses and recessed displays")


def _descending_flight(b, upper, lower):
    start,end = -52.10,-52.10+39*.286

    def floor_at(s):
        return upper+(lower-upper)*(s-start)/(end-start)

    for i in range(1,30):
        s = start+i*.36
        y = floor_at(s)+2.09
        for side in (-1,1):
            x = 38.+side*1.384
            glaze = ("glass","glass","teal","teal","teal","sage")[i%6]
            b.rect(glaze,x,s,y,.351,.071,"W" if side>0 else "E")
    for s in (-50.92,-48.88,-46.81,-44.74,-42.66):
        soffit = floor_at(s)+2.48
        # Low-profile LED fixture and faceted diffuser, attached to the slope.
        points = [(37.67,s-.10),(38.33,s-.10),(38.33,s+.10),(37.67,s+.10)]
        top = [(x,a,floor_at(a)+2.487) for x,a in points]
        bottom = [(x,a,floor_at(a)+2.418) for x,a in points]
        for k in range(4):
            j=(k+1)%4
            b.face("aluminium",[bottom[k],bottom[j],top[j],top[k]])
        b.face("lamp",bottom[::-1],.66,.20)
        b.box("nickel",38.,s,soffit-.018,.074,.254,.043)
    b.flush("Whitehall stair wall tiles and lamp housings")


def build(b):
    if not b.sf:
        return
    b.layer("17 | Whitehall public finishes")
    upper = b.level+LOWER_RISE["plaza"]
    lower = upper-22*.3048
    _corridor(b,upper,upper+3.154)
    _lobbies(b,upper,lower)
    _descending_flight(b,upper,lower)
