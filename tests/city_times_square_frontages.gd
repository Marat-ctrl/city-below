extends SceneTree
const Streets = preload("res://scripts/manhattan/street_builder.gd")
func _initialize():
    run.call_deferred()

func run():
    Engine.max_fps = 30
    var city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var count := 0
    var rides := 0
    for stop in ["127","725","A27","R16"]:
        var station: int = city.by_id[stop]
        city.select_station(station)
        var model = city.station_nodes[station]
        for cab in model.times_cabs:
            for approach in [1.,-1.]:
                city.body.global_position = model.to_global(cab.position+Vector3(0,.01,approach*1.35))
                model.ride_times_lift(city.body,.016)
                city.body.global_position = cab.global_position+Vector3.UP*.01
                for tick in 165: model.ride_times_lift(city.body,1./60.)
                var expected := 4.77 if approach>0 else 1.0922
                if absf(model.to_local(city.body.global_position).y-expected)<.04: rides+=1
    print("Lift rides ",rides)
    for id in ["902","127","A27","R16"]:
        var index: int = city.by_id[id]
        city.select_station(index)
        for pin in Streets.options(city,index):
            if not Streets.build(city,index,pin.id):
                print("FAIL ",id," ",pin.id," ",pin.kind)
                continue
            var door = city._street_links[index]
            var path = door.walk_points()
            print(id," ",pin.id," ",pin.kind," ",path[0]," ",path[1]," ",path[-1])
            if door._route.get_meta("turnstiles",0)!=(10 if id=="902" else 3):
                print("Missing fare control ",pin.id)
                continue
            if pin.kind=="Elevator":
                city.body.global_position = door._car.global_position+Vector3.UP*.01
                for tick in 400: door.lift_step(city.body,1./60.)
                if absf(city.body.global_position.y-path[-3].y)>.04: continue
            var delta: Vector3 = door.street_position()-city.project(pin.lat,pin.lon)
            if Vector2(delta.x,delta.z).length()<.02 and path.size()>3: count+=1
    print(count," of 26 street openings")
    quit(0 if count==26 and rides==14 else 1)
