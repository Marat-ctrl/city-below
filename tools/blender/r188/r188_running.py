"""R188 A-division wheels, independent trucks and Kawasaki equipment volumes."""
import math
from mathutils import Vector

from build_r211 import box,cyl,mesh
from r188_body import CROWN,END,PITCH,TRUCK,WHEELBASE

GAUGE=1.435
WHEEL_RADIUS=.416
COUPLER_Y=.765


def tire(name,x,y,tier,p):
    sides={"near":26,"mid":16,"far":10}[tier]
    section=[(-.089,.217),(-.083,.326),(-.073,.380),(-.061,.406),
             (-.044,.415),(.023,.416),(.047,.418),(.067,.440),
             (.078,.437),(.079,.407),(.064,.380),(.059,.220)]
    if tier=="far":
        section=[section[i] for i in (0,3,5,7,9,11)]
    if tier=="mid":
        section=[section[i] for i in (0,2,4,5,7,9,11)]
    positions=[(dx if x<0 else -dx,math.cos(j*math.tau/sides)*r,math.sin(j*math.tau/sides)*r)
               for dx,r in section for j in range(sides)]
    faces=[tuple(range(sides)),tuple((len(section)-1)*sides+j for j in reversed(range(sides)))]
    for i in range(len(section)-1):
        for j in range(sides):
            k=(j+1)%sides
            faces.append((i*sides+j,i*sides+k,(i+1)*sides+k,(i+1)*sides+j))
    wheel=mesh(name,positions,faces,p["frame"])
    wheel.data.materials.append(p["tread"])
    wheel.data.materials.append(p["rust"])
    wheel.location=(x,y,WHEEL_RADIUS)
    for polygon in wheel.data.polygons[2:]:
        r=section[(polygon.index-2)//sides][1]
        polygon.use_smooth=True
        polygon.material_index=1 if r>.401 else 2 if r>.325 else 0
    return wheel


def spring(name,x,y,z,height,r,turns,tier,p):
    steps=int(turns*(12 if tier=="near" else 7))
    sides=7 if tier=="near" else 5
    radii=.0132 if height<.23 else .019
    coords=[]
    for i in range(steps+1):
        at=i/steps
        theta=math.tau*turns*at
        normal=Vector((math.cos(theta),math.sin(theta),0))
        centre=Vector((x,y,z+height*at))+r*normal
        for j in range(sides):
            a=math.tau*j/sides
            coords.append(centre+radii*(math.cos(a)*normal+math.sin(a)*Vector((0,0,1))))
    faces=[tuple(range(sides)),tuple(steps*sides+i for i in reversed(range(sides)))]
    for i in range(steps):
        for j in range(sides):
            k=(j+1)%sides
            faces.append((i*sides+j,i*sides+k,(i+1)*sides+k,(i+1)*sides+j))
    coil=mesh(name,coords,faces,p["rust"])
    for polygon in coil.data.polygons[2:]:
        polygon.use_smooth=True
    return coil


def trucks(role,tier,p):
    for end,along in (("Front",TRUCK),("Rear",-TRUCK)):
        label="Truck_"+end+"_"
        depth=.077 if tier=="near" else .0
        box(label+"Centre_Bolster",(0,along,.693),(1.618,.594,.222),p["frame"],depth)
        box(label+"Gearbox_Saddle",(0,along-.308,.566),(.701,.388,.251),p["dark"],depth*.62)
        for side in (-1,1):
            x=side*1.008
            box(label+"Cast_Side_Frame",(x,along,.628),(.247,2.638,.255),p["frame"],depth)
            for ahead in (-1,1):
                at=along+ahead*WHEELBASE*.5
                tire(label+"Wheel",side*GAUGE*.5,at,tier,p)
                box(label+"Axlebox",(x,at,.458),(.254,.383,.303),p["frame"],depth*.65)
                box(label+"Primary_Suspension_Cap",(x,at,.693),(.236,.361,.100),p["rust"],depth*.42)
                if side<0:
                    cyl(label+"Through_Axle",(-1.018,at,WHEEL_RADIUS),(1.018,at,WHEEL_RADIUS),
                        .066,p["tread"],14 if tier!="far" else 8)
                    cyl(label+"Traction_Motor_Packet",(-.511,at-ahead*.353,.470),(.305,at-ahead*.353,.470),
                        .219,p["dark"],18 if tier=="near" else 12)
                if tier!="far":
                    cyl(label+"Journal_End_Cap",(x,at,.463),(side*1.171,at,.463),
                        .113,p["rust"],16 if tier=="near" else 10)
                    box(label+"Primary_Brake_Frame",(side*.804,at+ahead*.366,.440),
                        (.169,.247,.245),p["frame"],depth*.37)
                    cyl(label+"Brake_Link", (side*.886,at+ahead*.256,.591),
                        (side*.886,at+ahead*.502,.705),.031,p["satin"],8)
                    for dy in (-.122,.121):
                        if tier=="near":
                            spring(label+"Coax_Primary_Coil",x,at+dy,.660,.151,.072,3.8,tier,p)
                        else:
                            cyl(label+"Primary_Spring_Silhouette",(x,at+dy,.672),(x,at+dy,.798),
                                .077,p["rust"],9)
                    if tier=="near":
                        for dy in (-.128,.128):
                            cyl(label+"Axlebox_Mounting_Bolt",(side*1.127,at+dy,.524),
                                (side*1.159,at+dy,.524),.019,p["satin"],8)
            cyl(label+"Secondary_Air_Spring",(side*.856,along,.743),(side*.856,along,.948),
                .210,p["seal"],18 if tier=="near" else 12)
            if tier=="near":
                cyl(label+"Air_Spring_End_Retainer",(side*.856,along,.933),(side*.856,along,.967),
                    .216,p["frame"],18)
                for dy in (-.300,.289):
                    cyl(label+"Lateral_Damper",(side*.886,along+dy,.909),
                        (side*1.062,along+dy*.70,.706),.029,p["tread"],10)
                box(label+"Traction_Shoe_Paddle",(side*1.142,along+.758,.257),
                    (.309,.376,.105),p["frame"],.015)
                cyl(label+"Third_Rail_Link",(side*1.170,along+.711,.283),
                    (side*1.021,along+.523,.538),.035,p["tread"],9)
                ctl=[(side*1.009,along+.452,.665),(side*1.237,along+.286,.592),
                     (side*1.206,along+.059,.532),(side*1.046,along-.293,.557)]
                for a,b in zip(ctl,ctl[1:]):
                    cyl(label+"Brake_Hose",a,b,.015,p["hose"],8)


def equipment(role,tier,p):
    # Unit role C uses the same passenger carbody with an extra CBTC equipment proxy.
    layout=[("Main_Inverter",-.696,-3.65,1.495,.621,.543),
            ("Electrical_Battery_Tray",.756,-2.14,1.099,.575,.412),
            ("Brake_Compressor_Frame",-.603,-.842,1.123,.615,.431),
            ("Door_Air_Tank",.732,.894,1.322,.582,.363),
            ("Traction_Disconnect",-.682,2.25,1.391,.672,.441),
            ("Air_Reservoir_Holder",.614,3.794,1.365,.607,.392)]
    if role=="C":
        layout.append(("C_CBTC_Equipment_Proxy",.701,-.229,.910,.599,.442))
    bevel=.034 if tier=="near" else 0
    for name,x,y,l,w,h in layout:
        box("R188_"+name,(x,y,1.065-h*.5),(w,l,h),p["dark"],bevel)
        if tier=="near":
            frontside=1 if x>0 else -1
            plate_x=x+frontside*(w*.5+.005)
            box("R188_"+name+"_Inspection_Cover",(plate_x,y,.968-h*.42),
                (.019,l*.861,h*.775),p["frame"],.012)
            for attach in (-1,1):
                for z in (.976-h*.19,.973-h*.71):
                    cyl("R188 Equipment Captive Screw",(plate_x,y+attach*l*.374,z),
                        (plate_x+frontside*.025,y+attach*l*.374,z),.015,p["satin"],8)
            if "Tank" in name:
                cyl("R188 Stainless Air Receiver",(x,y-l*.43,.795),(x,y+l*.43,.795),
                    w*.32,p["frame"],14)
            if "Inverter" in name or "CBTC" in name:
                for vent in range(7):
                    box("R188 Equipment Louver",(plate_x+frontside*.011,y+(vent-3)*l*.104,.814),
                        (.020,l*.080,.031),p["dark"],.002)
    y1,y2=-6.637,6.638
    for side in (-1,1):
        beam=(side*.443,0,.964)
        box("R188 Continuous Welded Center Underframe Beam",beam,(.195,2*END-.556,.186),p["frame"],bevel*.36)
        if tier!="far":
            for dx,z in ((.644,.979),(.594,.951),(.516,.943)):
                cyl("R188 Continuous Underframe Conduit",(side*dx,y1,z),
                     (side*dx,y2,z),.018,p["hose"],9)
        for at in (-5.191,-3.295,-1.398,1.40,3.294,5.194):
            if tier=="near":
                box("R188 Underframe Conduit Bracket",(side*.595,at,.972),(.236,.044,.035),p["frame"],.004)


def under_nose(role,tier,p):
    for end in (-1,1):
        auto=role=="A" and end>0
        box("R188 Nose Crash Steel Headstock",(0,end*(END-.176),.908),(1.764,.367,.312),
            p["frame"],.030 if tier=="near" else 0)
        box("R188 Draft Gear",(0,end*(END-.248),COUPLER_Y),(.458,.601,.301),p["dark"],.027 if tier=="near" else 0)
        tip=PITCH*.5
        cyl("R188 Coupler Shank",(0,end*(END-.206),COUPLER_Y),(0,end*(tip-.056),COUPLER_Y),
            .074,p["tread"],14 if tier!="far" else 9)
        depth=.145 if auto else .091
        box("R188 Automatic Knuckle" if auto else "R188 Semi-Permanent Coupler Head",
            (0,end*(tip-depth/2),COUPLER_Y),(.271 if auto else .189,depth,.159 if auto else .114),
            p["satin"],.019 if tier=="near" else .0)
        if tier=="near":
            for side in (-1,1):
                y0=end*(END-.238)
                pins=[(side*.372,y0,.781),(side*.431,y0+end*.185,.655),
                      (side*.284,y0+end*.350,.681),(side*.248,y0+end*.420,.704)]
                for a,b in zip(pins,pins[1:]):
                    cyl("R188 Brake and Electrical Jumpers",a,b,.019,p["hose"],9)
                box("R188 Jumper Socket",(side*.256,y0+end*.421,.705),(.080,.070,.075),p["frame"],.006)


def roof(tier,p):
    for at in (-4.615,4.217):
        bevel=.041 if tier=="near" else .024 if tier=="mid" else .0
        box("R188 Raised Kawasaki AC Service Unit",(0,at,3.543),(1.281,1.151,.155),p["roof"],bevel)
        box("R188 Roof HVAC Gasket",(0,at,3.483),(1.320,1.247,.085),p["seal"],bevel*.6)
        if tier!="far":
            for side in (-1,1):
                for i in range(6 if tier=="near" else 3):
                    y=at+(i-(2.5 if tier=="near" else 1.0))*(.140 if tier=="near" else .258)
                    box("R188 Roof Intake Louvers",(side*.563,y,3.603),
                        (.109,.079 if tier=="near" else .118,.012),p["dark"],.004)
            if tier=="near":
                for y in (at-.552,at+.549):
                    box("R188 High Visibility HVAC Hood Edge",(0,y,3.614),(1.117,.028,.012),
                        p["satin"],.003)
    if tier=="near":
        for side in (-1,1):
            for y in (-7.15,-3.64,0,3.24,6.84):
                box("R188 Roof Retaining Bracket",(side*.991,y,3.428),(.155,.111,.030),
                    p["satin"],.008)


def build(role,tier,p):
    roof(tier,p)
    equipment(role,tier,p)
    under_nose(role,tier,p)
    trucks(role,tier,p)
