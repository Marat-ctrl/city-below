extends SceneTree

const CASES := [
    ["2",0,"248",Vector2(5358.506,3465.154),1.2],
    ["J",0,"J20",Vector2(11972.24,1880.41),1.2],
    ["F",1,"D42",Vector2(3346.216,13761.5),1.2],
    ["N",1,"R25",Vector2(349.6672,-1217.381),1.6],
    ["2",0,"229",Vector2(707.705,-1086.044),1.4],
]
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func xz(p: Vector3) -> Vector2: return Vector2(p.x,p.z)

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    for fixture in CASES:
        var route := String(fixture[0])
        var path: int = fixture[1]
        var station := String(fixture[2])
        var anchor: Vector2 = fixture[3]
        var line: Dictionary = city.lines.filter(func(l):return l.id==route)[0]
        var shape: PackedVector3Array = city.track_mesh._sample_path(line.paths[path],route,city.project,city._rail_level)
        var family := city.track_mesh._family(route) as String
        var vertex := 0
        for i in shape.size():
            if xz(shape[i]).distance_squared_to(anchor)<xz(shape[vertex]).distance_squared_to(anchor): vertex=i
        expect(xz(shape[vertex]).distance_to(anchor)<.02,"%s %s source sample exists" % [route,station])
        var source := shape[vertex]
        var heading := shape[mini(shape.size()-1,vertex+2)]-shape[maxi(0,vertex-2)]
        heading.y=0.0
        var frame: Transform3D = city.placements[city.by_id[station]]
        expect(absf(frame.basis.z.dot(heading.normalized()))<.55,"%s approaches %s across its edited station axis" % [route,station])
        var align := Callable(city,"_platform_axis")
        var fitted: Vector3 = align.call(source,family,route,heading.normalized()) if align.get_argument_count()>=4 else align.call(source,family,route)
        var pull := xz(fitted).distance_to(xz(source))
        expect(pull<=float(fixture[4]),"%s %s lateral station-axis pull %.3fm (limit %.2fm)" % [route,station,pull,fixture[4]])
        var fitted_full: PackedVector3Array = city.traffic._aligned_points(shape,family,align,Callable(),route)
        var nearest := INF
        for aligned in fitted_full: nearest=minf(nearest,xz(aligned).distance_to(xz(source)))
        expect(nearest<=float(fixture[4])*1.5,"%s %s service path passes within %.3fm of verified input sample" % [route,station,nearest])
    print("Station axis headings: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
