extends SceneTree

const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const CityScope := preload("res://scripts/manhattan/city_scope.gd")
const MapService := preload("res://scripts/manhattan/map_service_feed.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr(message)

func run() -> void:
    var script := load("res://scripts/manhattan/continuous_entrance.gd")
    expect(script != null, "Continuous public entrance builder loads")
    if script == null:
        quit(failures)
        return
    verify_source_selection()
    await walk_case(script, Vector3(24,-7,-37), "Stair")
    await walk_case(script, Vector3(9,8,19), "Station House")
    await walk_case(script, Vector3(4,0,9), "Walkway")
    var unmodeled: Node3D = script.new()
    root.add_child(unmodeled)
    var lift: Node3D = script.new()
    root.add_child(lift)
    expect(lift.build(Vector3(-10,-4,20),Vector3.RIGHT,entry("Elevator"),0.0)
        and lift.has_node("StreetLift/Cabin"),"An official elevator uses a physical cabin")
    lift.free()
    expect(not unmodeled.build(Vector3(-10,-4,20),Vector3.RIGHT,entry("Easement - Passage"),0.0),
        "Interior point must not generate a street opening")
    var station_wall := {"frame":Transform3D(Basis.IDENTITY,Vector3(0,0,-1.8)),
        "half_width":.21,"half_length":.13,"top":3.0,"bottom":-4.0}
    expect(not unmodeled.build(Vector3(24,-7,-37),Vector3.LEFT,entry("Stair"),0.0,[station_wall]),
        "Station wall across the uncovered stairs rejects the route, just like a wall in the corridor")
    unmodeled.free()
    print("Physical public entrance: %d checks, %d failures." % [checks,failures])
    quit(failures)

func verify_source_selection() -> void:
    var manhattan := CityScope.read("res://data/manhattan_public_entrances.json")
    var entrances: Array = manhattan["entries"] + CityScope.entrances()
    var ids := {}
    var manhattan_exit_only := 0
    for row: Dictionary in entrances:
        ids[row["id"]] = true
    for row: Dictionary in manhattan["entries"]:
        if row.get("exit_allowed",false) and not row.get("entry_allowed",true):
            manhattan_exit_only += 1
    expect(ids.size() == entrances.size() and ids.size() == 2120,
        "Archived map dataset has 2120 distinct official rows")
    expect(manhattan_exit_only == 28,"Manhattan exit-only records do not become entrances")
    var city := CityScope.assemble(CityScope.read("res://data/manhattan_network.json"))
    var direct := 0
    var shared := 0
    var reference_only: Array[String] = []
    for station: Dictionary in city["stations"]:
        var eligible := PublicExit.direct_walk_entries(station,entrances,MapService.project,1)
        if eligible.is_empty():
            reference_only.append(String(station["id"]))
        elif eligible[0]["same_constituent"]:
            direct += 1
        else:
            shared += 1
    expect(direct == 481 and shared == 14 and reference_only == ["S31"],
        "Source candidate coverage: %d direct, %d shared, reference only %s" %
        [direct,shared,str(reference_only)])

    var bidirectional := entry("Stair")
    var restricted := bidirectional.duplicate()
    restricted["restricted"] = "yes"
    var exit_only := bidirectional.duplicate()
    exit_only["entry_allowed"] = false
    var entry_only := bidirectional.duplicate()
    entry_only["exit_allowed"] = false
    expect(not PublicExit.can_model_street_walk(exit_only),"Exit-only source cannot be walked inward")
    expect(not PublicExit.can_model_street_walk(entry_only),"Entry-only source cannot be walked outward")
    expect(not PublicExit.can_model_street_walk(restricted),"Non-public source cannot be modeled")

func entry(kind: String) -> Dictionary:
    return {"id":"source-pin","stop_id":"sample","complex":"sample","name":"Street entrance",
        "lat":40.0,"lon":-73.0,"point":Vector3.ZERO,"street_in":Vector3.FORWARD,
        "kind":kind,"entry_allowed":true,"exit_allowed":true}

func walk_case(script: GDScript, station_at: Vector3, kind: String) -> void:
    var entrance: Node3D = script.new()
    root.add_child(entrance)
    expect(entrance.build(station_at,Vector3.LEFT,entry(kind),0.0),kind+" builds")
    var path: PackedVector3Array = entrance.walk_points()
    expect(path.size() >= 4,kind+" has platform link and street apron")
    if path.size() < 4:
        entrance.free()
        return
    expect(path[0].is_equal_approx(station_at),kind+" preserves the original station threshold")
    expect(path[-1].is_equal_approx(Vector3.ZERO),kind+" ends at the published pin, not a local stage")
    expect(entrance.street_position().is_equal_approx(Vector3.ZERO),kind+" street pin is an exact world point")
    expect(entrance.get_meta("official_kind") == kind and entrance.get_meta("modeled_geometry") == "schematic",
        kind+" records official category independently of model geometry")
    expect(not entrance.get_meta("step_free_verified"),kind+" does not claim ADA")
    expect(entrance.entered_from_street(Vector3(.00,.026,.13),Vector3(.00,.026,-.02)),
        kind+" entering while walking crosses the real street plane")
    expect(entrance.exited_to_street(Vector3(.00,.026,-.13),Vector3(.00,.026,.02)),
        kind+" exiting while walking crosses the same plane")
    expect(not entrance.entered_from_street(Vector3(1.7,.026,.13),Vector3(1.7,.026,-.02)),
        kind+" does not enter through rail on crossing")
    expect(not entrance.entered_from_street(Vector3(.00,1.66,.13),Vector3(.00,1.66,-.02)),
        kind+" does not enter while overhead")
    await physics_frame
    await physics_frame
    var space := entrance.get_world_3d().direct_space_state
    var samples := 0
    var first_missing := Vector3.INF
    for i in range(path.size()-1):
        for fraction: float in [.05,.25,.5,.75,.95]:
            var at := path[i].lerp(path[i+1],fraction)
            var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.38,at-Vector3.UP*.42,1))
            if hit.is_empty():
                if first_missing == Vector3.INF: first_missing = at
            else:
                samples += 1
    expect(samples == (path.size()-1)*5,kind+" collision remains under the route at "+str(first_missing))
    var outside: Vector3 = entrance.street_position()+entrance.street_out()*1.20
    var sidewalk := space.intersect_ray(PhysicsRayQueryParameters3D.create(outside+Vector3.UP*.24,outside-Vector3.UP*.24,1))
    expect(not sidewalk.is_empty(),kind+" approach touches solid sidewalk")
    verify_capsule(path,outside,kind)
    entrance.free()


