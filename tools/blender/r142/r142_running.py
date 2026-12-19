"""Bombardier R142 running gear in meters. +Y is the No. 1 end."""

import math


TRUCK_CENTERS = (("Front", 5.4864), ("Rear", -5.4864))
WHEELBASE = 2.0828
TREAD_RADIUS = .4318
GAUGE = 1.435
COUPLER_FACE = 51.333333333333 * .3048 / 2
SILL_TOP = 1.09

# NYCT R-142 datasheet, 594-61-001: A both trucks motorized; B only No. 2.
# The same sheet shows the +X equipment silhouette; small fittings and the
# less visible opposite-side arrangement are approximated.


def _mesh(name, points, faces, material, smooth_start=None):
    import bpy
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    mesh.materials.append(material)
    if smooth_start is not None:
        for index in range(smooth_start, len(faces)):
            mesh.polygons[index].use_smooth = True
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    return part


def _side_frame(name, side, y, tier, frame):
    if tier == "near":
        outline = ((-1.23,.56),(-1.16,.695),(-.83,.705),(-.67,.753),
                   (.67,.753),(.83,.705),(1.16,.695),(1.23,.56),
                   (1.01,.535),(.80,.602),(.66,.592),(.56,.535),
                   (-.56,.535),(-.66,.592),(-.80,.602),(-1.01,.535))
    elif tier == "mid":
        outline = ((-1.23,.55),(-1.13,.70),(-.68,.754),(.68,.754),
                   (1.13,.70),(1.23,.55),(.78,.596),(.55,.535),
                   (-.55,.535),(-.78,.596))
    else:
        outline = ((-1.23,.55),(-1.09,.70),(1.09,.70),(1.23,.55),
                   (.67,.53),(-.67,.53))
    x0, x1 = sorted((side * .892, side * 1.105))
    count = len(outline)
    points = [(x, y + along, z) for x in (x0, x1) for along, z in outline]
    faces = [tuple(range(count)), tuple(reversed(range(count, 2 * count)))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((j, i, i + count, j + count))
    _mesh(name, points, faces, frame)


def _wheel(name, side, y, tier, rim, web):
    # Running circle is 34 inches; the inboard flange extends below it.
    if tier == "near":
        n = 32
        profile = ((-.068,.294),(-.068,.448),(-.051,.4578),(-.035,.446),
                   (-.020,TREAD_RADIUS),(.072,TREAD_RADIUS),(.082,.421),
                   (.082,.365),(.044,.334),(.032,.198),(.064,.119))
        splits = {4, 5, 7}
    elif tier == "mid":
        n = 16
        profile = ((-.068,.299),(-.062,.450),(-.048,.4578),(-.020,TREAD_RADIUS),
                   (.072,TREAD_RADIUS),(.082,.372),(.041,.310),(.041,.151))
        splits = {3, 4, 5}
    else:
        n = 8
        profile = ((-.056,.450),(-.020,TREAD_RADIUS),(.072,TREAD_RADIUS),(.072,.343))
        splits = {1, 2}
    points = []
    for lateral, radius in profile:
        x = side * (GAUGE / 2 + lateral)
        points.extend((x, y + radius * math.cos(angle * math.tau / n),
                       TREAD_RADIUS + radius * math.sin(angle * math.tau / n))
                      for angle in range(n))
    far_ring = n * (len(profile) - 1)
    faces = [tuple(reversed(range(n))), tuple(range(far_ring, far_ring + n))]
    for ring in range(len(profile) - 1):
        for i in range(n):
            first = ring * n + i
            second = ring * n + (i + 1) % n
            faces.append((first, second, second + n, first + n))
    if side < 0:
        faces = [face[::-1] for face in faces]
    part = _mesh(name, points, faces, rim, smooth_start=2)
    part.data.materials.append(web)
    part.data.polygons[1].material_index = 1
    for polygon in part.data.polygons[2 + (len(profile) - 4) * n:]:
        polygon.material_index = 1
    for edge in part.data.edges:
        i, j = (vertex // n for vertex in edge.vertices)
        edge.use_edge_sharp = i == j and i in splits


def _spring(name, x, y, z, frame):
    rings, sides = 26, 6
    points = []
    for ring in range(rings + 1):
        fraction = ring / rings
        turn = fraction * math.tau * 3.5
        for spoke in range(sides):
            angle = math.tau * spoke / sides
            radial = .057 + .011 * math.cos(angle)
            points.append((x + radial * math.cos(turn), y + radial * math.sin(turn),
                           z + .147 * fraction + .011 * math.sin(angle)))
    last = rings * sides
    faces = [tuple(range(sides)), tuple(reversed(range(last, last + sides)))]
    for ring in range(rings):
        for i in range(sides):
            first = ring * sides + i
            second = ring * sides + (i + 1) % sides
            faces.append((first + sides, second + sides, second, first))
    _mesh(name, points, faces, frame, smooth_start=2)


def _truck(label, y, is_powered, tier, box, cyl, materials):
    frame, dark, rubber, cast, rim = materials
    prefix = f"Truck_{label}"
    is_near = tier == "near"
    is_far = tier == "far"
    box(f"{prefix}_Transom", (0,y,.703), (1.87,.34,.17), frame)
    cyl(f"{prefix}_Pivot", (0,y,.78), (0,y,1.05), .157, cast, 12 if is_near else 8)
    for side, side_label in ((-1,"Left"),(1,"Right")):
        edge = f"{prefix}_{side_label}"
        x = side * .999
        _side_frame(f"{edge}_FabricatedFrame", side, y, tier, frame)
        if not is_far:
            cyl(f"{edge}_AirSpring", (side*.70,y,.755), (side*.70,y,.981), .19, rubber, 16 if is_near else 10)
            cyl(f"{edge}_AirSpringPlate", (side*.70,y,.965), (side*.70,y,1.014), .207, frame, 16 if is_near else 10)
            box(f"{edge}_SuspensionSeat", (side*.85,y,.764), (.38,.51,.115), frame, .009 if is_near else 0)
            box(f"{edge}_CollectorBeam", (side*1.092,y,.294), (.14,1.31,.073), dark)
            for sign in (-1,1):
                box(f"{edge}_Collector{sign:+}", (side*1.194,y+sign*.515,.228),
                    (.125,.24,.086), cast, .009 if is_near else 0)
                box(f"{edge}_CollectorHanger{sign:+}", (side*1.095,y+sign*.515,.435),
                    (.115,.115,.314), frame)
        if is_near:
            a = (side*1.107,y-.28,.584)
            b = (side*1.107,y-.08,.829)
            cyl(f"{edge}_DamperBody", a, (side*1.107,y-.16,.73), .039, cast, 10)
            cyl(f"{edge}_DamperRod", (side*1.107,y-.18,.711), b, .020, rim, 8)
            box(f"{edge}_DamperMount", (side*1.098,y-.07,.837), (.104,.153,.102), frame)

        for axial, axle_y in enumerate((y-WHEELBASE*.5,y+WHEELBASE*.5), 1):
            axle = f"{prefix}_Axle{axial}"
            name = f"{axle}_{side_label}"
            if side > 0:
                cyl(axle, (-1.015,axle_y,TREAD_RADIUS),(1.015,axle_y,TREAD_RADIUS), .075, cast, 12 if is_near else 8)
                if is_powered and not is_far:
                    motor_y = axle_y + math.copysign(.25, y-axle_y)
                    box(f"{axle}_TractionMotor", (-.19,motor_y,.459), (.57,.405,.326), dark, .020 if is_near else 0)
                    cyl(f"{axle}_GearHousing", (.07,axle_y,.448), (.43,axle_y,.448), .214, frame, 16 if is_near else 10)
                    if is_near:
                        for rib in range(4):
                            box(f"{axle}_MotorRib{rib+1}", (-.13,motor_y-.12+.08*rib,.31), (.44,.026,.037), cast)
            _wheel(f"{name}_Wheel", side, axle_y, tier, rim, cast)
            box(f"{name}_Journal", (x,axle_y,.461), (.26,.31,.248), frame, .020 if is_near else 0)
            if not is_far:
                cyl(f"{name}_JournalCap", (side*1.102,axle_y,.458),(side*1.157,axle_y,.458), .103, cast, 14 if is_near else 8)
                sense = math.copysign(1, y - axle_y)
                spring_y = axle_y + sense*.145
                if is_near:
                    cyl(f"{name}_SpringSeat", (x,spring_y,.506),(x,spring_y,.541), .077, dark, 12)
                    _spring(f"{name}_PrimarySpring",x,spring_y,.538,cast)
                    cyl(f"{name}_SpringCap", (x,spring_y,.676),(x,spring_y,.716), .080, frame, 12)
                    cyl(f"{name}_CapPlug", (side*1.151,axle_y,.458),(side*1.170,axle_y,.458), .024, rim, 6)
                else:
                    cyl(f"{name}_PrimarySpring", (x,spring_y,.523),(x,spring_y,.708), .068, dark, 8)
                box(f"{name}_TreadBrake", (side*.810,axle_y+sense*.399,.684),
                    (.155,.161,.163), cast, .009 if is_near else 0)


def _cabinet(label, side, y, size, tier, box, materials, slots=0):
    frame, dark, rubber, cast, rim = materials
    width, length, height = size
    x = side * .833
    z = 1.028 - height / 2
    box(f"Underframe_{label}", (x,y,z), size, dark, .018 if tier == "near" else 0)
    if tier == "far":
        return
    outward = side * (.833 + width/2)
    box(f"Underframe_{label}_Door", (outward,y,z), (.022,length*.93,height*.79), frame)
    if tier == "near":
        for sign in (-1,1):
            box(f"Underframe_{label}_Latch{sign:+}", (outward + side*.010,y+sign*length*.32,z),
                (.026,.038,.077), cast)
        if slots:
            box(f"Underframe_{label}_Grille", (outward + side*.015,y,z), (.012,length*.51,height*.54), rubber)
            for slot in range(slots):
                h = z + height * .38 * ((slot+.5)/slots - .5)
                box(f"Underframe_{label}_Louvre{slot+1}", (outward+side*.021,y,h),
                    (.011,length*.485,.010), cast)


def _underbody(kind, tier, box, cyl, materials):
    frame, dark, rubber, cast, rim = materials
    is_near = tier == "near"
    is_far = tier == "far"
    box("Underframe_CenterSill", (0,0,1.01), (.88,15.07,.15), dark)
    for side in (-1,1):
        box(f"Underframe_SideSill{side:+}", (side*1.168,0,1.052), (.118,15.08,.063), frame)
    if not is_far:
        for y in (-6.22,-4.21,-2.14,0.0,2.14,4.21,6.22):
            box(f"Underframe_CrossMember{y:+.2f}", (0,y,1.028), (2.31,.125,.095), frame)
    if kind == "A":
        _cabinet("BatteryBox", 1,-2.60,(.64,1.42,.235),tier,box,materials)
        _cabinet("AuxiliaryInverter", 1,1.01,(.67,1.13,.350),tier,box,materials,5)
        _cabinet("ControlBox",-1,-3.01,(.65,.94,.361),tier,box,materials)
        _cabinet("TractionConverter",-1,-.60,(.67,2.17,.429),tier,box,materials,7)
        _cabinet("AirCompressor",-1,2.79,(.60,1.18,.322),tier,box,materials,5)
        tank_y = 2.91
    else:
        _cabinet("PropulsionBox",1,-2.91,(.65,1.94,.292),tier,box,materials,7)
        _cabinet("AuxiliaryPowerUnit",1,1.03,(.67,1.31,.355),tier,box,materials,6)
        _cabinet("ElectricalCabinet",-1,-1.80,(.67,1.44,.282),tier,box,materials)
        _cabinet("AirCompressor",-1,2.52,(.58,.99,.311),tier,box,materials,4)
        tank_y = 2.76
    for index, (x, ox, length, radius) in enumerate(((.750,.00,1.42,.114),(1.019,.15,1.18,.108)),1):
        if is_far and index == 2:
            continue
        name = f"Underframe_AirReservoir{index}"
        y, z = tank_y+ox, .834
        cyl(name,(x,y-length*.5,z),(x,y+length*.5,z),radius,cast,16 if is_near else 8)
        if is_near:
            for sign in (-1,1):
                strap_y = y+sign*length*.31
                cyl(f"{name}_Band{sign:+}", (x,strap_y-.031,z),(x,strap_y+.031,z),radius+.006,rubber,12)
                box(f"{name}_Bracket{sign:+}",(x,strap_y,.989),(.14,.099,.160),frame)
    if is_near:
        for side in (-1,1):
            cyl(f"Underframe_AirLine{side:+}",(side*.46,-4.16,.855),(side*.46,4.16,.855),.017,cast,8)
            cyl(f"Underframe_CableRun{side:+}",(side*.54,-4.30,.888),(side*.54,4.30,.888),.025,rubber,8)


def _couplers(kind, tier, box, cyl, materials):
    frame, dark, rubber, cast, rim = materials
    for sign,label in ((1,"Front"),(-1,"Rear")):
        name = f"Coupler_{label}"
        is_auto = kind == "A" and sign > 0
        z = .778
        box(f"{name}_DraftGear",(0,sign*7.45,z+.052),(.48,.464,.214),dark)
        cyl(f"{name}_DrawShank",(0,sign*7.487,z),(0,sign*(COUPLER_FACE-.069),z),.073,cast,12 if tier=="near" else 8)
        depth = .177 if is_auto else .117
        box(f"{name}_Head",(0,sign*(COUPLER_FACE-depth*.5),z),
            (.301 if is_auto else .219,depth,.197 if is_auto else .132),frame,.015 if tier=="near" else 0)
        if tier == "near":
            if is_auto:
                box(f"{name}_Knuckle",(-.071,sign*(COUPLER_FACE-.060),z+.025),(.132,.108,.144),cast,.011)
            else:
                cyl(f"{name}_LinkPin",(0,sign*(COUPLER_FACE-.076),z-.078),
                    (0,sign*(COUPLER_FACE-.076),z+.080),.043,rim,10)
            for side in (-1,1):
                a=(side*.39,sign*7.53,z+.061)
                b=(side*.28,sign*7.63,z-.139)
                c=(side*.208,sign*7.733,z-.097)
                cyl(f"{name}_HoseMount{side:+}",a,b,.024,rubber,8)
                cyl(f"{name}_HoseEnd{side:+}",b,c,.024,rubber,8)


def build(kind, tier, box, cyl, mat):
    if kind not in {"A","B"} or tier not in {"near","mid","far"}:
        raise ValueError(f"Unknown R142 car or tier: {kind!r}, {tier!r}")
    materials = (
        mat("R142 Fabricated Bogie Paint",(.061,.067,.067,1),.43,.55),
        mat("R142 Underbody Graphite",(.031,.035,.037,1),.35,.61),
        mat("R142 Rubber and Air Bellows",(.026,.028,.026,1),.03,.78),
        mat("R142 Warm Cast Steel",(.128,.119,.105,1),.53,.61),
        mat("R142 Wheel Tread",(.32,.33,.34,1),.77,.36),
    )
    _underbody(kind,tier,box,cyl,materials)
    for label,y in TRUCK_CENTERS:
        _truck(label,y,kind=="A" or y<0,tier,box,cyl,materials)
    _couplers(kind,tier,box,cyl,materials)
