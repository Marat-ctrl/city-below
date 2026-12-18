extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    if not ok:
        print("FAIL ", label)
        failures += 1

func press_e(observer: CharacterBody3D) -> void:
    var key := InputEventKey.new()
    key.physical_keycode = KEY_E
    key.pressed = true
    observer._unhandled_input(key)

func traced(body: Node3D, actor: CharacterBody3D, center: Vector3, normal: Vector3) -> Dictionary:
    var ray := PhysicsRayQueryParameters3D.create(center + normal * .26, center - normal * .26)
    ray.exclude = [actor.get_rid()]
    ray.collision_mask = 1
    return body.get_world_3d().direct_space_state.intersect_ray(ray)

func run() -> void:
    var world := (load("res://scenes/line_1_stations.tscn") as PackedScene).instantiate()
    root.add_child(world)
    var observer := world.get_node("Observer") as CharacterBody3D
    observer.set_physics_process(false)
    observer.flying = false
    var camera := observer.get_node("Camera") as Camera3D
    for i in 8: await physics_frame
    var controller = observer.station_doors
    var closed_count := 0
    var open_count := 0
    var door_count: int = controller._doors.size()
    check(door_count >= 16, "station door inventory incomplete: %d" % door_count)
    for id in controller._doors:
        var door = controller._doors[id]
        var leaf = door.leaves[0]
        var sizes: Vector3 = leaf.clearance.size
        var local_normal := Vector3.RIGHT if sizes.x < sizes.z else Vector3.BACK
        var normal: Vector3 = leaf.body.global_basis * local_normal
        normal.y = 0.0
        normal = normal.normalized()
        var center: Vector3 = door.center()
        center.y = leaf.body.to_global(leaf.collider_center).y
        var found := false
        for sign in [1.0, -1.0]:
            camera.global_position = center + normal * 1.55 * sign + Vector3.UP * .44
            camera.look_at(center)
            await physics_frame
            if controller._in_reach(camera, observer) == door:
                found = true
                break
        check(found, "%s cannot target from either side" % id)
        if not found: continue
        # A centerline can pass through the few millimeters between lift panels.
        var closed_point := center
        if door.leaves.size() > 1:
            closed_point = center.lerp(leaf.body.to_global(leaf.collider_center), .55)
        var hit := traced(leaf.body, observer, closed_point, normal)
        if hit.has("collider") and door.leaves.any(func(candidate): return candidate.body == hit.collider):
            closed_count += 1
        else:
            check(false, "%s closed aperture lacks leaf collision" % id)
        press_e(observer)
        for i in 34: await physics_frame
        check(door.progress > .99, "%s did not open: %f" % [id, door.progress])
        if door.progress < .99: continue
        hit = traced(leaf.body, observer, center, normal)
        if hit.is_empty():
            open_count += 1
        else:
            check(false, "%s has collision behind opened leaf: %s" % [id, hit.collider.name])
        press_e(observer)
        for i in 34: await physics_frame
        check(door.progress < .01, "%s did not close: %f" % [id, door.progress])
    world.queue_free()
    for i in 6: await process_frame
    print("Station doors: %d groups, %d closed and %d open collision probes, %d failures." % [door_count,closed_count,open_count,failures])
    quit(failures)
