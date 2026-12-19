extends SceneTree

const JOINT := "res://scripts/manhattan/r211t_gangway.gd"
const PITCH := 18.4404
const TRUCK := 6.7945
const RADIUS := 132.0
const FLOOR := 1.1557
const DECK_EDGE := 8.9625
const HALF_WIDTH := .44
const WALK := .033

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func rail(s: float) -> Vector3:
    var angle := s/RADIUS
    return Vector3(RADIUS*(1.0-cos(angle)),.024*s+.48*sin(s/26.0),RADIUS*sin(angle))


func poses(offset: float) -> Array[Transform3D]:
    var consist: Array[Transform3D] = []
    for i in 5:
        var s := offset+i*PITCH
        var first := rail(s-TRUCK)
        var last := rail(s+TRUCK)
        var along := (last-first).normalized()
        var right := Vector3.UP.cross(along).normalized()
        consist.append(Transform3D(Basis(right,along.cross(right),along),(first+last)*.5))
    return consist


func test_geometry(kit: GDScript, consist: Array[Transform3D]) -> void:
    expect(kit.fit(consist,0,"R160B").is_empty(),"closed-end stock cannot grow a gangway")
    expect(kit.fit(consist,-1,"R211T").is_empty(),"first outer cab cannot be crossed")
    expect(kit.fit(consist,4,"R211T").is_empty(),"last outer cab cannot be crossed")
    var coupled := consist.duplicate()
    coupled.append_array(poses(5.0*PITCH))
    expect(kit.fit(coupled,4,"R211T").is_empty(),"different five-car units cannot be bridged")
    for index in 4:
        var joint: Dictionary = kit.fit(consist,index,"R211T")
        expect(not joint.is_empty(),"curved and graded joint %d validates" % index)
        if joint.is_empty(): continue
        for across: float in [-HALF_WIDTH,0,HALF_WIDTH]:
            var first := consist[index]*Vector3(across,FLOOR,DECK_EDGE)
            var last := consist[index+1]*Vector3(across,FLOOR,-DECK_EDGE)
            expect(kit.floor_at(joint,0.0,across).distance_to(first)<.00001
                and kit.floor_at(joint,1.0,across).distance_to(last)<.00001,
                "joint %d connects exact per-car tread points at x %.2f" % [index,across])
        var deck: PackedVector3Array = kit.deck_triangles(joint)
        expect(deck.size() >= 24 and deck.size()%6 == 0,"joint %d has a continuous triangulated deck" % index)
        for i in range(0,deck.size(),3):
            expect((deck[i+2]-deck[i]).cross(deck[i+1]-deck[i]).normalized().y > .90,
                "joint %d deck triangle %d faces up without a folded step" % [index,i/3])
    var torn := consist.duplicate()
    torn[1].origin += torn[0].basis.z*1.1
    expect(kit.fit(torn,0,"R211T").is_empty(),"excessive longitudinal deck gap fails closed")
    var crossed := consist.duplicate()
    crossed[1].origin -= crossed[0].basis.z*1.1
    expect(kit.fit(crossed,0,"R211T").is_empty(),"overlapping end planes fail closed")
    var skew := consist.duplicate()
    skew[1].origin += skew[0].basis.x*.56
    expect(kit.fit(skew,0,"R211T").is_empty(),"excessive lateral offset fails closed")
    var heading := consist.duplicate()
    heading[1].basis = heading[1].basis.rotated(Vector3.UP,deg_to_rad(38.0))
    expect(kit.fit(heading,0,"R211T").is_empty(),"excessive yaw is rejected")
    var vertical := consist.duplicate()
    vertical[1].origin += Vector3.UP*.43
    expect(kit.fit(vertical,0,"R211T").is_empty(),"unwalkable grade is rejected")
    var close := consist.duplicate()
    close[1].basis = close[1].basis.rotated(close[1].basis.z,deg_to_rad(23.0))
    expect(kit.fit(close,0,"R211T").is_empty(),"over-rolled end plane is rejected")