func verify_capsule(path: PackedVector3Array, outside: Vector3, kind: String) -> void:
    var walker := CharacterBody3D.new()
    walker.collision_layer = 0
    walker.collision_mask = 1
    walker.floor_snap_length = .21
    walker.floor_max_angle = deg_to_rad(49)
    root.add_child(walker)
    var capsule := CapsuleShape3D.new()
    capsule.height = 1.77
    capsule.radius = .26
    var foot := CollisionShape3D.new()
    foot.position.y = .885
    foot.shape = capsule
    walker.add_child(foot)
    walker.position = path[0]+Vector3.UP*.026
    for tick in 8:
        walker.velocity = Vector3.DOWN*.28
        walker.move_and_slide()
    var to_street := path.duplicate()
    to_street.append(outside)
    expect(follow(walker,to_street),kind+" capsule can walk from station to pavement")
    path.reverse()
    expect(follow(walker,path),kind+" capsule can walk from pavement to station")
    walker.free()


func follow(walker: CharacterBody3D, path: PackedVector3Array) -> bool:
    for target: Vector3 in path:
        var remaining := ceili(target.distance_to(walker.global_position)*32.0)+70
        for tick in remaining:
            var delta := target-walker.global_position
            delta.y = 0.0
            if delta.length_squared() < .0225: break
            var motion := delta.normalized()*3.05
            walker.velocity = motion+Vector3.UP*maxf(-29.0,walker.velocity.y-17.0/60.0)
            walker.move_and_slide()
        for tick in 6:
            walker.velocity = Vector3.UP*maxf(-29.0,walker.velocity.y-17.0/60.0)
            walker.move_and_slide()
        if walker.global_position.distance_to(target) > .42 or not walker.is_on_floor():
            printerr("Capsule stopped at %s before %s" % [walker.global_position,target])
            return false
    return true
