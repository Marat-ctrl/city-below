"""Line 1 roof decks, fare halls and street stairs. Distances are in metres.
Local x is across the tracks, s increases uptown. The final warp is shared
with the rail and platform meshes, including at the edges of stair openings.
"""
from itertools import pairwise
from math import sin, cos, pi, radians
from mathutils import Vector, geometry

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


def ceiling(b, openings):
    b.layer("14 | Platform ceiling and services")
    half = b.throat
    low = 4.506 if b.sf else 4.14
    slab(b, "ivory" if b.sf else "concrete", -b.outer, b.outer, -half, half, low, low+.166, openings)
    if b.sf:
        # Long recessed light coves, ventilator grilles and a segmented soffit.
        for side in SIDES:
            for x in (1.69, 3.06):
                b.strip("aluminium", side*x, -half, half, low-.058, .29, 1, .116)
                b.strip("dark", side*x, -half, half, low-.119, .216, 1, .012)
                for j in range(-31,32):
                    y = j*3.048
                    for k in SIDES:
                        b.box("lamp", side*x+.048*k,y,low-.138,.051,2.88,.03)
                    b.box("nickel",side*x,y+1.47,low-.133,.248,.055,.042)
            for x in (1.35, 2.06, 2.62, 3.53):
                b.strip("nickel",side*x,-half,half,low-.018,.023,1,.036)
            for i in range(-15,16):
                y = i*6.096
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
    # The route bullet faces pedestrians coming from the plaza.
    signboard(b,name,x,gate-.23*d,z+(2.802 if b.sf else 2.482),width,.3125*width,-d)
    b.rect(key,x,gate-.283*d,z+(2.802 if b.sf else 2.482),width-.06,.215*width,"S" if d>0 else "N")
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


