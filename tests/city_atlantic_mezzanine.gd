extends SceneTree

const Station := preload("res://scripts/manhattan/station_kit.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func walk_to(scene: Node3D, at: Vector3) -> bool:
    var start: Vector3 = scene.body.global_position
    var ticks := ceili(Vector2(start.x-at.x,start.z-at.z).length()*16.0)+60
    for tick in ticks:
        var movement: Vector3 = at-scene.body.global_position
        movement.y = 0.0
        if movement.length()<.10: return true
        await physics_frame
        var delta: Vector3 = movement.normalized()*4.25
        delta.y = -.21 if scene.body.is_on_floor() else scene.body.velocity.y-.26
        scene.body.velocity = delta
        scene.body.move_and_slide()
    return false

func run() -> void:
    Engine.max_fps=0
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id["R31"]
    city.select_station(index)
    city.body.collision_mask=1
    var station: Node3D = city.station_nodes[index]
    var deck := float(station.get_meta("public_mezzanine_height_m",-1.0))
    var mouth: Vector3 = station.transfer_landing()
    expect(deck>4.5,"Atlantic's public cross-platform hall is above the four running tracks")
    expect(is_equal_approx(mouth.x,Station.LANDING_X) and is_equal_approx(mouth.y,Station.PLATFORM_Y+Station.LANDING_RISE),
        "exit keeps the modeled Atlantic distribution-passage seam")
    var platform := (Station.EDGE_X+Station.WALL_X)*.5
    var z := Station.passage_z("R31")
    var points := [Vector3(platform,Station.PLATFORM_Y,z+Station.HALL_HALF+Station.RUN+.49),
        Vector3(platform,deck,z+.21),Vector3(9.81,deck,z),Vector3(mouth.x-.32,mouth.y,z),
        Vector3(9.81,deck,z),Vector3(-platform,deck,z+.21),
        Vector3(-platform,Station.PLATFORM_Y,z+Station.HALL_HALF+Station.RUN+.49)]
    await physics_frame
    await physics_frame
    for i in points.size():
        var destination := station.to_global(points[i])
        var reached := await walk_to(city,destination)
        var local := station.to_local(city.body.global_position)
        expect(reached and absf(local.y-float(points[i].y))<.24,"upper concourse step %d from platform to seam and back: %s vs %s" % [i,local,points[i]])
        if not reached: break
    print("Atlantic mezzanine walking: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
