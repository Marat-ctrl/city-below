"""Lavender benches, articulated handrails, coved fluorescents and closed-end passenger interior."""
import r179_shell as s
from r160_mesh import box, cylinder, mesh, tube, uv_world


def seat(side, along, length, mats, quality):
    foot = s.FLOOR
    section = [(1.394,foot+.940),(1.354,foot+.926),(1.311,foot+.857),(1.280,foot+.605),
               (1.249,foot+.521),(1.174,foot+.477),(1.001,foot+.470),(.918,foot+.488),
               (.863,foot+.504),(.824,foot+.480),(.830,foot+.442),(.909,foot+.410),
               (1.158,foot+.419),(1.336,foot+.468),(1.387,foot+.521)]
    vertices = [(side*x,along+y,z) for y in (-length/2,length/2) for x,z in section]
    n = len(section)
    faces = [tuple(reversed(range(n))),tuple(range(n,n*2))]
    faces.extend((j,(j+1)%n,n+(j+1)%n,n+j) for j in range(n))
    sub = mesh("Molded_Lavender_Bench",vertices,faces,mats["seat"],range(2,len(faces)),closed=True)
    if quality == "near":
        bevel = sub.modifiers.new("Molded_Edge_Radius","BEVEL")
        bevel.width = .021
        bevel.segments = 2
        bevel.harden_normals = True
    box("Seat_Stainless_Plinth",(side*1.241,along,foot+.190),(.329,length-.13,.384),mats["inner_metal"],
        .028 if quality=="near" else 0)


def seat_bays(kind, mats, signs, quality):
    for side in (-1,1):
        interior_face = "left" if side>0 else "right"
        for slot,(front,rear) in enumerate(zip(s.CENTRES[kind],s.CENTRES[kind][1:])):
            mid = (front+rear)*.5
            width = front-rear-s.DOOR_WIDTH-.17
            seat(side,mid,width,mats,quality)
            if quality == "near":
                if slot == 1:
                    signs.plate("Priority_Seating_Print","priority",(side*1.425,mid,2.966),
                                .389,.063,interior_face)
                for end in (-1,1):
                    y = mid+end*(width*.5-.066)
                    z = s.FLOOR
                    tube("Bent_End_Guard",[(side*x,y,z+height)
                         for x,height in ((1.387,.150),(.914,.150),(.862,.239),(.862,1.002),
                                          (.901,1.089),(1.018,1.108),(1.402,.942))],.018,mats["rails"],10)
                    for r in (.392,.566,.735,.890):
                        tube("Seat_Guard_Horizontal",[(side*.881,y,z+r),(side*1.375,y,z+r-.020)],
                             .012,mats["rails"],8)
                    tube("Doorway_Curved_Grab",[(side*1.328,y,z+.04),(side*1.100,y,z+.27),
                         (side*.942,y,z+.64),(side*.889,y,z+1.020),(side*.931,y,z+1.492),
                         (side*1.065,y,z+1.777),(side*1.249,y,z+2.059)],.018,mats["rails"],10)
                board_y = mid+(front-rear)*.290
                box("Saloon_Poster_Frame",(side*1.418,board_y,2.445),(.023,.365,.631),mats["inner_metal"],.009)
                signs.plate("Passenger_Notice","notice",(side*1.404,board_y,2.445),.312,.572,interior_face)
        rear = s.CENTRES[kind][-1] - .80
        seat(side,(rear-8.772)*.5,rear+8.772-.18,mats,quality)
        if kind=="B":
            front = s.CENTRES[kind][0]+.80
            seat(side,(front+8.772)*.5,8.772-front-.18,mats,quality)


