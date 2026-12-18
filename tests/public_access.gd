extends "res://tests/exits.gd"

func _test() -> void:
    var scene = load("res://scenes/line_1_stations.tscn").instantiate()
    root.add_child(scene)
    viewer = scene.get_node("Observer")
    sf = scene.get_node("SouthFerry")
    rc = scene.get_node("RectorSt")
    layout = scene.get_node("Railway").layout
    viewer.set_physics_process(false)
    for i in 8:
        await physics_frame
    var y := 9.1222
    var split := point(sf, 26.0, -60.35)
    var link := [point(sf,0,-43.4),point(sf,0,-45),point(sf,0,-57.9),
        point(sf,0,-60.34),point(sf,4,-60.35),split]
    route("Paid Line 1 / Whitehall hall", link, 1.0922, y)
    route("Hall / Whitehall Street exit", [split,point(sf,31,-63.6),point(sf,31,-65.2),
        point(sf,31,-70.8),point(sf,31,-77.2)], y, 15.2182)
    route("Hall / Whitehall lower landing", [split,point(sf,38,-55),point(sf,38,-52.6),
        point(sf,38,-49.2),point(sf,38,-38.7)], y, 2.4166)
    for data in [[-45.0,-1.0,8.03],[39.0,1.0,5.883]]:
        var start: float = data[0]
        var d: float = data[1]
        var x := -2.035
        route("Platform escalator access", [point(sf,x,start-d*1.27),point(sf,x,start),
            point(sf,x,start+d*4.3),point(sf,x,start+d*(round(data[2]/.172)*.286+1.1))], 1.0922, 1.0922+data[2])
    print("Public access: ", failures, " failures.")
    await finish(scene)

func route(label: String, path: Array, start_y: float, end_y: float) -> void:
    viewer.global_position = path[0] + Vector3.UP*(start_y+.022)
    viewer.velocity = Vector3.ZERO
    for i in 12:
        viewer._physics_process(1.0/60.0)
    for leg in [end_y,start_y]:
        var event := InputEventKey.new()
        event.physical_keycode = KEY_W
        event.pressed = true
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        var okay := true
        for goal: Vector3 in path.slice(1):
            var arrived := false
            for tick in 1700:
                var direction := goal - viewer.global_position
                direction.y = 0
                if direction.length() < .055:
                    arrived = true
                    break
                viewer.rotation.y = atan2(-direction.x,-direction.z)
                viewer._physics_process(1.0/60.0)
            if not arrived:
                print(label, ": stuck at ", sf.to_local(viewer.global_position), " heading for ", sf.to_local(goal))
                okay = false
                break
        event = event.duplicate()
        event.pressed = false
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        for i in 12:
            viewer._physics_process(1.0/60.0)
        check(float(okay and viewer.is_on_floor()),1,label)
        check(viewer.global_position.y,leg,label+" endpoint",.02)
        if not okay:
            return
        path.reverse()
