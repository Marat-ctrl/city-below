extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const DOORS := {
    "row-cdye.6pqy~9itm":[40.6350503,-73.9627394],
    "row-yyiv~uu7f_mysk":[40.6350403,-73.9628408],
}
var city: Node3D
var checks := 0
var failures := 0
var largest_step := 0.0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",message)


func walk_to(target: Vector3) -> bool:
    var ticks := ceili(city.body.global_position.distance_to(target)*26.0)+85
    for step in ticks:
        var delta: Vector3 = target-city.body.global_position
        delta.y = 0.0
        if delta.length()<.13: return true
        city.body.rotation.y = atan2(-delta.x,-delta.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        largest_step = maxf(largest_step,before.distance_to(city.body.global_position))
    printerr("Stalled at ",city.body.global_position," toward ",target)
    return false


func run() -> void:
    Engine.max_fps = 0
    city = Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var stop: int = city.by_id["D31"]
    var doors: Array[Node3D] = []
    for id: String in DOORS:
        expect(city._load_nearby_mouth(stop,id),id+" has a real outdoor threshold")
        for door: Node3D in city._street_links.values():
            if door.get_meta("official_id")==id: doors.append(door)
    expect(doors.size()==2,"Both MTA doors can exist at the same time")
    if doors.size()==2:
        await walk_both(stop,doors,0)
        await walk_both(stop,doors,1)
        expect(largest_step<.20,"Walking between street and platforms never repositions the player")
    print("Newkirk Plaza headhouse: %d checks, %d failures; max %.3f m/frame" % [checks,failures,largest_step])
    quit(failures)


func walk_both(stop: int, doors: Array[Node3D], from: int) -> void:
    var entrance := doors[from]
    var exit := doors[1-from]
    var source: Array = DOORS[entrance.get_meta("official_id")]
    var projected: Vector3 = city.project(source[0],source[1])
    var sill: Vector3 = entrance.street_position()
    var out: Vector3 = entrance.street_out()
    expect(Vector2(projected.x,projected.z).distance_to(Vector2(sill.x,sill.z))<.025,
        "Public threshold uses the source X/Z")
    city.body.global_position = sill+2.10*out+Vector3.UP*.026
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    city._enable_city_street()
    await physics_frame
    await physics_frame
    expect(city.terrain.street_open_at(sill-.85*out),"Terrain cannot draw through the finished lobby")
    expect(not city.terrain.street_open_at(sill+2.1*out),"Ordinary sidewalk remains visible outside the apron")
    expect(await walk_to(sill-.88*out) and not city.street_active and city.current_index==stop,
        "Walking across the threshold enters Newkirk Plaza")
    if city.street_active or city.current_index!=stop: return
    var kit: Node3D = city.station_nodes[stop]
    expect(kit.boarding_geometry().form=="dual","Newkirk has two island platforms")
    expect(entrance.get_parent()==exit.get_parent(),"The two public doors share one house")
    for side: int in [-1,1] if from==0 else [1,-1]:
        var house := entrance.get_parent() as Node3D
        var path: PackedVector3Array = house.platform_walk(side)
        for point: Vector3 in path:
            expect(await walk_to(point),"Walk from public lobby to island %s" % side)
        expect(absf(city.body.global_position.y-path[-1].y)<.120 and city.body.is_on_floor(),
            "Island %s has a solid floor at rail-platform height" % side)
        for i in range(path.size()-2,-1,-1):
            expect(await walk_to(path[i]),"Return from island %s to public mezzanine" % side)
    var exit_sill: Vector3 = exit.street_position()
    var direction: Vector3 = exit.street_out()
    expect(await walk_to(exit_sill-.53*direction),"Reach the opposite door through the shared lobby")
    expect(await walk_to(exit_sill+1.38*direction) and city.street_active,
        "The opposite MTA door returns to the open sidewalk")
