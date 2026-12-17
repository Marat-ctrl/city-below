extends "res://tests/stations.gd"
## Run with godot --headless --path . --script res://tests/line_1.gd

func key(viewer: Node, code: Key) -> void:
    var event := InputEventKey.new()
    event.pressed = true
    event.physical_keycode = code
    viewer._unhandled_input(event)

func check_section(node: Node3D, p: Vector3, r: Vector3) -> void:
    var centre := p + Vector3.DOWN*0.016
    var contacts: Array[Vector3] = []
    for side: int in [-1,1]:
        var lateral := r*side
        var top := p+lateral*0.752425
        check(hit(node,top+Vector3.UP*0.16,top-Vector3.UP*0.04).y,0,"rail top %s" % top)
        # Probe each inside face separately to exclude the two diagonals at the diamond.
        contacts.append(hit(node,centre+lateral*0.694,centre+lateral*0.74))
    check(contacts[0].distance_to(contacts[1]),1.435,"gauge %s" % p)

func _test() -> void:
    var entry: String = ProjectSettings.get_setting("application/run/main_scene")
    if entry != "res://scenes/line_1_stations.tscn":
        push_error("F5 still points to %s" % entry)
        quit(1)
        return
    var world: Node3D = load(entry).instantiate()
    root.add_child(world)
    var viewer = world.get_node("Observer")
    var rail = world.get_node("Railway")
    var layout = rail.layout
    for f in range(10): await physics_frame
    check(float(viewer.is_on_floor()),1,"initial spawn")
    var pos: Vector3 = world.get_node("SouthFerry").to_local(viewer.global_position)
    check(pos.distance_to(Vector3(1.76,1.0922,17.73)),0,"on South Ferry island",0.005)
    check(float(world.has_node("Tracks/Ride/Oval")),0,"old oval absent")
    for side: int in [-1,1]:
        var points: PackedVector3Array = layout.road(side)
        var length := 0.0
        for i in range(1,points.size()):
            var v := points[i]-points[i-1]
            length += v.length()
            check_section(world,points[i-1].lerp(points[i],0.5),v.cross(Vector3.UP).normalized())
        for end: int in [0,-1]:
            var right: Vector3 = layout.normals[end]
            for d in [-0.01,0.01]:
                check_section(world,points[end]+Vector3.UP.cross(right)*d,right)
        print("Track ",side," length between station meshes ",length)
    key(viewer,KEY_8)
    check(float(viewer.flying),1,"scissors overview")
    key(viewer,KEY_9)
    check(float(viewer.flying),1,"curve overview")
    key(viewer,KEY_T)
    var run = viewer.ride
    check(run.cars.size(),4,"R142 consist")
    check(run.arrival-run.departure,660.188,"distance against GTFS",1.0)
    key(viewer,KEY_V)
    check(float(run.forward_view),1,"front view")
    key(viewer,KEY_TAB)
    check(run.focus_car,1,"camera swap")
    var last: Vector3 = run.cars[0].position
    var biggest_step := 0.0
    var biggest_turn := 0.0
    for i in 4800:
        var facing: Vector3 = run.cars[0].basis.z
        run.drive_step(1.0/60,1.0,false)
        var lead: Vector3 = run.cars[0].position
        biggest_step = maxf(biggest_step,last.distance_to(lead))
        biggest_turn = maxf(biggest_turn,facing.angle_to(run.cars[0].basis.z))
        last = lead
    print("Maximum step at 60 Hz ",biggest_step," m. Maximum yaw step ",rad_to_deg(biggest_turn)," deg.")
    check(float(biggest_step < 0.171),1,"no jumps")
    check(float(biggest_turn < deg_to_rad(0.2)),1,"no direction jumps")
    check(run.speed,0,"train stopped")
    check(run.progress,run.arrival,"no wrap")
    var rc: Node3D = world.get_node("RectorSt")
    for car in run.cars:
        var local := rc.to_local(car.global_position)
        check(local.x,1.905,"uptown axis",0.001)
        check(float(absf(local.z)<70),1,"whole train at Rector")
    key(viewer,KEY_T)
    for f in range(8): await physics_frame
    check(viewer.global_position.distance_to(rc.to_global(Vector3(5.14,1.076325,2.09))),0,"exit to Rector",0.006)
    check(float(viewer.camera.current),1,"returned camera")
    print("Line 1: %d measurements, %d failures." % [measurements, failures])
    quit(1 if failures else 0)
