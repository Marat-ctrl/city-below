extends SceneTree

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    await city.network_ready
    city.select_station(int(city.by_id["R15"]))
    await physics_frame
    await physics_frame
    var station: Node3D = city.station_nodes[city.current_index]
    var x := 6.63
    var from := station.to_global(Vector3(x-.8,2.46,-18.0))
    var to := station.to_global(Vector3(x+.8,2.46,-18.0))
    var ray := PhysicsRayQueryParameters3D.create(from,to,1)
    var collider := station.get_world_3d().direct_space_state.intersect_ray(ray)
    var blocked := not collider.is_empty()
    print("49 St wall at false passage: ",blocked)
    quit(int(not blocked))
