extends SceneTree

const Passage := preload("res://scripts/manhattan/transfer_kit.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if ok: return
    failures += 1
    printerr(label)

func run() -> void:
    var script := load("res://scripts/manhattan/transfer_portal.gd") as GDScript
    if script == null:
        expect(false,"public transfer mouth scene exists")
        quit(failures)
        return
    for compact: bool in [false,true]:
        var portal: Node3D = script.new()
        root.add_child(portal)
        portal.position = Vector3(3.0,1.28,-2.5)
        portal.rotation.y = PI*.5 if compact else .28
        portal.call("build","Transfer","B / Q / 2 / 3 / 4 / 5",compact)
        await physics_frame
        await physics_frame
        var state := root.world_3d.direct_space_state
        var forward: Vector3 = portal.call("approach_direction")
        var threshold: Vector3 = portal.call("trigger_point")
        var width: float = portal.call("trigger_half_width")
        expect((threshold-portal.global_position).normalized().is_equal_approx(forward),
            "trigger is on actual path centerline")
        expect(width>=.44,"walk trigger allows room for a capsule")
        var light := portal.find_children("*","Light3D",true,false)
        expect(light.size()>=1,"portal has interior lighting without depending on station shadows")
        var names := portal.find_children("*","Label3D",true,false)
        var routes: Array[String] = []
        for sign: Label3D in names:
            var code := String(sign.get_meta("route_code",""))
            if not code.is_empty(): routes.append(code)
        expect(routes==["B","Q","2","3","4","5"],"readable route groups on passage fascia")
        for station_in in [.025,.54,1.09,2.1]:
            var floor := portal.to_global(Vector3(station_in,0,0))
            var ray := PhysicsRayQueryParameters3D.create(floor+Vector3.UP*.15,
                floor-Vector3.UP*.25,1)
            var hit := state.intersect_ray(ray)
            expect(not hit.is_empty() and absf(hit.position.y-floor.y)<.03,
                "continuous solid floor through visible threshold at "+str(station_in))
        var chest := portal.to_global(Vector3(.02,1.02,0))
        var ray := PhysicsRayQueryParameters3D.create(chest,chest+forward*2.08,1)
        expect(state.intersect_ray(ray).is_empty(),"no panel blocks the visible entrance")
        portal.free()
        await physics_frame
    var shared: Node3D = script.new()
    root.add_child(shared)
    shared.call("build","Same platform","N / W",true,true)
    var shared_trigger: Vector3 = shared.call("trigger_point")
    expect(is_equal_approx(shared_trigger.x,.24) and not shared.has_node("ApproachFloorAndWalls"),
        "shared platform displays a sign, not a fictional corridor")
    shared.free()
    var large: Node3D = script.new()
    root.add_child(large)
    large.call("build","Transfer","1 2 3 7 7X A B C D E F FX M N Q R W",true)
    var large_signs := large.find_children("*","Label3D",true,false)
    var rows := {}
    var displayed: Array[String] = []
    for sign: Label3D in large_signs:
        var badge := String(sign.get_meta("route_code",""))
        if badge.is_empty(): continue
        rows[sign.position.y] = true
        displayed.append(badge)
    expect(displayed.size() == 17 and "7X" in displayed and "W" in displayed,
        "Times Square fits all destination badge choices")
    expect(rows.size() == 2,"large service groups have two usable sign rows")
    large.free()
    await check_corridor_continuation()
    print("Portal approach: %d checks, %d failures." % [checks,failures])
    quit(failures)


func check_corridor_continuation() -> void:
    var passage := Passage.new()
    root.add_child(passage)
    var a := Vector3.ZERO
    var b := Vector3(24,0,0)
    passage.build(a,b,"Transfer","schematic",Vector3.ZERO,Vector3.ZERO,{"walk_through":true})
    await physics_frame
    await physics_frame
    expect(passage.walk_points()[0] == a and passage.walk_points()[-1] == b,
        "continued portals preserve both walking handoff datums")
    var world := root.world_3d.direct_space_state
    for end: Vector3 in [a,b]:
        var out := Vector3.LEFT if end == a else Vector3.RIGHT
        var center := end+Vector3.UP*1.03
        var clear := PhysicsRayQueryParameters3D.create(center,center+out*1.75,1)
        expect(world.intersect_ray(clear).is_empty(),"actual continuation, not a shallow capped mouth")
        var at := end+out*1.22
        var floor := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*.25,1)
        expect(not world.intersect_ray(floor).is_empty(),"walkable floor past plane")
    passage.free()
