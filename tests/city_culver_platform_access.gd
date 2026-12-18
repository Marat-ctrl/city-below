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
    for id in ["F21","F22","F23","F24"]:
        var index: int = city.by_id[id]
        city.select_station(index)
        city.body.collision_mask=1
        var station: Node3D = city.station_nodes[index]
        var platform: Dictionary = city._boarding_platform()
        var berth := .5*(float(platform.edge)+float(platform.outer))
        var mouth: Vector3 = station.transfer_landing()
        expect(is_equal_approx(mouth.x,Station.LANDING_X),"%s retains its prior public connector seam" % id)
        var z := Station.passage_z(id)
        await physics_frame
        await physics_frame
        var points: Array[Vector3] = []
        if id in ["F21","F24"]:
            var deck := float(station.get_meta("public_mezzanine_height_m",-1.0))
            expect(deck>4.5,"%s uses a walkable passage above the running tracks" % id)
            var east := 9.81
            points=[Vector3(berth,Station.PLATFORM_Y,z+Station.HALL_HALF+Station.RUN+.49),
                Vector3(berth,deck,z+.21),Vector3(east,deck,z),Vector3(mouth.x-.32,mouth.y,z),
                Vector3(east,deck,z),Vector3(-berth,deck,z+.21),
                Vector3(-berth,Station.PLATFORM_Y,z+Station.HALL_HALF+Station.RUN+.49)]
        else:
            points=[Vector3(berth,Station.PLATFORM_Y,z),Vector3(mouth.x-.31,mouth.y,z)]
        for i in points.size():
            var reached := await walk_to(city,station.to_global(points[i]))
            var actual := station.to_local(city.body.global_position)
            expect(reached and absf(actual.y-points[i].y)<.24,"%s waypoint %d has physical floor: %s vs %s" % [id,i,actual,points[i]])
            if not reached: break
    print("Culver public platform access: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
