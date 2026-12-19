extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const STOPS := {
    "D29":["row-qscj.yahi-zvz9",40.644272,-73.964528],
    "D30":["row-3e35.avf3~66ye",40.641314,-73.963996],
}
var city: Node3D
var checks := 0
var failures := 0
var largest_step := 0.0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool,message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",message)


func walk_to(target: Vector3) -> bool:
    var limit := ceili(city.body.global_position.distance_to(target)*27.0)+85
    for step in limit:
        var delta: Vector3 = target-city.body.global_position
        delta.y = 0.0
        if delta.length()<.118: return true
        city.body.rotation.y = atan2(-delta.x,-delta.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        largest_step = maxf(largest_step,before.distance_to(city.body.global_position))
    var frame: Transform3D = city.placements[city.current_index]
    var at: Vector3 = frame.affine_inverse()*city.body.global_position
    var toward: Vector3 = frame.affine_inverse()*target
    printerr("Walk stalled in station coordinates at ",at," toward ",toward)
    return false


func run() -> void:
    Engine.max_fps = 0
    city = Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    for station: String in STOPS:
        var index: int = city.by_id[station]
        var source: Array = STOPS[station]
        expect(city._load_nearby_mouth(index,source[0]),station+" restores a public entrance")
        var links: Array = city._street_links.values().filter(func(link: Node3D) -> bool:
            return link.get_meta("official_id")==source[0])
        expect(links.size()==1,station+" has one source-linked headhouse")
        if links.size()!=1: continue
        var door := links[0] as Node3D
        var at: Vector3 = door.street_position()
        var pin: Vector3 = city.project(source[1],source[2])
        expect(Vector2(at.x,at.z).distance_to(Vector2(pin.x,pin.z))<.025,station+" source pin is not moved")
        await walk_station(index,station,door)
    expect(largest_step<.20,"All true threshold and stair crossings preserve continuous movement")
    print("Brighton local headhouses: %d checks, %d failures; max %.3f m/frame" % [checks,failures,largest_step])
    quit(failures)


func walk_station(index: int,station: String,door: Node3D) -> void:
    var house := door.get_parent() as Node3D
    var out: Vector3 = door.street_out()
    var openings: PackedVector3Array = house.street_openings()
    expect(openings.size()==2,station+" has two apertures in the same source house")
    var start := openings[0]
    city.body.global_position = start+out*2.2+Vector3.UP*.026
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    city._enable_city_street()
    await physics_frame
    await physics_frame
    expect(city.terrain.street_open_at(start-out*.96),station+" removes terrain from the real fare hall")
    expect(not city.terrain.street_open_at(start+out*2.2),station+" keeps the approach sidewalk")
    expect(not door.entered_from_street(door.street_position()+out*.20,door.street_position()-out*.2),
        station+" does not enter through its central mullion")
    expect(await walk_to(start-out*.58) and city.current_index==index and not city.street_active,
        station+" enters by its real first doorway")
    if city.street_active or city.current_index!=index: return
    var deck: Dictionary = city.station_nodes[index].boarding_geometry()
    expect(deck.form=="side",station+" serves two outer side platforms, not Newkirk islands")
    for side: int in [-1,1]:
        for flight: int in [-1,1]:
            var path: PackedVector3Array = house.platform_walk(side,flight)
            for point: Vector3 in path:
                expect(await walk_to(point),station+" walks toward side %d, lower flight %d" % [side,flight])
            var floor := path[-1]
            expect(city.body.is_on_floor() and absf(city.body.global_position.y-floor.y)<.12,
                station+" reaches a solid side platform by flight %d/%d" % [side,flight])
            var local: Vector3 = city.placements[index].affine_inverse()*floor
            expect(signf(local.x)==side and absf(local.x)>float(deck.edge)+.80,
                station+" foot of the stair stays outside its running track envelope")
            for step in range(path.size()-2,-1,-1):
                expect(await walk_to(path[step]),station+" returns to the same level concourse")
    var exit := openings[1]
    expect(await walk_to(exit-out*.54),station+" reaches the opposite door leaf")
    expect(await walk_to(exit+out*.93) and city.street_active,station+" steps out to the original street")
    expect(await walk_to(exit-out*.64) and not city.street_active,station+" also enters through the second aperture")
    var lobby: PackedVector3Array = house.platform_walk(1,1)
    expect(await walk_to(lobby[0]) and await walk_to(start-out*.60),
        station+" returns to the first aperture from the same public hall")
    expect(await walk_to(start+out*.91) and city.street_active,station+" also exits through the first aperture")
