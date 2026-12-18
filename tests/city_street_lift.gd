extends SceneTree

var city: Node3D
var maximum := 0.0

func _initialize() -> void: run.call_deferred()

func walk(at: Vector3) -> bool:
    for tick in 2400:
        var movement: Vector3 = at-city.body.global_position
        movement.y = 0.0
        if movement.length()<.10: return true
        city.body.rotation.y = atan2(-movement.x,-movement.z)
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        maximum = maxf(maximum,before.distance_to(city.body.global_position))
        if tick%8==0: await physics_frame
    print("Blocked toward ",at," reached ",city.body.global_position)
    return false

func run() -> void:
    city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var checked := 0
    var failures := 0
    for i in city.stops.size():
        if checked>=2: break
        for opt in city.StreetBuilder.options(city,i):
            if opt.kind!="Elevator" or str(opt.stop_id)!=str(city.stops[i].id): continue
            city.select_station(i)
            if not city._build_street_entrance(i,opt.id): continue
            city._use_street_link(i)
            var link: Node3D = city.street_entrance
            var points: PackedVector3Array = link.walk_points()
            var street: Vector3 = link.street_position()+link.street_out()*1.5
            var hall: Vector3 = points[-3]-link.street_out()*1.5
            if absf(hall.y-street.y)<1: continue
            city.body.global_position = street+Vector3.UP*.026
            city._enable_city_street()
            await physics_frame
            await physics_frame
            print(city.stops[i].id," lift ",opt.id," travel ",hall.y-street.y)
            if not await walk(hall) or absf(city.body.global_position.y-hall.y)>.16 or city.street_active:
                failures+=1
            elif not await walk(street) or not city.street_active:
                failures+=1
            checked+=1
            break
    print("Lifts ",checked," failures ",failures," largest step ",maximum)
    quit(int(checked!=2 or failures>0 or maximum>.2))
