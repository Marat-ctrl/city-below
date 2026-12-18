extends "res://tests/stations.gd"
## Walk every stair on foot in both directions. Keep the physics step at 60 Hz
## and run multiple steps per test tick, without advancing the rest of the world.
var viewer: CharacterBody3D
var sf: Node3D
var rc: Node3D
var layout
var walked := 0

func _test() -> void:
    var scene = load("res://scenes/line_1_stations.tscn").instantiate()
    scene.get_node("R62A").autonomous_enabled = false
    root.add_child(scene)
    viewer = scene.get_node("Observer")
    sf = scene.get_node("SouthFerry")
    rc = scene.get_node("RectorSt")
    layout = scene.get_node("Railway").layout
    for i in 8: await physics_frame
    viewer.set_physics_process(false)
    for flight in [[-45.0,-1,8.030,15.2182],[-7.0,1,3.890,15.2182],[39.0,1,5.883,14.3832]]:
        var start: float = flight[0]
        var d: int = flight[1]
        var lower := roundf(flight[2]/.172)*.286
        var upper := roundf((flight[3]-1.0922-flight[2])/.172)*.286
        var end := start+d*(lower+8.92+upper)
        walk([point(sf,0,start-1.6*d),point(sf,0,start),point(sf,0,start+d*(lower+.6)),
            point(sf,0,end+2.6*d)],sf,false,flight[3])
    for side: int in [-1,1]:
        for d: int in [-1,1]:
            var x := 5.8647*side
            var start := 66.42 if d>0 and side>0 else 68.93*d
            var end := start+d*(18.398 if d>0 else 15.508)
            var lane := x if side>0 and d>0 else side*6.278
            walk([point(rc,lane,start-3.0*d),point(rc,lane,start),point(rc,x,start+5*d),
                point(rc,x,start+8*d),point(rc,x,end+2.6*d)],rc)
    walk([point(rc,6.278,-65.93),point(rc,6.278,-68.93),point(rc,5.8647,-76.55),
        point(rc,9.6047,-76.55),point(rc,9.6047,-87.04)],rc)
    for d: int in [-1,1]:
        walk([point(rc,-6.059,9.144-d*9.3),point(rc,-6.059,9.144),
            point(rc,-9.32,9.144),point(rc,-9.32,22.0)],rc)
    var run = scene.get_node("R62A")
    for station in [sf,rc]:
        run.take_controls()
        if station==rc:
            for i in 4800: run.drive_step(1./60,1,false)
        for i in 6: await physics_frame
        var leave := InputEventKey.new()
        leave.pressed = true
        leave.physical_keycode = KEY_F
        viewer._unhandled_input(leave)
        for i in 46: await physics_frame
        var lead = run.cars[0]
        var route := [viewer.global_position,lead.to_global(Vector3(.82,1.11,-4.8))]
        if station==sf:
            route.append_array([lead.to_global(Vector3(-2.10,1.11,-4.8)),point(sf,3.10,68),point(sf,2.24,61),
                point(sf,2.21,37.6),point(sf,0,37.6),point(sf,0,49),point(sf,0,72.0)])
        else:
            route.append_array([lead.to_global(Vector3(1.89,1.11,-4.8)),point(rc,3.8,65.48),point(rc,5.8647,65.48),
                point(rc,5.8647,87.4)])
        walk(route, station, true, 14.3832 if station==sf else 8.44)
    print("Exits: ",walked," trips, ",failures," failures.")
    await finish(scene)

func point(station: Node3D,x: float,s: float) -> Vector3:
    return layout.sf_point(s,x) if station==sf else station.to_global(Vector3(x,0,-s))

func walk(route: Array, station: Node3D, from_train := false, street_y := 8.44) -> void:
    var height := 1.0922 if station==sf else 1.076325
    if not from_train:
        viewer.global_position = route[0]+Vector3.UP*(height+.01)
    else:
        height = 1.11125
    viewer.velocity = Vector3.ZERO
    for i in 10: viewer._physics_process(1.0/60)
    for up in [true,false]:
        var event := InputEventKey.new()
        event.physical_keycode=KEY_W
        event.pressed=true
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        var stuck := false
        for goal in route.slice(1):
            var count := 0
            while count<1200:
                var diff: Vector3 = goal-viewer.global_position
                diff.y = 0
                if diff.length()<.05: break
                viewer.rotation.y=atan2(-diff.x,-diff.z)
                viewer._physics_process(1.0/60)
                count+=1
            if count==1200:
                stuck=true
                break
        event=event.duplicate()
        event.pressed=false
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        for i in 12: viewer._physics_process(1.0/60)
        var pos := station.to_local(viewer.global_position)
        print(station.name," from ",station.to_local(route[0])," to ",pos," stuck=",stuck)
        check(float(not stuck and viewer.is_on_floor()),1,"walking contact")
        check(pos.y,street_y if up else height,"street or platform",.008)
        walked+=1
        if stuck: break
        route.reverse()
