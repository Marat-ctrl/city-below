extends SceneTree

var city: Node3D
var errors := 0

func _initialize() -> void:
    run.call_deferred()

func walk(model: Node3D, target: Vector3) -> bool:
    for tick in 480:
        var world := model.to_global(target)
        var direction: Vector3 = world-city.body.global_position
        direction.y = 0
        if direction.length() < .09:
            return absf(world.y-city.body.global_position.y)<.22
        city.body.rotation.y = atan2(-direction.x,-direction.z)
        city.walk_step(1.0/60,Vector2(0,-1),false)
        if tick%6 == 0: await physics_frame
    return false

func run() -> void:
    city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var checked := {}
    for index in city.stops.size():
        var stop: Dictionary = city.stops[index]
        var frame: Transform3D = city.placements[index]
        var point: Vector3 = city.project(stop.lat,stop.lon)
        var shift := Vector2(frame.origin.x-point.x,frame.origin.z-point.z).length()
        if stop.id in ["139","142"]:
            print("Original station ",stop.id," model offset ",shift)
            continue
        if shift > .01:
            print("Coordinate mismatch ",stop.id)
            errors += 1
        if stop.has("depth_ft"):
            var depth: float = stop.ground_navd88_m-frame.origin.y-1.0922
            print(stop.id," platform depth ",depth)
            if absf(depth-stop.depth_ft*.3048)>.05: errors += 1
        var style: Dictionary = city._finish(stop)
        var kind: String = style.form if stop.environment=="tunnel" else "elevated"
        if checked.has(kind): continue
        checked[kind] = stop.id
        city.select_station(index)
        var model: Node3D = city.station_nodes[index]
        var z: float = model._hall_z()
        var stairs: Array = model._stair_centres()
        var x := float(stairs[0])
        var path := [Vector3(x,1.10,z+11.5),Vector3(x,-3.2,z)]
        if stairs.size() > 1:
            path.append(Vector3(stairs[1],-3.2,z))
            path.append(Vector3(stairs[1],1.10,z+11.5))
        elif model.transfer_landing().is_finite():
            path.append(model.transfer_landing()-Vector3.RIGHT*.5)
        city.body.global_position = model.to_global(path[0])+Vector3.UP*.03
        await physics_frame
        await physics_frame
        var back := path.duplicate()
        back.reverse()
        for target: Vector3 in path+back:
            if not await walk(model,target):
                print("Failed ",stop.id," ",kind," target ",target," reached ",model.to_local(city.body.global_position))
                errors += 1
                break
    print("Station coordinates ",city.stops.size()," · platform walks ",checked," · errors ",errors)
    quit(errors)
