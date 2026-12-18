extends SceneTree

var checks := 0
var failures := 0
var walks := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> bool:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1
    return ok

func run() -> void:
    var scene = (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    for i in 45:
        if scene.network_built: break
        await process_frame
    if not expect(scene.network_built,"network ready"):
        quit(1)
        return
    scene.set_physics_process(false)
    var candidates := {}
    for i in scene.stops.size():
        var station: Dictionary = scene.stops[i]
        var options: Array = scene.public_exits(i)
        expect(not options.is_empty(),"at least one public outdoor point: "+station["id"])
        for entry: Dictionary in options:
            candidates[entry["id"]] = true
            expect(entry["complex"] == station["complex"],"exit for correct complex")
            var position := scene.project(entry["lat"],entry["lon"]) as Vector3
            expect(position.distance_to(entry["point"]) < .005, "official latitude and longitude preserved")
    for id in ["142","139","116","110","726","D20","301","A09","B08","A05"]:
        var index: int = scene.by_id[id]
        scene.select_station(index)
        await physics_frame
        var options: Array = scene.public_exits(index)
        if options.is_empty(): continue
        if id == "142":
            var key := InputEventKey.new()
            key.physical_keycode = KEY_X
            key.pressed = true
            scene._unhandled_input(key)
            expect(scene.exit_menu.visible and scene.exit_menu.item_count == options.size()+1,"X opens every validated exit")
            scene.exit_menu.hide()
        if not expect(scene.start_exit(options[0]),"walkable preview for "+id): continue
        var path: PackedVector3Array = scene.exit_preview.walk_points()
        var marker: Vector3 = scene.exit_preview.source_street_position()
        expect(absf(marker.y-scene.street_level(index,options[0])) < .01,"terrain height preserved: "+id)
        var verified_geo := Vector2(options[0]["lat"],options[0]["lon"])
        for j in 4: await physics_frame
        var complete := true
        for i in range(1,path.size()):
            var target := path[i]
            var distance: float = Vector2(target.x-scene.body.position.x,target.z-scene.body.position.z).length()
            for step in ceili(distance*28.0)+60:
                var direction: Vector3 = target-scene.body.position
                direction.y = 0.0
                if direction.length() < .12: break
                scene.body.rotation.y = atan2(-direction.x,-direction.z)
                scene.walk_step(1.0/60.0,Vector2(0,-1),false)
            for step in 6: scene.walk_step(1.0/60.0,Vector2.ZERO,false)
            if not expect(scene.body.position.distance_to(target) < .44,
                    "reachable %s waypoint %d %s (got %s)" % [id,i,target,scene.body.position]):
                complete = false
                break
        if complete:
            walks += 1
            expect(scene.body.is_on_floor(),"street landing is walkable: "+id)
            expect(scene.position_on_map().distance_to(verified_geo) < .00004,"map shows precise street point: "+id)
            scene._exit_key()
            expect(scene.exit_preview == null and scene.current_index == index,"E/X returns to same active station: "+id)
    print("Public exits: %d unique eligible anchors, %d capsule walks, %d checks, %d failures." %
        [candidates.size(),walks,checks,failures])
    quit(failures)
