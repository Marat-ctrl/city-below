extends SceneTree

const Landmarks := preload("res://scripts/manhattan/times_square_landmark_central.gd")
const CAPE := Vector2(40.70078,-74.01419)
const NEARBY_PORTALS := [
    "row-3h8h~js4r~gixc", "row-kc9g~z2dt_4y8r", "row-nib2-3j3u.upkh",
    "row-yz7g~hrve-zv6d", "row-bcrk-qaxh-fcwy",
]

var checked := 0
var failed := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failed += 1
        printerr("FAIL ",label)


func project(lat: float, lon: float) -> Vector3:
    return Vector3((lon-CAPE.y)*111320.0*cos(deg_to_rad(CAPE.x)),0.0,-(lat-CAPE.x)*111047.0)


func run() -> void:
    var area := Node3D.new()
    root.add_child(area)
    Landmarks.build(area,project,func(_x: float,_z: float) -> float: return 18.2)
    expect(area.get_child_count()==2,"only the two requested exterior landmarks")
    verify(area.get_node_or_null("OneTimesSquare"),"1022581",40.756272,-73.986533,110.6)
    verify(area.get_node_or_null("TimesSquareTower"),"1086069",40.755596,-73.986868,221.3)
    print("Central Times Square landmarks: %d checks, %d failed." % [checked,failed])
    area.free()
    quit(failed)


func verify(building: Node3D, bin: String, lat: float, lon: float, height: float) -> void:
    expect(building!=null,bin+" rooted in the scene")
    if building==null:
        return
    expect(building.get_meta("nyc_bin")==bin and String(building.get_meta("source_url")).begins_with("https://"),
        bin+" geometry and appearance attribution")
    var coordinate := project(lat,lon)
    var at := building.global_position
    expect(Vector2(at.x,at.z).distance_to(Vector2(coordinate.x,coordinate.z))<.32,bin+" footprint position")
    expect(is_equal_approx(at.y,18.2),bin+" terrain grade")
    expect(is_equal_approx(float(building.get_meta("roof_height_m")),height),bin+" published architectural height")
    var outer: PackedVector2Array = building.get_meta("footprint_xz")
    expect(outer.size()==8 and Geometry2D.triangulate_polygon(outer).size()>=18,bin+" official polygon is drawable")
    var archive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_public_entrances.json"))
    var found := 0
    for entrance: Dictionary in archive.entries:
        if entrance.id not in NEARBY_PORTALS:
            continue
        found += 1
        var anchor := project(entrance.lat,entrance.lon)
        expect(not Geometry2D.is_point_in_polygon(Vector2(anchor.x,anchor.z),outer),
            bin+" separate from public threshold "+String(entrance.id))
    expect(found==NEARBY_PORTALS.size(),"verify all nearby MTA pins")
    var visuals := building.find_children("*","MeshInstance3D",true,false)
    expect(visuals.size()>=4 and visuals.size()<=8,bin+" low surface draw count")
    for mesh: MeshInstance3D in visuals:
        expect(mesh.mesh!=null and mesh.mesh.get_aabb().size.y>0.0,bin+" nonempty exterior mesh "+String(mesh.name))
        expect(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,bin+" no shadow-heavy façade")
    var batches := building.find_children("*","MultiMeshInstance3D",true,false)
    var batch_limit := 4 if bin=="1022581" else 3
    expect(not batches.is_empty() and batches.size()<=batch_limit,bin+" compact exterior trim batches")
    if bin=="1022581":
        var fins := building.get_node_or_null("BroadwayStorefrontFins") as MultiMeshInstance3D
        expect(fins!=null and fins.visibility_range_end==96.0,bin+" close-range Broadway storefront relief")
        expect(fins!=null and fins.multimesh.instance_count>=24
            and fins.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,bin+" one shadow-free storefront batch")
    for batch: MultiMeshInstance3D in batches:
        expect(batch.multimesh.instance_count>0 and batch.multimesh.instance_count<=36,bin+" batched trim geometry")
    expect(building.find_children("*","CollisionObject3D",true,false).is_empty()
        and building.find_children("*","Light3D",true,false).is_empty(),bin+" no collision or added lights")
