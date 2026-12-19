"""B-45P truck frames, hubs, inboard motor envelopes and underfloor cases."""
import math

import r179_shell as s
from r160_mesh import box, cylinder, mesh, tube
from r160_running import wheel


def side_frame(side, along, material):
    outline = [(-1.270,.530),(-1.238,.658),(-.833,.680),(-.635,.777),(-.413,.836),
               (.420,.836),(.647,.785),(.822,.689),(1.229,.659),(1.272,.539),
               (1.110,.471),(.811,.510),(.595,.492),(-.592,.490),(-.838,.517),(-1.107,.470)]
    vertices = [(side*x,along+y,z) for x in (.873,1.116) for y,z in outline]
    n = len(outline)
    faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces.extend((j,(j+1)%n,n+(j+1)%n,n+j) for j in range(n))
    return mesh("B45P_Side_Frame",vertices,faces,material,closed=True)


def trucks(mats, quality):
    for end,along in (("Front",s.TRUCK),("Rear",-s.TRUCK)):
        tag = "Truck_"+end
        box(tag+"_Bolster",(0,along,.784),(2.14,.453,.194),mats["truck"],.021 if quality=="near" else 0)
        for side in (-1,1):
            frame = side_frame(side,along,mats["truck"])
            frame.name = tag+"_B45P_Side_Frame"
            if quality != "far":
                cylinder(tag+"_Air_Bellows",(side*.72,along,.842),(side*.72,along,1.062),
                         .206,mats["rubber"],20 if quality=="near" else 12)
                box(tag+"_Shoe_Beam",(side*1.180,along,.317),(.116,1.418,.077),mats["graphite"],.013)
            for k,axis in enumerate((along-s.AXLE*.5,along+s.AXLE*.5),1):
                prefix = f"{tag}_Axle_{k}_{side}"
                wheel(prefix+"_Wheel",side,axis,mats,{"near":"high","mid":"mid","far":"far"}[quality])
                box(prefix+"_Bearing",(side*1.063,axis,.450),(.220,.291,.266),mats["truck"],
                    .028 if quality=="near" else 0)
                if side<0:
                    cylinder(tag+"_Axle",(-1.045,axis,s.RADIUS),(1.045,axis,s.RADIUS),.080,mats["truck"],12)
                if quality == "near":
                    cylinder(prefix+"_Journal",(side*1.160,axis,.450),(side*1.190,axis,.450),
                             .106,mats["trim"],20)
                    for dy in (-.130,.130):
                        spring = [(side*(1.025+.053*math.cos(j*math.tau/8)),
                                    axis+dy+.053*math.sin(j*math.tau/8),.548+.143*j/25) for j in range(26)]
                        tube(prefix+"_Spring",spring,.010,mats["wheel"],6)
                    box(prefix+"_Brake_Shoe",(side*.902,axis-.229,.566),(.135,.118,.145),mats["graphite"],.018)
        if quality == "near":
            for shift in (-.576,.592):
                box(tag+"_MITRAC_Motor",(.090,along+shift,.456),(.699,.417,.277),mats["sill"],.027)


def underbody(mats, quality):
    box("Underfloor_Center_Sill",(0,0,.958),(1.781,17.92,.195),mats["sill"])
    cabinets = (("Line_Converter",1,-2.974,1.96,.452),("Battery",1,.310,1.283,.424),
                ("Auxiliary_Supply",-1,-3.527,1.61,.388),("Brake_Control",-1,.130,1.14,.329),
                ("Filter_Case",-1,3.257,1.614,.372))
    for label,side,y,length,height in cabinets:
        z = .966-height*.50
        box(label,(side*.884,y,z),(.753,length,height),mats["graphite"],.024 if quality=="near" else 0)
        if quality != "far":
            box(label+"_Service_Cover",(side*1.263,y,z),(.037,length-.112,height-.102),mats["sill"],.011)
        if quality == "near":
            for row in range(5):
                box(label+"_Vent",(side*1.284,y,z+(row-2)*.040),(.009,length*.67,.016),mats["rubber"])
    for end in (-1,1):
        box("Draft_Gear_Pocket",(0,end*8.766,.824),(.623,.402,.262),mats["truck"],.014)
        cylinder("Draft_Gear_Drawbar",(0,end*8.787,.768),(0,end*9.137,.768),.079,mats["truck"],12)
        box("Coupler_Head",(0,end*(s.PITCH*.5-.093),.768),(.288,.180,.178),mats["sill"],.013)
        if quality == "near":
            for side in (-1,1):
                tube("Jumper_Hose",[(side*.274,end*8.871,.961),(side*.357,end*9.058,.726),
                     (side*.264,end*9.116,.665),(side*.151,end*9.034,.718)],.025,mats["rubber"],10)


def build(mats,quality):
    underbody(mats,quality)
    trucks(mats,quality)
