"""R179 pressure shell, side portals and curved cab head in Blender coordinates."""
from r160_shell import Shell, rounded

PITCH = 18.4404
BODY_END = 9.001
SKIN = 1.481
THRESHOLD = 1.506
BOTTOM = 1.055
FLOOR = 1.138
SHOULDER = 3.153
CROWN = 3.570
WALL = .051
DOOR_WIDTH = 1.270
DOOR_HEIGHT = 1.905
DOOR_Z = FLOOR + DOOR_HEIGHT * .5
DOOR_TRAVEL = .650
CAB_PARTITION = 7.24
TRUCK = 6.7945
AXLE = 82 * .0254
RADIUS = 17 * .0254
CENTRES = {"A": (6.11, 1.78, -2.56, -6.90), "B": (6.78, 2.26, -2.26, -6.78)}
ROOF_HALF = [(0,CROWN),(.23,3.567),(.45,3.551),(.68,3.526),(.87,3.491),
             (1.041,3.444),(1.197,3.384),(1.322,3.315),(1.426,3.231),(SKIN,SHOULDER)]


def end_depth(x, end, inner=False, has_cab=False):
    bow = (.093 if has_cab else .043) * max(0.0, 1.0-(abs(x)/SKIN)**2)
    return end * (BODY_END + bow - (.047 if inner else 0))


def side_windows(kind, steps):
    rows = [("Passenger", rounded((f+r)*.5-host, 2.470, 1.236, .813, .106, steps))
            for f,r,host in zip(CENTRES[kind],CENTRES[kind][1:],(.043,-.043,.038))]
    if kind == "A":
        rows += [("Cab", rounded(7.929,2.496,.471,1.008,.079,steps))]
    return rows


def end_windows(has_cab, steps):
    if has_cab:
        return [
            rounded(.880,2.430,.815,1.167,.106,steps),
            rounded(0,2.555,.510,.904,.096,steps),
        ]
    return [rounded(x,2.515,.292,.880,.075,steps) for x in (-.876,0,.876)]


def roofline(inner):
    profile = [(-x,z) for x,z in reversed(ROOF_HALF[1:])] + ROOF_HALF
    if inner:
        return [(x*(SKIN-WALL)/SKIN,z-.036 if z>SHOULDER else z) for x,z in profile]
    return profile


def cross_section(inner):
    x = SKIN - (WALL if inner else 0)
    z = BOTTOM + (.039 if inner else 0)
    return [(-x,z),(x,z),*reversed(roofline(inner))]


def build(kind, finish, steps):
    shell = Shell()

    def depth(x, end, inner=False):
        return end_depth(x,end,inner,kind=="A" and end==1)

    openings = [rounded(y,DOOR_Z,DOOR_WIDTH,DOOR_HEIGHT,.076,steps) for y in CENTRES[kind]]
    openings.extend(window for _,window in side_windows(kind,steps))

    def side_map(side, inner):
        edge = side*(SKIN-(WALL if inner else 0))
        left, right = (depth(edge,end,inner) for end in (-1,1))
        bottom = BOTTOM + (.039 if inner else 0)
        return (lambda y,z: (edge,y,z)), [(left,bottom),(right,bottom),(right,SHOULDER),(left,SHOULDER)]

    for side in (-1,1):
        for inner in (False,True):
            mapper, outline = side_map(side,inner)
            shell.sheet(outline,openings,mapper,"inner" if inner else "side")
        outer,_ = side_map(side,False)
        inner,_ = side_map(side,True)
        for hole in openings:
            shell.join([outer(*p) for p in hole],[inner(*p) for p in hole],"reveal")

    for inner in (False,True):
        roof = roofline(inner)
        for (x,z),(b,h) in zip(roof,roof[1:]):
            shell.face([(x,depth(x,-1,inner),z),(b,depth(b,-1,inner),h),
                        (b,depth(b,1,inner),h),(x,depth(x,1,inner),z)],
                       "inner" if inner else "roof")
        # Use the same intermediate X stations as the end floor seam.
        wing = SKIN - (WALL if inner else 0)
        bottom = BOTTOM + (.039 if inner else 0)
        shell.face([(-wing,depth(-wing,-1,inner),bottom),(wing,depth(wing,-1,inner),bottom),
                    (wing,depth(wing,1,inner),bottom),(-wing,depth(-wing,1,inner),bottom)],
                   "inner" if inner else "sill")

    for end in (-1,1):
        holes = end_windows(kind=="A" and end==1,steps)
        for inner in (False,True):
            shell.sheet(cross_section(inner),holes,
                        lambda x,z:(x,depth(x,end,inner),z),"inner" if inner else "end")
        for hole in holes:
            shell.join([(x,depth(x,end),z) for x,z in hole],
                       [(x,depth(x,end,True),z) for x,z in hole],"reveal")

    primary = shell.finish(finish)
    primary.name = primary.data.name = "R179_Welded_Carbody"
    primary["car_pitch_m_game_convention"] = PITCH
    return primary
