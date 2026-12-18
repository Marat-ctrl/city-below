"""Line 1 roof decks, fare halls and street stairs. Distances are in metres.
Local x is across the tracks, s increases uptown. The final warp is shared
with the rail and platform meshes, including at the edges of stair openings.
"""
from itertools import pairwise
from math import sin, cos, pi, radians
from mathutils import Vector, geometry
import public_access
import transfer_details
import vertical_profile as levels
import fare_fixtures

STREET = 8.44
TREAD = .286
SIDES = (-1, 1)


def slab(b, material, x1, x2, a, end, bottom, top, holes=()):
    """Split a slab only where a stair actually crosses it."""
    cuts = sorted({a, end, *(s for _, _, lo, hi in holes for s in (lo, hi) if a < s < end)})
    for start, finish in pairwise(cuts):
        left = x1
        for l, r, lo, hi in sorted(holes):
            if lo >= finish or hi <= start or l >= x2 or r <= x1:
                continue
            if left < l:
                b.strip(material, (l + left)/2, start, finish, (top+bottom)/2, l-left, 1.22, top-bottom)
            left = max(left, r)
        if left < x2:
            b.strip(material, (left + x2)/2, start, finish, (top+bottom)/2, x2-left, 1.22, top-bottom)


def aperture(x, width, a, end):
    return (x - width/2, x + width/2, min(a,end), max(a,end))


def lower_aperture(x, width, a, end, paired=False):
    left, right, lo, hi = aperture(x,width,a,end)
    if paired:
        left = -2.035 - 1.14/2
    return left,right,lo,hi


def _clear_runs(x,a,end,openings):
    cuts = sorted([(max(a,lo),min(end,hi)) for left,right,lo,hi in openings if left<x<right and lo<end and hi>a])
    for lo,hi in cuts:
        if a<lo:
            yield a,lo
        a = max(a,hi)
    if a<end:
        yield a,end


def ceiling(b, openings):
    b.layer("14 | Platform ceiling and services")
    half = b.throat
    low = 4.506 if b.sf else 4.14
    slab(b, "ivory" if b.sf else "concrete", -b.outer, b.outer, -half, half, low, low+.166, openings)
    if b.sf:
        # Long recessed light coves, ventilator grilles and a segmented soffit.
        for side in SIDES:
            for x in (1.69, 3.06):
                for start,end in _clear_runs(side*x,-half,half,openings):
                    b.strip("aluminium", side*x, start, end, low-.058, .29, 1, .116)
                    b.strip("dark", side*x, start, end, low-.119, .216, 1, .012)
                for j in range(-31,32):
                    y = j*3.048
                    if any(l<side*x<r and a-1.55<y<c+1.55 for l,r,a,c in openings):
                        continue
                    for k in SIDES:
                        b.box("lamp", side*x+.048*k,y,low-.138,.051,2.88,.03)
                    b.box("nickel",side*x,y+1.47,low-.133,.248,.055,.042)
            for x in (1.35, 2.06, 2.62, 3.53):
                for start,end in _clear_runs(side*x,-half,half,openings):
                    b.strip("nickel",side*x,start,end,low-.018,.023,1,.036)
            for i in range(-15,16):
                y = i*6.096
                if any(l<side*2.35<r and a-2<y<c+2 for l,r,a,c in openings):
                    continue
                b.box("aluminium",side*2.35,y,low-.026,1.98,.034,.051)
                b.box("dark",side*2.35,y+1.37,low-.028,.382,1.72,.056)
                for j in range(-3,4):
                    b.box("nickel",side*2.35+j*.05,y+1.37,low-.067,.019,1.68,.024)
                b.box("steel",side*5.32,y,low-.083,3.54,.12,.166)
            for x in (5.81,6.1,6.39):
                b.strip("iron",side*x,-half,half,low-.114,.125,1,.132)
    else:
        # Shallow IRT cut-and-cover structure above the tracks.
        for i in range(-26,27):
            s = i*3.048
            b.box("iron",0,s,4.027,8.93,.092,.225)
            b.box("paint",0,s,3.915,8.97,.225,.037)
        for side in SIDES:
            for j in range(4):
                b.strip("iron",side*(.34+.096*j),-half,half,3.83,.061,1,.064)
            for x in (5.31,5.99,6.63):
                for a,c in pairwise(sorted({-78.486,78.486,*(v for l,r,lo,hi in openings if l<x*side<r for v in (lo,hi))})):
                    if not any(l<x*side<r and lo<(a+c)/2<hi for l,r,lo,hi in openings):
                        b.box("iron",side*x,(a+c)/2,4.112,.028,c-a,.056)
            for d in SIDES:
                b.box("concrete",side*5.32,d*78.62,1.95,3.38,.26,4.4)
                b.box("iron",side*3.76,d*79.52,1.95,.28,2.08,4.4)
        # Recess beyond the northbound stop so the tracks disappear into darkness.
        for side in SIDES:
            b.box("invert",side*3.78,98,1.87,.36,35.04,4.84)
            for rail in (-.752425,.752425):
                b.box("oxide",side*1.905+rail,98,-.079,.07,35.04,.154)
            for i in range(25):
                b.box("iron",side*1.905,81+i*.98,-.23,2.76,.19,.15)
        b.box("black",0,98,4.21,7.36,35.04,.15)
        b.box("invert",0,98,-.505,7.36,35.04,.11)
        b.box("black",0,115.5,1.88,7.6,.25,4.82)
    b.flush("Station crown")


