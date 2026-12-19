extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const MouthBounds := preload("res://scripts/manhattan/street_mouth_bounds.gd")
const WEST := "row-fm6m~usqh~enmx"
const EAST := "row-mgz3.dqab_twyt"

var city: Node3D
var checks := 0
var failures := 0
var max_step := 0.0


func _initialize() -> void: run.call_deferred()


func run() -> void:
    city = Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var owner: int = city.by_id["724"]
    city.select_station(owner)
    var rows: Array = city.evidence.entrances_by_complex["611"] + city.evidence.entrances_by_complex["609"]
    rows = rows.filter(func(row: Dictionary) -> bool: return row.kind in ["Stair","Easement - Street"])
    rows.sort_custom(city._street_priority)
    expect(rows.size()==38,"both complexes retain all 38 outdoor non-lift records")
    var doors := {}
    for row: Dictionary in rows:
        var index: int = city.by_id[row.stop_id]
        if not expect(city._load_nearby_mouth(index,row.id),row.id+" co-loads at its recorded station"):
            continue
        for key: int in city._street_links:
            var entrance: Node3D = city._street_links[key]
            if entrance.get_meta("official_id","")!=row.id: continue
            var at: Vector3 = entrance.street_position()
            var official: Vector3 = city.project(row.lat,row.lon)
            expect(Vector2(at.x,at.z).distance_to(Vector2(official.x,official.z))<.01 and city._street_owner(key)==index,
                row.id+" retains its MTA coordinates and constituent")
            doors[row.id]=entrance
            break
    expect(doors.size()==38,"all 38 source mouths coexist in one scene")
    if doors.has(WEST) and doors.has(EAST):
        var west: Node3D = doors[WEST]
        var east: Node3D = doors[EAST]
        var eastward := Vector3(.917,0,.399).normalized()
        expect(west.street_out().dot(eastward)>.99 and east.street_out().dot(-eastward)>.99,
            "north-side park wall stairs face the gap from opposite directions")
        expect(not MouthBounds.between(west,east),"the two full street cutouts are separate")
        expect(not west.street_hole().is_empty() and not east.street_hole().is_empty(),
            "neither below-grade stair loses its terrain opening")
        await roundtrip(owner,west)
        await roundtrip(owner,east)
        expect(max_step<.22,"walking through the thresholds never repositions the capsule")
    print("Fifth Av street pair: %d / %d outdoor mouths, %d checks, %d failures; max %.3f m/frame." %
        [doors.size(),rows.size(),checks,failures,max_step])
    city.queue_free()
    await process_frame
    quit(failures)


func roundtrip(owner: int, door: Node3D) -> void:
    var official := String(door.get_meta("official_id"))
    var path: PackedVector3Array = door.walk_points()
    var at: Vector3 = door.street_position()
    var outward: Vector3 = door.street_out()
    var approach := at+outward*1.95
    city.body.global_position = approach+Vector3.UP*.026
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    city._enable_city_street()
    await physics_frame
    await physics_frame
    var support := root.world_3d.direct_space_state.intersect_ray(
        PhysicsRayQueryParameters3D.create(approach+Vector3.UP*.24,approach-Vector3.UP*.23,1,[city.body.get_rid()]))
    expect(not support.is_empty(),official+" has a real floor outside its threshold")
    if not expect(await walk_to(at-outward*.49) and not city.street_active and city.current_index==owner
            and city.street_entrance==door,official+" is entered from its own sidewalk while both are present"):
        return
    for i in range(path.size()-2,-1,-1):
        if not expect(await walk_to(path[i],true),official+" descends past waypoint "+str(i)): return
    expect(city.body.is_on_floor() and city.body.global_position.distance_to(door.station_position())<.40,
        official+" reaches the connected station landing on foot")
    for i in range(1,path.size()-1):
        if not expect(await walk_to(path[i],true),official+" ascends past waypoint "+str(i)): return
    expect(await walk_to(approach) and city.street_active,official+" returns to its own public sidewalk")


func walk_to(target: Vector3, require_floor := false) -> bool:
    var limit := ceili(city.body.global_position.distance_to(target)*27.0)+70
    for step in limit:
        var offset: Vector3 = target-city.body.global_position
        var height := offset.y
        offset.y = 0.0
        if offset.length()<.10:
            if not require_floor: return true
            for settle in 5:
                await physics_frame
                city.walk_step(1.0/60,Vector2.ZERO,false)
            return city.body.is_on_floor() and absf(height)<.40
        city.body.rotation.y = atan2(-offset.x,-offset.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        max_step = maxf(max_step,before.distance_to(city.body.global_position))
    printerr("Stalled at ",city.body.global_position," toward ",target)
    return false


func expect(ok: bool, note: String) -> bool:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",note)
    return ok