def hall(b,x,start,d,width,key,name,street_holes,central=False,twin=0):
    """Continue the lower flight through fare control to a skylit street stair."""
    z = b.level + (22 if b.sf else 21)*.172
    w = 3.16 if b.sf else 2.02
    room = 3.35 if b.sf else 1.87
    # The downtown middle exit is offset outside the platform wall.
    if central:
        x = -9.32
    run = 8.92 if b.sf else (6.1 if key=="rector" else 3.21)
    n = 21 if b.sf else 22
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
    slot = [] if central or twin<0 else [aperture(x,width,a,start)]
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
            b.strip(sidewall,xx,left,right,(z+STREET-.032)/2,.166,1.22,STREET-z-.032)
        left, right = max(left,min(base,a))+.008, min(right,max(base,a))-.008
        if side!=twin:
            b.strip("charcoal",xx-.096*side,left,right,z+.104,.033,1,.206)
            b.strip("burgundy" if b.sf else "paint",xx-.09*side,left,right,z+2.34,.024,1,.18)
        b.strip("aluminium",x+side*(room-.49),left,right,STREET-.408,.24,1,.126)
        for j in range(int(right-left)//2):
            b.box("lamp",x+side*(room-.49),left+1+j*2,STREET-.488,.156,1.83,.045)
        # Guard the sides of the lower opening from the concourse.
        if not central and twin>=0:
            gx = x+side*(width/2+.045)
            for i in range(6):
                b.box("steel",gx,a+(start-a)*i/5,z+.548,.064,.064,1.096)
            for h in (.19,.58,1.077):
                b.strip("steel",gx,min(a,start),max(a,start),z+h,.056,1,.061)
        # Return walls prevent falling into the void beside the street stair.
        bx = x+side*(room+w/2)*.5
        b.strip(sidewall,bx,min(base,hole),max(base,hole),(z+STREET-.34)/2,room-w/2,1.22,STREET-z-.34)
        b.strip(sidewall,bx,min(hole,end),max(hole,end),(z+STREET-.018)/2,room-w/2,1.22,STREET-z-.018)

    b.box(sidewall,x,a-.072*d,(z+STREET-.022)/2,room*2+(.0 if twin else .32),.144,STREET-z-.022)
    b.box("concrete",x,end+.079*d,(z+STREET-.025)/2,room*2+(.0 if twin else .32),.158,STREET-z-.025)
    # Suspend the two-sided direction board with a clear 2.24 m walk underneath.
    sy = start+1.49*d
    for side in SIDES:
        b.box("iron",x+side*.88,sy,(STREET-.34+z+2.69)/2,.04,.045,STREET-.34-z-2.69)
    signboard(b,key,x,sy,z+2.486,2.05,.448,d)
    b.rect(name,x,sy+.053*d,z+2.486,1.45,.448,"N" if d>0 else "S")
    if b.sf or key=="rector" or central:
        # Stainless fare pedestals, OMNY readers and an open wide lane on axis.
        for side in SIDES:
            for k in range(3 if b.sf else 1):
                gx = x + side*(.74+k*1.04)
                gy = start+d*(4.1 if b.sf else 3.76)
                b.box("silver",gx,gy,z+.491,.282,1.414,.982)
                b.box("blackgreen",gx,gy,z+.992,.298,1.38,.074)
                b.box("steel",gx,gy,z+.147,.303,1.426,.269)
                for hand in SIDES:
                    b.box("black",gx,gy+.511*hand,z+1.053,.218,.268,.092)
                    b.box("teal",gx,gy+.511*hand,z+1.102,.157,.161,.014)
                    b.box("globe",gx,gy+.715*hand,z+.821,.105,.025,.089)
                b.rod("steel",(gx,gy,z+.808),(gx,gy+.56,z+.808),.043)
                if k:
                    b.rod("steel",(gx,gy,z+.753),(gx-side*.803,gy,z+.753),.026)
            if b.sf:
                # A glazed booth and system diagram flank the circulation space.
                bx = x+side*(room-.64)
                by = start+6.84*d
                b.box("silver",bx,by,z+.51,1.26,1.91,1.02)
                b.box("glass",bx,by,z+1.62,1.236,1.89,1.20)
                b.box("black",bx,by,z+2.35,1.33,2.006,.26)
                for u in (-.91,0,.91):
                    b.box("steel",bx-side*.623,by+u,z+1.62,.04,.043,1.24)
                b.rect("diagram" if side<0 else "poster",bx,by-.966*d,z+1.61,.71,.99,"S" if d>0 else "N")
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
        b.face("paving",[(v[i].x,v[i].y,STREET) for i in f])
        b.uvs[-3:] = [(v[i].x/4.8,v[i].y/4.8) for i in f]
    b.flush("Plaza",warp=False)


def build(b):
    flights = []
    holes, roads = [], []
    if b.sf:
        for start,d,key in [(-52,-1,"ferry"),(-7,1,"park"),(39,1,"park")]:
            flights.append((0,start,d,2.334,key,"headhouse"))
    else:
        for sign in SIDES:
            for d in SIDES:
                y = 66.42 if d>0 and sign>0 else 68.93*d
                flights.append((sign*(b.wall-1.025),y,d,1.902,"rector" if d>0 else "edgar",
                                "greenwich" if sign>0 else "southbound"))
        holes.append(aperture(-b.wall+.831,1.53,3.144,15.144))
    b.layer("15 | Fare halls and street entrances")
    for x,start,d,width,key,name in flights:
        end = start+d*TREAD*(22 if b.sf else 21)
        holes.append(aperture(x,width,start+1.21*d,end))
        twin = not b.sf and x>0 and d<0
        hall(b,x,end,d,width,key,name,roads,twin=1 if twin else 0)
        if twin:
            hall(b,x+3.74,end,d,width,key,name,roads,twin=-1)
    if not b.sf:
        # Enclose the middle landing above the two opposing stair flights.
        x = -b.wall+.831
        for sign in SIDES:
            b.box("china",x,9.144+sign*6.08,6.426,2.52,.166,3.98)
        b.box("china",-5.19,9.144,6.426,.14,12.16,3.98)
        for y in (5.444,12.844):
            b.box("china",-7.39,y,6.426,.12,4.60,3.98)
        b.box("ivory",-6.32,9.144,8.218,2.42,12.18,.396)
        hall(b,x,7.744,1,1.53,"rector","exitonly",roads,True)
    ceiling(b,holes)
    b.layer("16 | Street")
    pavement(b,roads)
