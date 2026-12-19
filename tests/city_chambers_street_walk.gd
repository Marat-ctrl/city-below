extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Kit := preload("res://scripts/manhattan/station_kit.gd")
var checks := 0
var failures := 0
var largest := 0.0
var city: Node3D

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",note)

func walk_to(point: Vector3, tolerance := .14) -> bool:
    var limit := ceili(city.body.global_position.distance_to(point)*25.0)+85
    for i in limit:
        var movement: Vector3 = point-city.body.global_position
        movement.y = 0.0
        if movement.length()<tolerance: return true
        city.body.rotation.y = atan2(-movement.x,-movement.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        largest = maxf(largest,before.distance_to(city.body.global_position))
    printerr("Walk stalled at ",city.body.global_position," toward ",point)
    return false

func run() -> void:
    Engine.max_fps = 0
    city = Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id["137"]
    var previous: int = city.by_id["R26"]
    var west_stairs := {
        "row-35vg_zqky_6hfy":[40.7155528,-74.0094938],
        "row-euar.p5kn.k2b2":[40.7154451,-74.009467],
    }
    var route := 0
    for official: String in west_stairs:
        route += 1
        city.select_station(previous)
        expect(city._load_nearby_mouth(index,official),official+" streams from the sidewalk")
        var candidates: Array = city._street_links.values().filter(func(e: Node3D):
            return e.get_meta("official_id","") == official)
        if candidates.is_empty(): continue
        var entry: Node3D = candidates[0]
        var pin: Vector3 = entry.street_position()
        var outward: Vector3 = entry.street_out()
        var surveyed: Array = west_stairs[official]
        var projected: Vector3 = city.project(surveyed[0],surveyed[1])
        expect(Vector2(pin.x,pin.z).distance_to(Vector2(projected.x,projected.z))<.05,
            official+" has a mouth at its MTA location")
        expect((city.placements[index].affine_inverse()*entry.station_position()).y>Kit.PLATFORM_Y,
            official+" joins the upper mezzanine, not a crossing below the tracks")
        var sidewalk := pin+outward*2.03
        city.body.global_position = sidewalk+Vector3.UP*.026
        city.body.velocity = Vector3.ZERO
        city.body.reset_physics_interpolation()
        city._enable_city_street()
        await physics_frame
        await physics_frame
        expect(await walk_to(pin-outward*.58),official+" crosses the public threshold from outdoors")
        expect(not city.street_active and city.current_index == index,official+" enters Chambers Street")
        var path: PackedVector3Array = entry.walk_points()
        var completed := true
        for i in range(path.size()-2,-1,-1):
            if await walk_to(path[i]): continue
            expect(false,official+" first walk stops at waypoint "+str(i))
            completed = false
            break
        if not completed: continue
        var platform: Vector3 = city.placements[index]*Vector3(-5.14,Kit.PLATFORM_Y,22.0)
        var mezzanine: Vector3 = city.placements[index]*Vector3(-5.14,4.34,12.38)
        var lobby: Vector3 = city.placements[index]*Vector3(-12.5,4.34,2.76)
        var hall: Vector3 = city.placements[index]*Vector3(-8.8,4.34,2.76)
        expect(await walk_to(lobby) and await walk_to(hall) and await walk_to(mezzanine),
            official+" reaches the landing above the southwest platform")
        expect(await walk_to(platform),official+" walks down onto the southbound island platform")
        expect(absf(city.body.global_position.y-platform.y)<.12 and city.body.is_on_floor(),
            official+" platform floor is solid")
        expect(await walk_to(mezzanine),official+" returns to the mezzanine")
        if route==1:
            var upper_cross: Vector3 = city.placements[index]*Vector3(5.14,4.34,12.38)
            var east_platform: Vector3 = city.placements[index]*Vector3(5.14,Kit.PLATFORM_Y,22.0)
            expect(await walk_to(upper_cross) and await walk_to(east_platform)
                and absf(city.body.global_position.y-east_platform.y)<.12 and city.body.is_on_floor(),
                official+" crosses above the tracks and reaches the northbound island")
            expect(await walk_to(upper_cross) and await walk_to(mezzanine),
                official+" returns over the tracks from the northbound island")
        expect(await walk_to(hall) and await walk_to(lobby),official+" reaches the open exit lobby")
        var peers: Array = city._street_links.values().filter(func(link: Node3D):
            var door := String(link.get_meta("official_id",""))
            return door in west_stairs and door != official and link.visible)
        expect(not peers.is_empty(),official+" has a second open street route from the lobby")
        if peers.is_empty(): continue
        var exit: Node3D = peers[0]
        path = exit.walk_points()
        sidewalk = exit.street_position()+exit.street_out()*2.03
        expect(await walk_to(path[0]),official+" walks to the other stair without selecting a pin")
        for i in range(1,path.size()-1):
            if await walk_to(path[i]): continue
            expect(false,official+" return walk stops at waypoint "+str(i))
            completed = false
            break
        if completed:
            expect(city.street_entrance==exit and city._inside_street_entrance,
                official+" activates the other stair by crossing its gate")
            expect(await walk_to(sidewalk) and city.street_active,official+" exits back to real sidewalk")
    expect(largest<.23,"Neither walk teleports the player; largest step %.3f m" % largest)
    print("Chambers street to platform: %d checks, %d failures. Largest step %.3f m." % [checks,failures,largest])
    quit(failures)
