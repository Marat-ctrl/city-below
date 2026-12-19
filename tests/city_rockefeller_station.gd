extends SceneTree
var city
var failures := 0
func _initialize(): run.call_deferred()

func walk(path: Array,label: String):
    city.body.global_position=path[0]+Vector3.UP*.025
    city.body.velocity=Vector3.ZERO
    await physics_frame
    for target: Vector3 in path.slice(1):
        for tick in 600:
            var delta: Vector3=target-city.body.global_position
            if Vector2(delta.x,delta.z).length()<.09 and absf(delta.y)<.25: break
            city.body.rotation.y=atan2(-delta.x,-delta.z)
            city.walk_step(1./60.,Vector2(0,-1),false,false)
            if tick==599:
                print("FAIL ",label," ",city.body.global_position," -> ",target)
                failures+=1
                return

func run():
    Engine.max_fps=30
    city=load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var id=city.by_id["D15"]
    city.select_station(id)
    var m=city.station_nodes[id]
    await physics_frame
    var exits=0
    var trains := {}
    for item in city.traffic._runs:
        var line=item.corridor
        for stop in item.legs:
            if stop.kind!=city.traffic.Leg.DWELL or stop.station_id!="D15": continue
            var key = str(line.route,"/",stop.direction)
            if trains.has(key): continue
            trains[key]=true
            for car in line.car_count:
                var pose=city.traffic._physical_car_pose(line,stop.distance,stop.direction,stop.direction,car)
                var local=m.to_local(pose.origin)
                if absf(local.y)>.25 or absf(absf(local.x)-(11.57 if (line.route in ["B","D"])==(local.x>0) else 2.21))>.22:
                    print("FAIL car ",key,local)
                    failures+=1
    print("trains ",trains)
    if trains.size()<8: failures+=1
    for cab in m.times_cabs:
        for approach in [1.,-1.]:
            city.body.global_position=m.to_global(cab.position+Vector3(0,.01,approach*1.35))
            m.ride_times_lift(city.body,.016)
            city.body.global_position=cab.global_position+Vector3.UP*.01
            for tick in 165: m.ride_times_lift(city.body,1./60.)
            if absf(m.to_local(city.body.global_position).y-(4.77 if approach>0 else 1.0922))>.04: failures+=1
    for door in city._street_links.values():
        if not door.has_meta("rockefeller"): continue
        exits+=1
        if door.get_meta("official_kind")=="Elevator":
            city.body.global_position=door._car.global_position+Vector3.UP*.02
            for tick in 300: door.lift_step(city.body,1./60.)
            if absf(city.body.global_position.y-door.station_position().y)>.08: failures+=1
            continue
        city.street_active=false
        city._inside_street_entrance=false
        city.body.collision_mask=1
        city._sync_street_links()
        var path=Array(door.walk_points())
        path.push_front(path[0]-door.station_out()*1.25)
        path.append(path[-1]+door.street_out()*.5)
        await walk(path,door.get_meta("official_id"))
        if not city.street_active: print("No street ",door.get_meta("official_id")); failures+=1
        path.reverse()
        await walk(path,"in "+door.get_meta("official_id"))
        if city.street_active: print("No entry ",door.get_meta("official_id")); failures+=1
    city.street_active=false
    city.body.collision_mask=1
    city._inside_street_entrance=false
    city._sync_street_links()
    for x in [-6.89,6.89]:
        for z in m.Rock.STAIRS:
            var route=[m.to_global(Vector3(x,1.0922,z+11.5)),m.to_global(Vector3(x,4.77,z+.1))]
            await walk(route,"stairs "+str(x," ",z))
            route.reverse()
            await walk(route,"down "+str(x," ",z))
    if exits!=15 or m.times_cabs.size()!=2: failures+=1
    print("Rockefeller ",exits," street links, ",failures," failures")
    quit(failures)
