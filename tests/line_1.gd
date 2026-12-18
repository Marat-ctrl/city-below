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

func _check_look(viewer: Node3D, mode: String) -> void:
    var camera := root.get_camera_3d()
    var start := camera.global_basis
    for sign_x in [-1, 1]:
        viewer.look(Vector2(30*sign_x, 0))
        var forward := -camera.global_basis.z
        check(float(forward.dot(start.x)*sign_x > 0.01),1,mode+" horizontal")
        viewer.look(Vector2(-30*sign_x, 0))
        viewer.look(Vector2(0, 20*sign_x))
        forward = -camera.global_basis.z
        check(float(forward.dot(start.y)*sign_x < -0.01),1,mode+" vertical")
        viewer.look(Vector2(0, -20*sign_x))
    check(start.z.distance_to(camera.global_basis.z),0,mode+" recenter",0.0001)

func _test() -> void:
    check(Engine.max_fps,30,"City Below FPS lock")
    var entry: String = ProjectSettings.get_setting("application/run/main_scene")
    if entry != "res://scenes/line_1_stations.tscn":
        push_error("F5 still points to %s" % entry)
        quit(1)
        return
    var world: Node3D = load(entry).instantiate()
    world.get_node("R62A").autonomous_enabled = false
    root.add_child(world)
    var viewer = world.get_node("Observer")
    var rail = world.get_node("Railway")
    var layout = rail.layout
    for f in range(10): await physics_frame
    check(float(viewer.is_on_floor()),1,"initial spawn")
    _check_look(viewer,"platform")
    var pos: Vector3 = world.get_node("SouthFerry").to_local(viewer.global_position)
    check(pos.distance_to(Vector3(6.43,1.0922,-82.2)),0,"on South Ferry island",0.005)
    check(float(world.has_node("Tracks/Ride/Oval")),0,"old oval absent")
    for side: int in [-1,1]:
        var points: PackedVector3Array = layout.road(side)
        # Sample the closed envelope from inside each running bore.
        for i in range(1,points.size()-1,8):
            var eye := points[i]+Vector3.UP*2.15
            var roof := hit(world,eye,eye+Vector3.UP*2.5)
            var wall := hit(world,eye,eye+layout.normals[i]*side*2.6)
            check(roof.y,4.32,"tunnel ceiling",.003)
            check(float(eye.distance_to(wall)>1.65 and eye.distance_to(wall)<2.21),1,"tunnel wall")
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
    var run = viewer.ride
    check(run.cars.size(),10,"R62A consist already at South Ferry")
    check(run.arrival-run.departure,660.188,"distance against GTFS",1.0)
    check(float(not run.active and run.doors_open),1,"ready to board")
    var total := 0
    var numbers := {}
    for i in run.cars.size():
        var car = run.cars[i]
        numbers[car.name] = true
        var is_cab: bool = i in [0,4,5,9]
        check(float(car.has_node("CarA")),float(is_cab),"two A-B-B-B-A sets")
        check(car.facing, -1 if i in [4,9] else 1,"reversed cars")
        check(car.axles.size(),4,"wheelsets")
        check(car.leaves.size(),4,"two sliding groups on each side")
        check(float(car.body.mesh == run.cars[0].body.mesh),1,"shared shell")
        var tris := 0
        for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
            if part.mesh is not ArrayMesh: continue
            for j in part.mesh.get_surface_count():
                tris += part.mesh.surface_get_array_index_len(j)/3
        check(float(tris > 30000 and tris <= 53000),1,"game mesh budget")
        total += tris
    print("R62A base triangles: ", total)
    check(numbers.size(),10,"unique numbers")
    _check_doors(run, -1)
    await _board(viewer,run.cars[5],-1)
    key(viewer,KEY_8)
    check(float(viewer.flying),1,"scissors overview")
    key(viewer,KEY_9)
    check(float(viewer.flying),1,"curve overview")
    _check_look(viewer,"curve overview")
    key(viewer,KEY_T)
    check(float(run.active and run.camera.current),1,"driver takes controls")
    check(run.view,run.View.CAB,"starts in cab")
    _check_look(viewer,"cab")
    await _walk_out(viewer,run)
    for tick in 45: run.drive_step(1.0/60,0,false)
    key(viewer,KEY_V)
    check(run.view,run.View.EXTERIOR,"exterior view")
    _check_look(viewer,"exterior view")
    key(viewer,KEY_C)
    check(run.focus_car,1,"camera swap")
    key(viewer,KEY_V)
    check(run.view,run.View.SALOON,"saloon")
    _check_look(viewer,"saloon")
    key(viewer,KEY_V)
    check(run.focus_car,0,"returns to driving cab")
    key(viewer,KEY_E)
    for tick in 90: run.drive_step(1.0/60,0,false)
    check(run.door_amount,0,"E closes doors")
    key(viewer,KEY_E)
    for tick in 90: run.drive_step(1.0/60,0,false)
    check(run.door_amount,1,"E opens doors")
    for tick in 50: run.drive_step(1.0/60,1,false)
    check(run.progress,run.departure,"no power until all doors close")
    for tick in 150: run.drive_step(1.0/60,1,false)
    check(float(run.speed > 1),1,"accelerating")
    key(viewer,KEY_E)
    key(viewer,KEY_R)
    key(viewer,KEY_T)
    check(float(run.active and not run.doors_open and run.direction == 1),1,"no exit, reversal or doors while moving")
    var peak_service := 0.0
    var first_service: float = run.acceleration
    run.drive_step(1.0/60,0,true)
    check(float(absf(float(run.acceleration)-first_service) < .06),1,"smooth manual brake application")
    for tick in 299:
        run.drive_step(1.0/60,0,true)
        peak_service = maxf(peak_service,-float(run.acceleration))
    check(float(peak_service > 1.04 and peak_service < 1.14),1,"credible R62A service brake rate")
    check(run.speed,0,"service brake")
    key(viewer,KEY_E)
    check(float(not run.doors_open),1,"no boarding between stations")
    _drive(run)
    check(run.progress,run.arrival,"stopped at Rector")
    run.set_view(run.View.EXTERIOR)
    _check_look(viewer,"dolly beyond Rector stop")
    check(float(run.cars[0].to_local(run.camera.global_position).z < -9),1,"outside lead car")
    run.set_view(run.View.CAB)
    var rc: Node3D = world.get_node("RectorSt")
    for car in run.cars:
        var local := rc.to_local(car.global_position)
        check(local.x,1.905,"uptown axis",0.001)
        check(float(absf(local.z)+run.PITCH*0.5<78.486),1,"whole car at Rector")
    _check_doors(run, 1)
    key(viewer,KEY_T)
    for f in range(8): await physics_frame
    check(viewer.global_position.distance_to(rc.to_global(Vector3(5.14,1.076325,2.09))),0,"exit to Rector",0.006)
    check(float(viewer.camera.current and run == viewer.ride),1,"same train after leaving")
    await _board(viewer,run.cars[5],1)
    key(viewer,KEY_T)
    key(viewer,KEY_R)
    check(run.focus_car,9,"opposite cab for return")
    _check_look(viewer,"opposite cab for return")
    await _walk_out(viewer,run)
    check(run.direction,-1,"southbound")
    check(float(run.gauges.get_parent()==run.cars[-1]),1,"instruments in new cab")
    key(viewer,KEY_C)
    check(run.focus_car,8,"return camera order")
    _drive(run)
    check(run.progress,run.departure,"back at South Ferry")
    _check_doors(run,-1)
    key(viewer,KEY_R)
    check(run.direction,1,"ready for another trip")
    print("Line 1: %d measurements, %d failures." % [measurements, failures])
    await finish(world)

