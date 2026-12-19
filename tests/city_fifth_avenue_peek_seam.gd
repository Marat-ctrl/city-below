extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const PIN := "row-mgz3.dqab_twyt"
const STEP := 1.0/60
const PEEK_RUN := 5.40

var city: Node3D
var faults := 0


func _initialize() -> void:
    Engine.max_fps = 0
    run.call_deferred()


func expect(ok: bool, note: String) -> bool:
    if not ok:
        faults += 1
        printerr("FAIL ",note)
    return ok


func run() -> void:
    city = CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id["724"]
    city.select_station(index)
    city._choose_street_path({"id":PIN})
    var entrance: Node3D = city.street_entrance
    if not expect(is_instance_valid(entrance) and entrance.get_meta("official_id","")==PIN,
            "the Fifth Avenue stair has its published east mouth"):
        quit(faults)
        return
    var path: PackedVector3Array = entrance.walk_points()
    var i := longest_ascent(path)
    if not expect(i>0,"the interior flight exists"):
        quit(faults)
        return
    var from := path[i-1]
    var to := path[i]
    var span := Vector2(from.x-to.x,from.z-to.z).length()
    expect(span>65 and to.y-from.y>25,"both trials take the full interior flight to the same landing")
    var finishes := []
    for mesh: MeshInstance3D in entrance.find_children("PassageFinishes*","MeshInstance3D",true,false):
        for surface in range(mesh.mesh.get_surface_count()):
            finishes.append(hash(mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]))
    print("Fifth Avenue route and render fingerprints ",hash(path)," / ",hash(finishes))
    city._inside_street_entrance = true
    city._sync_street_links()
    await physics_frame
    await physics_frame

    check_support(from,to,span)
    for sprinting: bool in [true,false]:
        city.body.global_position = from+Vector3.UP*.044
        city.body.velocity = Vector3.ZERO
        await physics_frame
        await physics_frame
        var outcome := await walk_to(to,sprinting)
        expect(outcome.arrived,"%s gets through the peek joint" % ("sprint" if sprinting else "walk"))
        print("Fifth Avenue %s: %d ticks, max %.3f m, feet %s" %
            ["sprint" if sprinting else "walk",outcome.ticks,outcome.stride,city.body.global_position])
        if outcome.arrived:
            var landing := await walk_to(path[i+1],sprinting)
            expect(landing.arrived,"the capsule can step off the incline onto the landing")
    for distance in [5.67,5.69,5.71]:
        city.body.global_position = from.lerp(to,1.0-float(distance)/span)+Vector3.UP*.024
        city.body.velocity = Vector3.ZERO
        await physics_frame
        await physics_frame
        var near_join := await walk_to(to,true)
        expect(near_join.arrived,"sprinting can restart %.2f m before the upper landing" % distance)
    print("Fifth Avenue peek joint: %d failures." % faults)
    quit(faults)


func longest_ascent(path: PackedVector3Array) -> int:
    var best := 0
    for i in range(1,path.size()):
        if path[i].y-path[i-1].y>0 and (best==0 or path[i].y-path[i-1].y>path[best].y-path[best-1].y):
            best = i
    return best


func check_support(from: Vector3,to: Vector3,span: float) -> void:
    var space := root.world_3d.direct_space_state
    var max_above := -INF
    var bridge_before := {}
    for step in range(-14,15):
        var left := PEEK_RUN+float(step)*.01
        var at := from.lerp(to,1.0-left/span)
        var probe := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.22,at-Vector3.UP*.22,1,[city.body.get_rid()])
        var hit := space.intersect_ray(probe)
        if not expect(not hit.is_empty(),"the peek joint has floor at every centimetre"): continue
        var rise: float = hit.position.y-at.y
        if rise>max_above:
            max_above = rise
            bridge_before = hit
    if not bridge_before.is_empty():
        print("Peek join maximum rise above grade: %.4f m" % max_above)
        describe_face(bridge_before)
    expect(max_above<.012,"the collision patch does not project above the intended flight grade")


func describe_face(hit: Dictionary) -> void:
    var body := hit.collider as CollisionObject3D
    var face := int(hit.get("face_index",-1))
    var shape_number := int(hit.shape)
    var owner := body.shape_find_owner(shape_number)
    var node := body.shape_owner_get_owner(owner) as CollisionShape3D
    var shape := node.shape as ConcavePolygonShape3D
    if shape==null or face<0: return
    var verts := shape.get_faces()
    var at := face*3
    if at+2>=verts.size(): return
    print("Peek contact ",body.get_path()," shape ",shape_number," face ",face,
        " normal ",hit.normal," vertices ",node.to_global(verts[at]),", ",node.to_global(verts[at+1]),", ",node.to_global(verts[at+2]))


func walk_to(target: Vector3,sprinting: bool) -> Dictionary:
    var max_stride := 0.0
    var stopped := 0
    for tick in range(3400):
        var feet: Vector3 = city.body.global_position
        var offset := target-feet
        var close := absf(offset.y)<.32
        offset.y = 0
        if offset.length()<.10 and close and city.body.is_on_floor():
            return {"arrived":true,"ticks":tick,"stride":max_stride}
        if offset.length()>.10: city.body.rotation.y = atan2(-offset.x,-offset.z)
        await physics_frame
        city.walk_step(STEP,Vector2(0,-1),false,sprinting)
        var stride: float = feet.distance_to(city.body.global_position)
        max_stride = maxf(max_stride,stride)
        if not expect(stride<.24,"walking never jumps the capsule across the joint"):
            break
        stopped = stopped+1 if stride<.001 else 0
        if stopped>=20:
            var delta: Vector3 = offset.normalized()*city.walk_speed(3.05,sprinting)*STEP
            var motion := KinematicCollision3D.new()
            if city.body.test_move(city.body.global_transform,delta,motion):
                print("Body contact ",motion.get_collider().get_path()," shape ",motion.get_collider_shape_index(),
                    " normal ",motion.get_normal()," at ",motion.get_position())
            return {"arrived":false,"ticks":tick,"stride":max_stride}
    return {"arrived":false,"ticks":3400,"stride":max_stride}