def signboard(b, key, x, s, z, width, height, d):
    b.box("black",x,s,z,width+.04,.099,height+.034)
    b.box("steel",x,s,z+height/2+.021,width+.06,.117,.014)
    b.rect(key,x,s-.052*d,z,width,height,"S" if d==1 else "N")


def globe(b,x,y,red):
    # Revolved painted post and two-colour glass globe.
    for z, h, r in [(0,.18,.118),(.18,.15,.091),(.33,1.56,.057),(1.89,.089,.11),(1.979,.035,.137)]:
        b.rod("blackgreen",(x,y,STREET+z),(x,y,STREET+z+h),r,16)
    for k in range(-4,5):
        a,beta = k*pi/10,(k+1)*pi/10
        mat = ("red" if red else "globe") if k>=0 else "ivory"
        for j in range(18):
            def point(t,n):
                ang = n*pi/9
                return (x+.218*cos(t)*cos(ang),y+.218*cos(t)*sin(ang),STREET+2.17+.218*sin(t))
            pts = [point(a,j),point(a,j+1),point(beta,j+1),point(beta,j)]
            b.face(mat,pts[:3] if k==4 else pts)


def headhouse(b, x, a, end, width, d, name, key):
    z = STREET
    half = width/2
    gate = end + .16*d
    rear = a-.116*d
    length = abs(gate-rear)
    mid = (gate+rear)/2
    trim = "steel" if b.sf else "blackgreen"
    for side in SIDES:
        xx = x+side*(half+.092)
        # Continuous granite curb, pickets, cast posts and three horizontal rails.
        b.strip("stone",xx,min(rear,gate),max(rear,gate),z+.087,.215,1,.18)
        for height in (.24,.86,1.08):
            b.strip(trim,xx,min(rear,gate),max(rear,gate),z+height,.101,1,.068)
        for i in range(41):
            y = rear+(gate-rear)*i/40
            w = .094 if i%10==0 else .024
            b.box(trim,xx,y,z+.63,w,w,.94)
            if i%10==0:
                b.box(trim,xx,y,z+1.132,.144,.144,.072)
        globe(b,xx,gate,name=="exitonly")
        if b.sf:
            for i in range(5):
                y = rear+(gate-rear)*i/4
                b.box("steel",xx,y,z+1.66,.102,.105,3.32)
                if side<0:
                    b.box("aluminium",x,y,z+3.26,width+.68,.104,.128)
            b.box("canopy",xx,mid,z+2.08,.025,length,2.17)
            b.box("steel",xx,mid,z+3.31,.172,length+.88,.176)
            b.box("lamp",xx-side*.094,mid,z+3.196,.055,length,.041)
        else:
            b.box("blackgreen",xx,gate-d*.23,z+1.966,.097,.097,1.743)
            b.box("blackgreen",xx,gate-d*.128,z+1.83,.06,.298,.08)
        b.box(trim,xx-side*.055,gate-d*.23,z+2.569,.196,.09,.16)
        if b.sf:
            b.box(trim,xx,gate-d*.23,z+2.89,.089,.092,1.012)
    b.box("stone",x,rear,z+.089,width,.21,.18)
    for i in range(19):
        b.box(trim,x+half*(i/9-1),rear,z+.632,.035,.035,.92)
    for h in (.24,.86,1.08):
        b.box(trim,x,rear,z+h,width+.18,.115,.07)
    if b.sf:
        b.box("canopy",x,mid,z+3.37,width+.69,length+.84,.053)
        b.box("canopy",x,rear,z+2.09,width, .032,2.18)
    # Both visible street faces carry the station name, not an interior exit arrow.
    plate = name
    if b.sf and name == "headhouse":
        plate = "plaza_portal" if key == "ferry" else "battery_portal" if end > 50 else "headhouse"
    height = width * (320/1820 if plate == "plaza_portal" else .3125)
    signboard(b,plate,x,gate-.23*d,z+(2.802 if b.sf else 2.482),width,height,-d)
    b.rect(plate,x,gate-.287*d,z+(2.802 if b.sf else 2.482),width,height,"S" if d>0 else "N")
    for side in SIDES:
        if name=="greenwich" and key=="edgar" and ((x<8)==(side>0)):
            continue
        for i in range(3):
            xx = x+side*(half+1.3)
            yy = gate-d*i*2.45
            b.rod("nickel",(xx,yy,z),(xx,yy,z+.79),.081,12)
            b.rod("steel",(xx,yy,z+.79),(xx,yy,z+.855),.083,12)
            b.rod("ivory",(xx,yy,z+.64),(xx,yy,z+.705),.086,12)
    b.flush("Street entrance")


