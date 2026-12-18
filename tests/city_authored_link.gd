extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)

func run() -> void:
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.select_station(scene.by_id["142"])
    await physics_frame
    await physics_frame
    var link := scene.find_child("AuthoredLineOneLink",false,false) as Node3D
    expect(link != null,"the main city scene loads the original connecting tunnel")
    if link == null:
        finish()
        return
    var layout = link.layout
    var col := root.world_3d.direct_space_state
    var service: RefCounted = scene.traffic
    var corridor: RefCounted
    for run_ in service._runs:
        if run_.corridor.route == "1":
            corridor = run_.corridor
            break
    expect(corridor != null,"route 1 service remains enabled")
    for label in ["TunnelShell","Invert","SouthFerryScissors","Uptown4A","Downtown1A","BorePartition"]:
        var node := link.find_child(label,true,false) as Node3D
        expect(node != null and node.is_visible_in_tree(),"original %s is visible" % label)
    var max_rail_error := 0.0
    var rails := [layout.road(-1),layout.road(1)]
    for section: int in [0,38,80,154,224,380,550,layout.center.size()-1]:
        expect(section < layout.center.size(),"complete source chainage")
        if section >= layout.center.size():
            continue
        var mid: Vector3 = layout.center[section]
        var index := exact_sample(corridor.points,mid)
        expect(index>=0,"service samples use the same fitted track at section %d" % section)
        if index < 0: continue
        var distance: float = corridor.metres[index]
        expect(service._rail_covers(corridor,distance),"both lanes remain drivable through the portal")
        for sign_: float in [-1,1]:
            var road: Vector3 = rails[int(sign_ > 0)][section]
            var actual: Vector3 = service._track_point(corridor,distance,sign_)
            var error := road.distance_to(actual)
            max_rail_error = maxf(error,max_rail_error)
            expect(error < .085,"track section %d side %d: rail alignment error %.3fm" % [section, int(sign_), error])
            if section==0 or section==layout.center.size()-1: continue
            var bed := col.intersect_ray(PhysicsRayQueryParameters3D.create(road+Vector3.UP*.1,road-Vector3.UP,1))
            var sky := col.intersect_ray(PhysicsRayQueryParameters3D.create(road+Vector3.UP*3.84,road+Vector3.UP*4.50,1))
            expect(not bed.is_empty() and absf(bed.position.y-road.y+.324)<.045,"both rail beds retain source height")
            expect(not sky.is_empty() and absf(sky.position.y-road.y-4.32)<.06,"both bores have a closed ceiling")
    expect(max_rail_error < .085,"wheel centre never leaves the sourced alignments")
    print("Maximum sampled rail-centre alignment error %.3fm" % max_rail_error)
    finish()

func exact_sample(points: PackedVector3Array, at: Vector3) -> int:
    for i in points.size():
        if points[i].distance_squared_to(at)<.000030:
            return i
    return -1

func finish() -> void:
    print("Authored Line 1 tunnel: %d checks, %d failures." % [checks,failures])
    quit(failures)
