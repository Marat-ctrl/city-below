extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const PINS := {
    "row-cbbc_hef4-a8kf":[40.820343,-73.936508,"SW",true],
    "row-9jwx_k3u8.f65d":[40.8206788,-73.936268,"NW",true],
    "row-xevb~tne7~u7sb":[40.820161,-73.936253,"SE",false],
    "row-hzc9_d823~hrbs":[40.820602,-73.935933,"NE",false],
}
var city: Node3D
var checks := 0
var failures := 0
var largest := 0.0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool,message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",message)


func walk_to(target: Vector3,tolerance := .125) -> bool:
    var limit := ceili(city.body.global_position.distance_to(target)*28.0)+85
    for step in limit:
        var delta: Vector3 = target-city.body.global_position
        delta.y = 0.0
        if delta.length()<tolerance: return true
        city.body.rotation.y = atan2(-delta.x,-delta.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        largest = maxf(largest,before.distance_to(city.body.global_position))
    var frame: Transform3D = city.placements[city.current_index]
    printerr("Stalled at ",frame.affine_inverse()*city.body.global_position,
        " toward ",frame.affine_inverse()*target)
    return false


func run() -> void:
    Engine.max_fps = 0
    city = Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var lenox: int = city.by_id["302"]
    var entrances := {}
    for id: String in PINS:
        var right: Array = PINS[id]
        expect(city._load_nearby_mouth(lenox,id),right[2]+" Lenox stair has a physical world mouth")
        for link: Node3D in city._street_links.values():
            if link.get_meta("official_id")==id: entrances[id]=link
    expect(entrances.size()==4,"One physical stair on each Lenox corner")
    if entrances.size()==4:
        for id: String in PINS:
            var entry: Node3D = entrances[id]
            var right: Array = PINS[id]
            var label := String(right[2])
            var exact: Vector3 = city.project(right[0],right[1])
            var at: Vector3 = entry.street_position()
            var out: Vector3 = entry.street_out()
            expect(Vector2(exact.x,exact.z).distance_to(Vector2(at.x,at.z))<.025,label+" keeps its original MTA pin")
            expect(entry.entered_from_street(at+out*.21,at-out*.21)==right[3],
                label+" preserves MTA boarding direction")
            if right[3]:
                await west_roundtrip(lenox,entry,label)
            else:
                await east_exit(lenox,entry,label)
        await west_street_crossing(lenox,entrances["row-cbbc_hef4-a8kf"],entrances["row-9jwx_k3u8.f65d"])
        expect(not city.station_nodes[lenox].transfer_landing().is_finite(),
            "Lenox 145 does not invent an internal crossover")
        expect(largest<.20,"Both allowed sides stay physically continuous without repositioning")
    print("Lenox 145 public stairs: %d checks, %d failures; max %.3f m/frame" % [checks,failures,largest])
    quit(failures)


func west_roundtrip(index: int,entry: Node3D,label: String) -> void:
    var mouth: Vector3 = entry.street_position()
    var out: Vector3 = entry.street_out()
    city.body.global_position = mouth+2.1*out+Vector3.UP*.026
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    city._enable_city_street()
    await physics_frame
    await physics_frame
    expect(await walk_to(mouth-out*.48) and not city.street_active and city.current_index==index,
        label+" traverses the west gate from the actual sidewalk")
    if city.street_active or city.current_index!=index: return
    var path: PackedVector3Array = entry.walk_points()
    for i in range(path.size()-2,-1,-1):
        if await walk_to(path[i]): continue
        expect(false,label+" stalls on step "+str(i))
        return
    var local: Vector3 = city.placements[index].affine_inverse()*city.body.global_position
    expect(city.body.is_on_floor() and local.x<-3.4,label+" reaches the southbound platform")
    for i in range(1,path.size()-1):
        if await walk_to(path[i]): continue
        expect(false,label+" stalls on return step "+str(i))
        return
    expect(await walk_to(mouth+1.55*out) and city.street_active,
        label+" returns to the same real sidewalk")


func east_exit(index: int,entry: Node3D,label: String) -> void:
    city.select_station(index)
    var path: PackedVector3Array = entry.walk_points()
    var side: Vector3 = city.placements[index].basis.x
    city.body.global_position = path[0]-side*.52+Vector3.UP*.025
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    await physics_frame
    await physics_frame
    for i in range(path.size()-1):
        if await walk_to(path[i]): continue
        expect(false,label+" stalls on permitted northbound exit step "+str(i))
        return
    var mouth: Vector3 = entry.street_position()
    var out: Vector3 = entry.street_out()
    expect(await walk_to(mouth+1.49*out) and city.street_active,
        label+" exits from the northbound platform without a menu")
    var safe := mouth+out*.25
    expect(await walk_to(safe),label+" approaches street edge on return")
    city.body.rotation.y = atan2(out.x,out.z)
    for step in 24:
        await physics_frame
        city.walk_step(1.0/60,Vector2(0,-1),false)
    expect(city.street_active and (city.body.global_position-mouth).dot(out)>=-.04,
        label+" cannot enter the exit-only stairs from the sidewalk")



func west_street_crossing(index: int,southwest: Node3D,northwest: Node3D) -> void:
    var approach: Vector3 = southwest.street_position()
    var south: Vector3 = southwest.street_out()
    var departure: Vector3 = northwest.street_position()
    var north: Vector3 = northwest.street_out()
    city.body.global_position = approach+south*1.81+Vector3.UP*.025
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    city._enable_city_street()
    await physics_frame
    await physics_frame
    if not await walk_to(approach-south*.48):
        expect(false,"Southwest threshold can begin a west fare-hall walk")
        return
    if city.street_active or city.current_index!=index:
        expect(false,"Crossing the southwest threshold activates Lenox station")
        return
    var a: PackedVector3Array = southwest.walk_points()
    var b: PackedVector3Array = northwest.walk_points()
    var alley := PackedVector3Array([a[5],a[4],a[3],b[3],b[4],b[5],departure+north*1.41])
    for point: Vector3 in alley:
        if await walk_to(point): continue
        expect(false,"Walking between western entrances does not require crossing the rails")
        return
    expect(city.street_active,"One physical paid west hallway joins both western street stairs")
