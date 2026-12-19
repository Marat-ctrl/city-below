extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const FIFTH := "row-mgz3.dqab_twyt"
const PORT := "row-k8xr_b4ma.69y6"
const CONEY := "row-35g2_bu2k.4vn3"
const OUT_ONLY := "row-nib2-3j3u.upkh"
const LIFT_REFERENCE := "row-x3iq~d3qq-wk9j"
const TERMINAL_PASSAGE := "row-dxfb_eerp-56ky"

var scene: Node3D
var checks := 0
var failures := 0


func _initialize() -> void:
    Engine.max_fps = 30
    run.call_deferred()


func expect(ok: bool, why: String) -> bool:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",why)
    return ok


func run() -> void:
    scene = City.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    if not expect(scene.has_method("travel_to_public_entrance"),"public city map travel action exists"):
        quit(failures)
        return
    var capsule: RID = scene.body.get_rid()
    var original: Vector3 = scene.body.global_position
    scene.passenger.train_id = "fixture_riding"
    scene.passenger_state = {"train_id":"fixture_riding"}
    for id: String in [LIFT_REFERENCE,TERMINAL_PASSAGE,"unrecognized"]:
        var result: Dictionary = await scene.travel_to_public_entrance(record(id))
        expect(not result.ok and not String(result.reason).is_empty(),id+" is explicitly unavailable")
        expect(scene.body.global_position==original and scene.passenger.train_id=="fixture_riding"
            and scene.passenger_state.train_id=="fixture_riding",id+" leaves position and ride intact")
    var spoof := record(FIFTH).duplicate()
    spoof.lat += .00001
    var rejected: Dictionary = await scene.travel_to_public_entrance(spoof)
    expect(not rejected.ok and scene.body.global_position==original
        and scene.passenger.train_id=="fixture_riding","a shifted pin cannot move the capsule or end a ride")

    await check_blocked_apron(original)

    for id: String in [FIFTH,PORT,OUT_ONLY,CONEY]:
        if id==PORT: scene.fly_camera.make_current()
        var result: Dictionary = await scene.travel_to_public_entrance(record(id))
        if not expect(result.ok,id+" loads an actual outward apron: "+String(result.get("reason",""))): continue
        expect(scene.body.get_rid()==capsule and scene.body.global_position==result.position and scene.street_active,
            id+" arrives on the regular walking controller with the same capsule")
        expect(not scene.arrival_deck and not scene.passenger.is_aboard() and scene.camera.current
            and not scene.fly_camera.current,id+" exits ride or flight without making a floating arrival platform")
        var door: Node3D = scene.street_entrance
        var position: Vector3 = scene.body.global_position
        var outward: Vector3 = door.street_out()
        var gap: Vector3 = position-door.street_position()
        expect(door.get_meta("official_id","")==id and gap.dot(outward)>1.2 and gap.dot(outward)<3.2,
            id+" places feet in front of the exact threshold")
        expect(not scene.terrain.street_open_at(position) and scene._flight_has_room(position)
            and not scene._landmark_footprints.contains(Vector2(position.x,position.z)),
            id+" has no street hole, blocked capsule, or landmark footprint")
        await physics_frame
        var floor := PhysicsRayQueryParameters3D.create(position+Vector3.UP*.18,position-Vector3.UP*.23,1,[capsule])
        expect(not root.world_3d.direct_space_state.intersect_ray(floor).is_empty(),id+" has physical support")
        # A map arrival must still let the player walk forward onto the street.
        scene.body.rotation.y = atan2(-outward.x,-outward.z)
        for _i in range(12):
            await physics_frame
            scene.walk_step(1.0/60,Vector2(0,-1),false)
        expect(scene.street_active and scene.body.global_position.distance_to(position)>.45,
            id+" allows ordinary street movement after arrival")
        if id==OUT_ONLY:
            var pin: Vector3 = door.street_position()
            expect(not door.entered_from_street(pin+outward,pin-outward),"map travel does not make an exit-only stair enterable")
    print("Map street travel: %d checks, %d failures." % [checks,failures])
    quit(failures)


func check_blocked_apron(original: Vector3) -> void:
    var row := record(FIFTH)
    var at: Vector3 = scene.project(row.lat,row.lon)
    at.y = scene.terrain.ground_at(at.x,at.z)+1.2
    var obstruction := StaticBody3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(8,2,8)
    var collider := CollisionShape3D.new()
    collider.shape = shape
    obstruction.add_child(collider)
    root.add_child(obstruction)
    obstruction.global_position = at
    await physics_frame
    await physics_frame
    var count: int = scene._street_links.size()
    var result: Dictionary = await scene.travel_to_public_entrance(row)
    expect(not result.ok and "безопасной площадки" in String(result.reason),
        "a solid across the entire apron prevents travel")
    expect(scene.body.global_position==original and scene.passenger.train_id=="fixture_riding"
        and scene._street_links.size()==count,"an obstructed destination leaves the player and street links intact")
    obstruction.queue_free()
    await physics_frame
    await physics_frame


func record(id: String) -> Dictionary:
    for row: Dictionary in scene.evidence.entries:
        if row.id==id: return row
    return {"id":id}
