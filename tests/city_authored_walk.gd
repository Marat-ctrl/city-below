extends SceneTree

var checks := 0
var failures := 0
var largest := 0.0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)


func walk_to(scene: Node3D, at: Vector3, tolerance := .145) -> bool:
    var steps := maxi(80,ceili(scene.body.global_position.distance_to(at)*22)+80)
    for i in steps:
        var movement: Vector3 = at-scene.body.global_position
        movement.y = 0.0
        if movement.length()<tolerance: return true
        scene.body.rotation.y = atan2(-movement.x,-movement.z)
        await physics_frame
        var before: Vector3 = scene.body.global_position
        scene.walk_step(1.0/60,Vector2(0,-1),false)
        largest = maxf(largest,before.distance_to(scene.body.global_position))
    print("Blocked toward ",at,"; body ",scene.body.global_position)
    return false


func run() -> void:
    Engine.max_fps = 30
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene._spawn_on_city_street()
    await process_frame
    scene.set_process(false)
    scene.set_physics_process(false)
    for id in ["139","142"]:
        var index: int = scene.by_id[id]
        var previous: int = scene.by_id["R26"]
        scene.select_station(previous)
        await physics_frame
        var link: Node3D = scene._street_links.get(index)
        if link == null:
            expect(false,id+" physical authored entrance available")
            continue
        expect(not scene.station_nodes.has(index) and link.find_child("GEO-Street entrance*",true,false)!=null,
            id+" original public facade is present before any station switch")
        scene.street_entrance = scene._street_links.get(previous)
        scene.street_entrance_index = previous
        var street: Vector3 = link.street_position()
        var outside: Vector3 = street+link.street_out()*2.49
        scene.body.global_position = outside+Vector3.UP*.026
        scene._enable_city_street()
        expect(absf(scene.terrain.ground_at(street.x,street.z)-street.y)<.015,id+" authored lip meets exact pin grade")
        var grid: PackedVector3Array = link.walk_points()
        var inward: Vector3 = street-link.street_out()*.48
        if not await walk_to(scene,inward):
            expect(false,id+" entered through physical street lip")
            continue
        expect(not scene.street_active and scene.current_index==index,id+" entered continuously instead of toggling from a menu")
        var model: Node3D = scene.station_nodes[index]
        expect(String(model.get_meta("authored_scene","")).begins_with("res://scenes/stations/"),id+" city uses original scene")
        var ascended := true
        for i in range(grid.size()-2,-1,-1):
            if not await walk_to(scene,grid[i]):
                expect(false,id+" original downhill walk at waypoint %d" % i)
                ascended = false
                break
        if not ascended: continue
        expect(absf(scene.body.global_position.y-grid[0].y)<.11 and scene.body.is_on_floor(),
            id+" reaches unchanged authored platform height")
        for i in range(1,grid.size()-1):
            if not await walk_to(scene,grid[i]):
                expect(false,id+" original uphill walk at waypoint %d" % i)
                ascended = false
                break
        if not ascended: continue
        expect(await walk_to(scene,outside) and scene.street_active,id+" exits back to real sidewalk")
    expect(largest<.23,"walking step stays continuous: %.3fm" % largest)
    print("Authored station street walks: %d checks, %d failures." % [checks,failures])
    quit(failures)