func _check_doors(run: Node3D, side: int) -> void:
    check(run.door_amount,1,"doors open")
    for car in run.cars:
        for i in 4:
            var platform: bool = (i<2) == (car.facing*side<0)
            check(absf(car.leaves[i].position.z),0.636 if platform else 0,"platform side only")
        for i in 6:
            check(float(car.gates[i].disabled),float((i<3) == (car.facing*side<0)),"collision follows doors")

func _board(viewer: CharacterBody3D, car: Node3D, side: int) -> void:
    # Walk across the physical step and through a real centre doorway.
    viewer.global_position = car.to_global(Vector3(side*2.04,1.10,0))
    viewer.rotation.y = car.global_rotation.y + side*PI/2.0
    viewer.velocity = Vector3.ZERO
    var key_event := InputEventKey.new()
    key_event.pressed = true
    key_event.physical_keycode = KEY_W
    Input.parse_input_event(key_event)
    for i in 52: await physics_frame
    key_event.pressed = false
    Input.parse_input_event(key_event)
    for i in 3: await physics_frame
    var p := car.to_local(viewer.global_position)
    check(float(absf(p.x)<0.55 and viewer.is_on_floor()),1,"cross platform gap")
    check(p.y,1.11125,"saloon floor",0.004)

func _drive(run: Node3D) -> void:
    var lead = run.cars[run.lead_index()]
    var biggest_step := 0.0
    var peak_speed := 0.0
    var biggest_turn := 0.0
    var worst_joint := 0.0
    var guard_gap := INF
    for i in 4800:
        var last: Vector3 = lead.position
        var facing: Vector3 = lead.basis.z
        run.drive_step(1.0/60,1.0,false)
        peak_speed = maxf(peak_speed,run.speed)
        biggest_step = maxf(biggest_step,last.distance_to(lead.position))
        biggest_turn = maxf(biggest_turn,facing.angle_to(lead.basis.z))
        if i%4 == 0:
            for j in 9:
                var a = run.cars[j]
                var b = run.cars[j+1]
                var front: Vector3 = a.south_link.to_global(Vector3(0,0,a.facing*0.5832))
                var rear: Vector3 = b.north_link.to_global(Vector3(0,0,-b.facing*0.5832))
                worst_joint = maxf(worst_joint,front.distance_to(rear))
                for x in [-1.23,1.23]:
                    var v := Vector3(x,0,7.69)
                    var w := Vector3(x,0,-7.69)
                    var span: Vector3 = b.to_global(b.facing*w)-a.to_global(a.facing*v)
                    guard_gap = minf(guard_gap,span.dot(a.basis.z*a.facing))
    print("Peak ",peak_speed*3.6," km/h, step ",biggest_step," m, yaw ",rad_to_deg(biggest_turn),
        " deg, joint ",worst_joint," m, clearance ",guard_gap," m")
    check(float(peak_speed > 10.1),1,"no artificial 36 km/h cap")
    check(float(biggest_step < peak_speed/60.0 + .015),1,"no position jumps beyond speed")
    check(float(biggest_turn < deg_to_rad(peak_speed*.019 + .07)),1,"no direction jumps")
    check(float(worst_joint<0.0003 and guard_gap>0),1,"couplings and guards")
    check(run.speed,0,"train stopped")
    check(run.remaining(),0,"correct stopping point")

func _walk_out(viewer: CharacterBody3D, run: Node3D) -> void:
    var car = run.cars[run.lead_index()]
    key(viewer,KEY_F)
    for f in 48: await physics_frame
    check(car.cab_door.rotation.y, PI/2,"cab hinge")
    check(float(viewer.camera.current and car.cab_gate.disabled),1,"open cab")
    var event := InputEventKey.new()
    event.physical_keycode = KEY_W
    event.pressed = true
    Input.parse_input_event(event)
    for f in 46: await physics_frame
    event.pressed = false
    Input.parse_input_event(event)
    for f in 3: await physics_frame
    var local: Vector3 = car.to_local(viewer.global_position)
    print("Walked out at ",local)
    check(float(local.z > -5.4 and viewer.is_on_floor()),1,"walk out of cab")
    key(viewer,KEY_T)
    for f in 48: await physics_frame
    check(car.cab_door.rotation.y,0,"cab closes")