def ceiling(mats, signs, kind, quality):
    forward = s.CAB_PARTITION-.026 if kind=="A" else 8.903
    aft = -8.922
    length = forward-aft
    middle = (forward+aft)*.5
    box("Ceiling_Center_Panels",(0,middle,3.365),(1.275,length,.049),mats["ceiling"])
    for side in (-1,1):
        profile = [(side*.614,3.341),(side*.813,3.329),(side*1.042,3.274),
                   (side*1.219,3.207),(side*1.408,3.161)]
        vertices = [(x,y,z) for x,z in profile for y in (aft,forward)]
        faces = [(j,j+1,j+3,j+2) for j in range(0,len(vertices)-2,2)]
        if side < 0:
            faces = [loop[::-1] for loop in faces]
        mesh("Coved_Ceiling_Trim",vertices,faces,mats["ceiling"],smooth=True)
        box("Fluorescent_Cove_White",(side*1.066,middle,3.260),(.127,length-.08,.030),mats["strip"],.007)
        box("Ventilation_Return_Slot",(side*.439,middle,3.335),(.044,length-.04,.012),mats["rubber"])
        if quality == "near":
            inside = "left" if side>0 else "right"
            for y in (-4.65,.24,4.569):
                if y < forward-.8:
                    signs.plate("FIND_Line_Diagram","find",(side*1.402,y,3.071),1.247,.150,inside,.46)
                    tube("Overhead_Handrail",[(side*1.227,y-1.11,3.204),
                         (side*1.060,y-1.073,3.096),(side*1.060,y+1.073,3.096),
                         (side*1.227,y+1.11,3.204)],.018,mats["rails"],8)
    if quality == "near":
        for y in (-6.913,-3.571,-.277,3.073,6.019):
            cylinder("Center_Grab_Pole",(0,y,s.FLOOR),(0,y,3.346),.022,mats["rails"],12)
            tube("Center_Ceiling_Parallel_Grab",[(-.038,y,3.074),(-.190,y+.053,3.088),
                 (-.252,y+.261,3.140),(-.251,y+.411,3.265),(-.238,y+.416,3.348)],.018,mats["rails"],10)
    if quality != "far":
        for end,y in ((1,forward-.068),(-1,aft+.056)):
            signs.plate("Bulkhead_Destination","bulkhead",(0,y,3.208),1.263,.188,
                        "back" if end>0 else "front",.74)


def cab(mats, signs, quality, steps):
    if quality != "near":
        return
    y = s.CAB_PARTITION
    box("Cab_Partition_Left",(-.948,y,2.186),(.945,.063,2.096),mats["inner_metal"],.012)
    box("Cab_Partition_Right",(.892,y,2.186),(1.065,.063,2.096),mats["inner_metal"],.012)
    box("Cab_Partition_Header",(-.052,y,3.215),(.840,.062,.160),mats["inner_metal"],.009)
    box("Cab_Interior_Access_Leaf",(-.055,y+.008,2.159),(.807,.045,2.003),mats["inner_metal"],.018)
    box("Driving_Desk",(.806,8.444,1.983),(1.191,.615,.169),mats["console"],.041)
    box("Driver_Equipment_Cabinet",(1.19,7.53,1.719),(.414,.70,1.107),mats["sill"],.026)
    box("Cab_Display_Console",(.895,8.694,2.136),(.578,.122,.221),mats["rubber"],.025)
    signs.plate("Driver_Display","cab-display",(.895,8.624,2.134),.468,.168,"back",.46)
    cylinder("Seat_Pedestal",(.816,7.978,s.FLOOR),(.816,7.978,1.569),.099,mats["sill"],16)
    box("Cab_Seat_Pad",(.817,7.981,1.597),(.479,.438,.101),mats["console"],.037)
    box("Cab_Seat_Back",(.817,7.779,1.825),(.462,.079,.497),mats["console"],.032)
    cylinder("Controller_Lever_Base",(.522,8.426,2.047),(.522,8.426,2.122),.065,mats["graphite"],16)
    tube("Controller_Handle",[(.522,8.426,2.113),(.518,8.378,2.204),(.489,8.328,2.225)],
         .026,mats["rubber"],12)
    for i in range(6):
        cylinder("Cab_Tactile_Button",(.624+i*.073,8.328,2.062),(.624+i*.073,8.328,2.083),
                 .019,mats["red"] if i==0 else mats["trim"],12)


def build(kind,mats,signs,quality,steps):
    if quality=="far":
        return
    deck = box("Continuous_Passenger_Floor",(0,0,s.FLOOR-.029),(2*(s.SKIN-.043),17.928,.058),mats["deck"])
    uv_world(deck,(0,1),(1.8,2.2))
    seat_bays(kind,mats,signs,quality)
    ceiling(mats,signs,kind,quality)
    if kind=="A":
        cab(mats,signs,quality,steps)