func test_walker(kit: GDScript, consist: Array[Transform3D]) -> void:
    var rider = kit.new()
    rider.place(0,Vector2(.11,DECK_EDGE-.31))
    var offset := 0.0
    var prev: Vector3 = rider.world_feet(consist)
    var joints := {}
    var peak_step := 0.0
    var peak_world_step := 0.0
    var crossed := false
    for direction: float in [1.0,-1.0]:
        for tick in 2300:
            offset += .12
            var next := poses(offset)
            var carried: Vector3 = rider.world_feet(next)
            if not rider.advance(next,Vector2(0,WALK*direction)): break
            var now: Vector3 = rider.world_feet(next)
            if not now.is_finite() or not carried.is_finite(): break
            peak_step = maxf(peak_step,now.distance_to(carried))
            peak_world_step = maxf(peak_world_step,now.distance_to(prev))
            prev = now
            if rider.joint_index >= 0: joints[rider.joint_index] = true
            if not rider.is_crossing() and rider.car_index == (4 if direction>0 else 0):
                if direction > 0.0: crossed = true
                break
    expect(crossed and rider.car_index == 0 and not rider.is_crossing() and joints.size() == 4,
        "same rider walks through all four moving joints and returns without placement")
    expect(peak_step > .030 and peak_step < .035,
        "worst walking displacement relative to moving train is %.5f m" % peak_step)
    expect(peak_world_step < .18,"worst walking plus train displacement is %.5f m" % peak_world_step)
    var misaligned = kit.new()
    misaligned.place(0,Vector2(.53,DECK_EDGE-.38))
    for tick in 30:
        misaligned.advance(consist,Vector2(0,.044))
    expect(not misaligned.is_crossing() and misaligned.car_index == 0
        and misaligned.world_feet(consist).distance_to(consist[0]*Vector3(.53,FLOOR,DECK_EDGE)) >= .23,
        "capsule outside the clear center cannot cross the shoulder")
    var torn := consist.duplicate()
    torn[1].origin += consist[0].basis.z*1.1
    var closed = kit.new()
    closed.place(0,Vector2(0,DECK_EDGE-.38))
    for tick in 30:
        closed.advance(torn,Vector2(0,.044))
    expect(not closed.is_crossing() and closed.car_index == 0,
        "an unsafe joint never changes the rider's car")
    var traversing = kit.new()
    traversing.place(0,Vector2(0,DECK_EDGE-.012))
    traversing.advance(consist,Vector2(0,.08))
    var before: Vector3 = traversing.world_feet(consist)
    expect(traversing.is_crossing() and before.is_finite(),"prepared safety fixture occupies the bridge")
    expect(not traversing.advance(torn,Vector2(0,.08))
        and traversing.is_crossing() and not traversing.world_feet(torn).is_finite()
        and traversing.world_feet(consist).is_equal_approx(before),"loss of certified deck is explicit, never a car snap")
    print("Moving R211T rider: %.5f m walking and %.5f m total per tick across %d joints." % [
        peak_step,peak_world_step,joints.size()])


func test_collision(kit: GDScript) -> void:
    var deck := StaticBody3D.new()
    root.add_child(deck)
    var shape := CollisionShape3D.new()
    deck.add_child(shape)
    for offset: float in [0.0,12.5,35.0]:
        var consist := poses(offset)
        var joint: Dictionary = kit.fit(consist,2,"R211T")
        var deck_shape := ConcavePolygonShape3D.new()
        deck_shape.set_faces(kit.deck_triangles(joint))
        shape.shape = deck_shape
        await physics_frame
        await physics_frame
        var space := root.world_3d.direct_space_state
        for mark: float in [.04,.18,.43,.69,.97]:
            for across: float in [-.17,0,.17]:
                var feet: Vector3 = kit.floor_at(joint,mark,across)
                var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.11,feet-Vector3.UP*.06)
                var contact := space.intersect_ray(ray)
                expect(not contact.is_empty() and contact.position.distance_to(feet)<.001,
                    "collision meets the moving deck at section %.2f and x %.2f" % [mark,across])
        var outside: Vector3 = kit.floor_at(joint,.5,.44)+consist[2].basis.x*.09
        var ray := PhysicsRayQueryParameters3D.create(outside+Vector3.UP*.11,outside-Vector3.UP*.06)
        expect(space.intersect_ray(ray).is_empty(),"no phantom walk floor beyond the gangway side")
    deck.queue_free()


func test_asset_treads(cab: bool) -> void:
    var asset_path := "res://assets/trains/r211t/r211t-%s.glb" % ("cab" if cab else "intermediate")
    var packed := load(asset_path) as PackedScene
    expect(packed != null,asset_path+" imported")
    if packed == null: return
    var shell := packed.instantiate()
    var car := shell.find_child("Carbody",true,false) as MeshInstance3D
    var tread := PackedVector3Array()
    for i in car.mesh.get_surface_count():
        var finish := car.mesh.surface_get_material(i)
        if finish != null and "Articulation_Tread" in finish.resource_name:
            var surface: Array = car.mesh.surface_get_arrays(i)
            for point: Vector3 in surface[Mesh.ARRAY_VERTEX]:
                tread.append(car.transform*point)
    for side: float in [-1,1]:
        var first := INF
        var last := -INF
        var half_width := 0.0
        for point in tread:
            if signf(point.z) != side or absf(point.y-FLOOR) > .001: continue
            first = minf(first,absf(point.z))
            last = maxf(last,absf(point.z))
            half_width = maxf(half_width,absf(point.x))
        if cab and side < 0:
            expect(not is_finite(first),"native cab front has no tread beyond the crew compartment")
        else:
            expect(absf(first-DECK_EDGE)<.001 and absf(last-.5*PITCH)<.001 and half_width >= HALF_WIDTH,
                "imported %s end %.0f shares the bridge deck height and tread alignment" % [
                    "cab" if cab else "intermediate",side])
    shell.free()


func run() -> void:
    if not ResourceLoader.exists(JOINT):
        expect(false,"moving R211T geometry is not available")
        quit(1)
        return
    var kit := load(JOINT) as GDScript
    var consist := poses(0.0)
    test_geometry(kit,consist)
    test_walker(kit,consist)
    await test_collision(kit)
    if "--assets" in OS.get_cmdline_user_args():
        test_asset_treads(true)
        test_asset_treads(false)
    print("Moving R211T gangway: %d/%d checks passed." % [checks-failures,checks])
    quit(1 if failures else 0)