def hall(b,x,start,d,width,key,name,street_holes,central=False,twin=0,transfer=False,level_key=None):
    """Continue the lower flight through fare control to a skylit street stair."""
    z = b.level + (levels.LOWER_RISE[level_key] if b.sf else 21*.172)
    w = (10.5*.3048 if level_key=="plaza" else 3.16) if b.sf else 2.02
    room = 3.35 if b.sf else 1.87
    # The downtown middle exit is offset outside the platform wall.
    if central:
        x = -9.32
    run = 8.92 if b.sf else (6.1 if key=="rector" else 3.21)
    n = round((STREET-z)/.172) if b.sf else 22
    base = start+d*run
    end = base+d*n*TREAD
    hole = base + 1.17*d
    a = start-d*(4.88 if not central else 0)
    if twin<0:
        a = start
    low, high = sorted([a,end])
    sidewall = "enamel" if b.sf else "china"
    floor = "rose" if b.sf else "porcelain"
    if central:
        # Between the two opposing stairs, a passage bends west.
        b.box(floor,(-5.256+x+room)/2,9.144,z-.12,-5.256-x-room,2.80,.24)
        for y in [7.674,10.614]:
            b.box("steel",-7.13,y,z+.57,.82,.08,1.14)
    paired = b.sf and level_key in ("plaza","battery")
    slot = [] if central or twin<0 else [lower_aperture(x,width,a,start,paired)]
    slab(b, floor, x-room,x+room,low,high,z-.164,z,slot)
    slab(b,"ivory",x-room,x+room,min(a,hole),max(a,hole),STREET-.34,STREET-.012)
    for side in SIDES:
        xx = x+(room+.083)*side
        left,right = low,high
        if central and side>0:
            left += 2.8
        if side==twin:
            # The two southbound-facing stairs off the Uptown landing share a lobby.
            if twin>0:
                b.box("china",xx,(a+start)*.5,(z+STREET-.03)/2,.166,abs(a-start),STREET-z-.03)
        if side!=twin:
            openings = [public_access.PAID_OPENING] if transfer and side>0 else []
            cursor = left
            for cut_lo,cut_hi in openings:
                if cursor < cut_lo:
                    b.strip(sidewall,xx,cursor,cut_lo,(z+STREET-.032)/2,.166,1.22,STREET-z-.032)
                cursor = cut_hi
                header_bottom = z+3.14
                header_top = STREET-.025
                b.strip(sidewall,xx,cut_lo,cut_hi,(header_bottom+header_top)/2,
                        .166,1.22,header_top-header_bottom)
            b.strip(sidewall,xx,cursor,right,(z+STREET-.032)/2,.166,1.22,STREET-z-.032)
        left, right = max(left,min(base,a))+.008, min(right,max(base,a))-.008
        if side!=twin:
            runs = [(left,right)]
            if transfer and side>0:
                cut_lo,cut_hi = public_access.PAID_OPENING
                runs = [(left,min(cut_lo,right)),(max(cut_hi,left),right)]
            for a_trim,e_trim in runs:
                if a_trim<e_trim:
                    b.strip("charcoal",xx-.096*side,a_trim,e_trim,z+.104,.033,1,.206)
                    b.strip("burgundy" if b.sf else "paint",xx-.09*side,a_trim,e_trim,z+2.34,.024,1,.18)
        b.strip("aluminium",x+side*(room-.49),left,right,STREET-.408,.24,1,.126)
        for j in range(int(right-left)//2):
            b.box("lamp",x+side*(room-.49),left+1+j*2,STREET-.488,.156,1.83,.045)
        # Guard the outside rim, not the gap between two paired flights.
        if slot:
            gx = (slot[0][0] if side<0 else slot[0][1])+side*.045
            guard_end = start-d*.33 if paired and side<0 else start
            for i in range(6):
                b.box("steel",gx,a+(guard_end-a)*i/5,z+.548,.064,.064,1.096)
            for h in (.19,.58,1.077):
                b.strip("steel",gx,min(a,guard_end),max(a,guard_end),z+h,.056,1,.061)
        # Return walls prevent falling into the void beside the street stair.
        bx = x+side*(room+w/2)*.5
        b.strip(sidewall,bx,min(base,hole),max(base,hole),(z+STREET-.34)/2,room-w/2,1.22,STREET-z-.34)
        b.strip(sidewall,bx,min(hole,end),max(hole,end),(z+STREET-.018)/2,room-w/2,1.22,STREET-z-.018)

    b.box(sidewall,x,a-.072*d,(z+STREET-.022)/2,room*2+(.0 if twin else .32),.144,STREET-z-.022)
    b.box("concrete",x,end+.079*d,(z+STREET-.025)/2,room*2+(.0 if twin else .32),.158,STREET-z-.025)
    # Suspend the two-sided direction board with a clear 2.24 m walk underneath.
    sy = start+1.49*d
    if twin>=0:
        board_x = x+1.72 if twin>0 else x
        board_width = 2.72 if twin>0 else 2.05
        for side in SIDES:
            b.box("iron",board_x+side*.88,sy,(STREET-.34+z+2.69)/2,.04,.045,STREET-.34-z-2.69)
        signboard(b,key,board_x,sy,z+2.486,board_width,.448,d)
        b.rect(name,board_x,sy+.057*d,z+2.486,board_width,.448,"N" if d>0 else "S")
    if twin>=0:
        # Stainless fare pedestals, OMNY readers and an open wide lane on axis.
        for side in SIDES:
            for k in range(3 if b.sf else 1):
                gx = x + side*((.74 if b.sf or key=="rector" else 1.01)+k*1.04)
                gy = start+d*(4.1 if b.sf else 3.76)
                fare_fixtures.turnstile(b,gx,gy,z,d,arms=-side if k else False)
            if b.sf and side<0:
                bx = x+side*(room-.70)
                by = start+6.84*d
                fare_fixtures.booth(b,bx,by,z,d,"diagram")
    b.flush("Fare hall")
    b.stairs(x,base,d,w,n,z,(STREET-z)/n,landing=False)
    street_holes.append(aperture(x,w,hole,end))
    headhouse(b,x,hole,end,w,d,name,key)


def pavement(b, holes):
    # Two halves meet on the same global east-west line, 300 m north of South Ferry.
    # A constrained triangulation retains the edges of each real opening.
    turn = radians(-48.25 if b.sf else 17.506)
    origin = (0,0) if b.sf else (-10.056215,604.657489)
    def local(x,y):
        x,y = x-origin[0], y-origin[1]
        return Vector((x*cos(turn)-y*sin(turn),x*sin(turn)+y*cos(turn)))
    south,north = (-1300,300) if b.sf else (300,1600)
    points = [local(-1300,south),local(1300,south),local(1300,north),local(-1300,north)]
    # Keep collision triangles local around the stair lips. Very long thin
    # triangles make a capsule slide sideways at a level surface seam.
    for y in range(-120,121,5):
        for x in range(-30,31,5):
            if not any(l-.6<x<r+.6 and a-.6<y<c+.6 for l,r,a,c in holes):
                points.append(Vector(b.world(x,y,0)[:2]))
    loops = [[0,1,2,3]]
    for l,r,a,c in holes:
        cuts = [a]+[s for s in range(-110,110) if a<s<c]+[c]
        outline = [(l,s) for s in cuts]+[(r,s) for s in reversed(cuts)]
        loops.append(list(range(len(points),len(points)+len(outline))))
        points.extend(Vector(b.world(x,s,0)[:2]) for x,s in outline)
    v,_,faces,_,_,_ = geometry.delaunay_2d_cdt(points,[],loops,1,.00001)
    def inside(p, loop):
        count = 0
        for i,j in zip(loop,loop[1:]+loop[:1]):
            u,t = points[i],points[j]
            if (u.y>p.y)!=(t.y>p.y) and p.x < u.x+(p.y-u.y)*(t.x-u.x)/(t.y-u.y):
                count += 1
        return count % 2
    for f in faces:
        center = (v[f[0]]+v[f[1]]+v[f[2]]) / 3
        if any(inside(center,loop) for loop in loops[1:]):
            continue
        def height(point):
            northing = -point.x*sin(turn)+point.y*cos(turn)+origin[1]
            return levels.street(northing)
        b.face("paving",[(v[i].x,v[i].y,height(v[i])) for i in f])
        b.uvs[-3:] = [(v[i].x/4.8,v[i].y/4.8) for i in f]
    b.flush("Plaza",warp=False)


def build(b):
    global STREET
    flights = []
    holes, roads = [], []
    if b.sf:
        for start,d,key,level_key in [(-45,-1,"ferry","plaza"),(-7,1,"park","middle"),(39,1,"park","battery")]:
            flights.append((0,start,d,2.334,key,"headhouse",level_key))
    else:
        for sign in SIDES:
            for d in SIDES:
                y = 66.42 if d>0 and sign>0 else 68.93*d
                flights.append((sign*(b.wall-1.025),y,d,1.902,"rector" if d>0 else "edgar",
                                "greenwich" if sign>0 else "southbound",None))
        holes.append(aperture(-b.wall+.831,1.53,3.144,15.144))
    b.layer("15 | Fare halls and street entrances")
    for x,start,d,width,key,name,level_key in flights:
        steps = levels.flight(level_key)[0] if b.sf else 21
        STREET = levels.BATTERY if level_key=="battery" else levels.PLAZA if b.sf else levels.RECTOR
        end = start+d*TREAD*steps
        paired = b.sf and level_key in ("plaza","battery")
        holes.append(lower_aperture(x,width,start+1.21*d,end,paired))
        twin = not b.sf and x>0 and d<0
        hall(b,x,end,d,width,key,name,roads,twin=1 if twin else 0,
             transfer=b.sf and key=="ferry",level_key=level_key)
        if twin:
            hall(b,x+3.74,end,d,width,key,name,roads,twin=-1)
    if not b.sf:
        x = -b.wall+.831
        for sign in SIDES:
            b.box("china",x,9.144+sign*6.08,6.426,2.52,.166,3.98)
        b.box("china",-5.19,9.144,6.426,.14,12.16,3.98)
        for y in (5.444,12.844):
            b.box("china",-7.39,y,6.426,.12,4.60,3.98)
        b.box("ivory",-6.32,9.144,8.218,2.42,12.18,.396)
        hall(b,x,7.744,1,1.53,"rector","exitonly",roads,True)
    STREET = levels.PLAZA if b.sf else levels.RECTOR
    if b.sf:
        public_access.draw(b,roads,aperture,headhouse)
        transfer_details.build(b)
    ceiling(b,holes)
    b.layer("16 | Street")
    pavement(b,roads)
