extends SceneTree

const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const STAIR_X := 7.355
const MEZZANINE := 4.77
const LEGEND := "Downtown &\nBrooklyn"

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",note)


func kit(id: String, yaw: float) -> Node3D:
    var model := StationKit.new()
    root.add_child(model)
    model.rotation.y = yaw
    model.build({"id":id,"name":"42 St","routes":["A","C","E"]},
        {"form":"dual","four_track_widths":Vector2(2.16,12.55),"platform_stagger_m":76.0})
    return model


func run() -> void:
    await verify_stair(0.0,-STAIR_X)
    await verify_stair(PI,STAIR_X)
    var other := kit("R16",0.0)
    var signs := other.get_node("PublicStation").find_children("*","Label3D",false,false)
    expect(not signs.any(func(label: Label3D) -> bool: return label.text==LEGEND),
        "other mezzanines do not inherit the Eighth Avenue destinations")
    other.queue_free()
    print("Port Authority downtown stair: %d checks, %d failures." % [checks,failures])
    quit(failures)


func verify_stair(yaw: float, downtown: float) -> void:
    var model := kit("A27",yaw)
    var art := model.get_node("PublicStation")
    var labels := art.find_children("*","Label3D",false,false)
    var titles := labels.filter(func(label: Label3D) -> bool: return label.text==LEGEND)
    var sign_edge := Vector3.INF
    var sign_out := Vector3.ZERO
    expect(titles.size()==1,"exactly one downtown stair sign at yaw %.1f" % yaw)
    if titles.size()==1:
        var title := titles[0] as Label3D
        var legend_width := 0.0
        for line in title.text.split("\n"):
            var pixels := title.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1.0,title.font_size).x
            legend_width = maxf(legend_width,pixels*title.pixel_size)
        var title_center := title.position+title.basis.x*(legend_width*.5)
        var approach := Vector3(downtown,MEZZANINE+1.62,-.80)
        expect(absf(title_center.x-downtown)<.64 and title.basis.z.dot(approach-title_center)>.30,
            "the sign faces the mezzanine before the downtown descent")
        expect(title.position.y>MEZZANINE+1.97 and title.position.y<MEZZANINE+2.35,
            "the sign fits overhead below the mezzanine soffit")
        var badges: Array[String] = []
        var first_badge := INF
        for label: Label3D in labels:
            if label.position.distance_to(title.position)<1.65 and label.has_meta("route_id"):
                badges.append(label.get_meta("route_id"))
                first_badge = minf(first_badge,(label.position-title.position).dot(title.basis.x))
                if label.text=="E":
                    sign_edge = label.to_global(Vector3.RIGHT*.116)
                    sign_out = label.global_basis.z
        badges.sort()
        expect(badges==["A","C","E"],"downtown sign carries A/C/E and no unrelated route")
        expect(is_finite(first_badge) and first_badge-legend_width>.145,
            "the two-line legend leaves room for the first route disk and a gap")
        expect(labels.any(func(label: Label3D) -> bool:
            return label.text=="↓" and label.position.distance_to(title.position)<.70),
            "the down arrow appears next to the legend")
    var pickets := art.get_node_or_null("Port Authority Stair Pickets") as MultiMeshInstance3D
    expect(pickets!=null and pickets.multimesh.instance_count>=12,
        "the downtown stair has a batch of closely spaced steel pickets")
    await physics_frame
    await physics_frame
    var world := root.world_3d.direct_space_state
    if sign_edge.is_finite():
        var rim_ray := PhysicsRayQueryParameters3D.create(sign_edge+sign_out*.12,sign_edge-sign_out*.12,1)
        rim_ray.hit_from_inside = true
        expect(world.intersect_ray(rim_ray).is_empty(),"the tiled return does not clip the E disk")
    for z: float in [-.64,1.56,5.63,9.73,10.64]:
        var floor_y := lerpf(MEZZANINE,StationKit.PLATFORM_Y,clampf((z-1.21)/9.0,0.0,1.0))
        var foot: Vector3 = model.to_global(Vector3(downtown,floor_y,z))
        var floor_ray := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.15,foot-Vector3.UP*.15,1)
        var head_ray := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.25,foot+Vector3.UP*1.86,1)
        expect(not world.intersect_ray(floor_ray).is_empty() and world.intersect_ray(head_ray).is_empty(),
            "walkable headroom along downtown stair at z %.2f" % z)
    model.queue_free()
    await process_frame
