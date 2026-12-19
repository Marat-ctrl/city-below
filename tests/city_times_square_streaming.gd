extends SceneTree

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built:
        await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var times: int = scene.by_id["127"]
    var bryant: int = scene.by_id["D16"]
    scene.select_station(times)
    var key: int = scene.station_nodes[times].get_instance_id()
    var start := Time.get_ticks_msec()
    scene.select_station(bryant)
    var after_east := Time.get_ticks_msec() - start
    var same: bool = scene.station_nodes[times].get_instance_id() == key
    scene.select_station(times)
    same = same and scene.station_nodes[times].get_instance_id() == key
    print("Times Square / Bryant Park selection reused the connected scene: ",
        same, "; Bryant Park selection ", after_east, " ms with scene loaded.")
    quit(0 if same else 1)
