extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Street := preload("res://scripts/manhattan/street_builder.gd")

var city: Node3D
var failures := PackedStringArray()
var biggest_step := 0.0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    if not ok: failures.append(label)


func run() -> void:
    Engine.max_fps = 0
    city = City.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var ix: int = city.by_id["G24"]
    city.select_station(ix)
    city.train_draw.clear()
    var model: Node3D = city.station_nodes[ix]
    var entries: Array[Dictionary] = Street.options(city,ix)
    var data: Dictionary = model.boarding_geometry()
    expect(data.form=="island" and data.has("from_coordinates"),"G24 has one curved public island")
    expect(entries.size()==3,"all three existing official entry pins remain")
    var ready: Array[Dictionary] = []
    for entry: Dictionary in entries:
        var id := String(entry.id)
        if not city._load_nearby_mouth(ix,id): continue
        for mouth: Node3D in city._street_links.values():
            if mouth.get_meta("official_id","")!=id: continue
            ready.append(entry)
            var outer: Vector3 = mouth.street_position()
            var pin: Vector3 = entry.point
            expect(Vector2(outer.x,outer.z).distance_to(Vector2(pin.x,pin.z))<.035,id+" uses the same public pin")
            break
    print("G24 independently loadable street paths: ",ready.map(func(entry: Dictionary): return entry.id))
    expect(ready.size()==3,"all three existing official pins have a playable path")
    if ready.is_empty() or not data.has("from_coordinates"):
        finish()
        return
    city._choose_street_path(ready[0])
    var link: Node3D = city.street_entrance
    if not is_instance_valid(link):
        expect(false,"chosen street route activates")
        finish()
        return
    var path: PackedVector3Array = link.walk_points()
    if path.size()<2:
        expect(false,"street route has continuous walk points")
        finish()
        return
    var street_pin: Vector3 = link.street_position()
    var sidewalk: Vector3 = street_pin+link.street_out()*1.7
    var z := Kit.passage_z("G24")
    var from_coordinates: Callable = data.from_coordinates
    var landing: Vector3 = model.transfer_landing()
    var upper: float = float(model.get_meta("public_mezzanine_height_m",0.0))
    var stairs: PackedVector3Array = [
        from_coordinates.call(Vector3(0,Kit.PLATFORM_Y+.027,z+Kit.HALL_HALF+Kit.RUN+.95)),
        from_coordinates.call(Vector3(0,upper+.028,z+.29)),
        from_coordinates.call(Vector3(9.86,upper+.028,z)),
        model.to_global(landing)+Vector3.UP*.026,
    ]
    city.body.global_position = stairs[0]
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    await physics_frame
    await physics_frame
    for point in stairs:
        if await walk_to(point): continue
        expect(false,"island to overhead G24 landing blocked at "+str(point))
        finish()
        return
    for point in path:
        if await walk_to(point): continue
        expect(false,"G24 public corridor blocked at "+str(point))
        finish()
        return
    expect(await walk_to(sidewalk) and city.street_active,"reaches the existing sidewalk without relocating the observer")
    for i in range(path.size()-1,-1,-1):
        if await walk_to(path[i]): continue
        expect(false,"G24 return corridor blocked at "+str(path[i]))
        finish()
        return
    for i in range(stairs.size()-1,-1,-1):
        if await walk_to(stairs[i]): continue
        expect(false,"return from G24 mezzanine blocked at "+str(stairs[i]))
        finish()
        return
    expect(city.body.is_on_floor() and not city.street_active and city.current_index==ix,
        "public stair returns onto the physical 21 St island")
    expect(biggest_step<.23,"continuous player motion throughout")
    finish()


func walk_to(target: Vector3) -> bool:
    var frames := ceili((city.body.global_position-target).slide(Vector3.UP).length()*26.0)+110
    for _step in frames:
        var movement: Vector3 = (target-city.body.global_position).slide(Vector3.UP)
        if movement.length()<.13 and absf(city.body.global_position.y-target.y)<.22: return true
        if movement.length()>.02:
            city.body.rotation.y = atan2(-movement.x,-movement.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        biggest_step = maxf(biggest_step,before.distance_to(city.body.global_position))
    print("G24 walk stalled at ",city.body.global_position," toward ",target)
    return false


func finish() -> void:
    print("21 St G public access: max %.3fm/frame; %d failures." % [biggest_step,failures.size()])
    for message: String in failures: print("FAIL ",message)
    quit(0 if failures.is_empty() else 1)
