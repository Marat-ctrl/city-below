extends SceneTree

const Portal := preload("res://scripts/manhattan/transfer_portal.gd")
const INLET_HALF_WIDTH := 1.16

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func run() -> void:
    var city := preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var bryant := int(city.by_id["D16"])
    var shuttle := int(city.by_id["902"])
    city.select_station(bryant)
    var north: Node3D = city._transfer_portal_for(bryant,shuttle)
    var south: Node3D = city._transfer_portal_for(bryant,int(city.by_id["724"]))
    var preview := north.get_node_or_null("RouteGlimpse") as MeshInstance3D
    expect(is_instance_valid(preview) and preview.is_visible_in_tree(),"north mouth shows the corridor before walking")
    expect(south.get_node_or_null("RouteGlimpse")==null,"the unrelated Fifth Avenue mouth is unchanged")
    var key := Vector2i(bryant,shuttle)
    var path: PackedVector3Array = city._world_transfer_paths[key].duplicate()
    if preview: check_mesh(north,preview,path)

    var original := Portal.new()
    original.build("Unstaged portal","")
    expect(collision_boxes(original)==collision_boxes(north),"the route glimpse adds or changes no portal collider")
    original.free()
    var across: Vector3 = north.approach_direction()
    expect(north.to_local(north.trigger_point()).distance_to(Vector3(1.08,0,0))<.002 and
        is_equal_approx(float(north.trigger_half_width()),.87),"the verified trigger position and width stay put")
    city.body.global_position = north.trigger_point()-across*.32+Vector3.UP*.033
    city.body.global_rotation.y = atan2(-across.x,-across.z)
    city.body.velocity = Vector3.ZERO
    await physics_frame
    await physics_frame
    for side: float in [-1,1]:
        var edge: Vector3 = north.to_global(Vector3(-.25,.04,side*1.43))
        expect(city.body.test_move(Transform3D(Basis.IDENTITY,edge),across*.60,null,.006,false),
            "the original capsule can't squeeze beside the portal frame")
    for step in 24:
        city.walk_step(1.0/60.0,Vector2(0,-1),false,true)
        if is_instance_valid(city.active_passage): break
    expect(is_instance_valid(city.active_passage) and city.transfer_destination==shuttle,
        "walking through the original trigger opens the real paid corridor")
    if preview: expect(not preview.is_visible_in_tree(),"the portal hides its preview when the real corridor takes over")
    expect(path==city._world_transfer_paths[key],"the glimpse does not modify the live paid route")
    print("Bryant Park north mouth: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    quit(failures)


func collision_boxes(portal: Node3D) -> Array[Array]:
    var boxes: Array[Array] = []
    for node: CollisionShape3D in portal.get_node("ApproachFloorAndWalls").get_children():
        var shape := node.shape as BoxShape3D
        boxes.append([node.position,shape.size])
    return boxes


func check_mesh(portal: Node3D, preview: MeshInstance3D, path: PackedVector3Array) -> void:
    var points: PackedVector3Array = preview.get_meta("centerline")
    var end: Vector3 = portal.to_global(points[-1])
    var aligned := Geometry3D.get_closest_point_to_segment(end,path[1],path[2])
    expect(points.size()==3 and portal.to_global(points[1]).distance_to(path[1])<.01 and end.distance_to(aligned)<.01,
        "the reveal is clipped from the true first bend, not a fictional passage")
    expect(points[0].is_equal_approx(Vector3(3.84,0,0)) and points[-1].z>.1 and
        points[1].length()+points[1].distance_to(points[-1])<=14.01,"the reveal starts at the old cap and stays within 14 m")
    expect(preview.mesh.get_surface_count()==1 and preview.get_child_count()==0,"one enclosed render mesh, no new scene bodies")
    var vertices: PackedVector3Array = preview.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    expect(vertices.size()==78,"the sealed tube includes its distant cap and the gallery seam panels")
    var bounds := preview.mesh.get_aabb()
    expect(is_equal_approx(bounds.position.z,-1.68) and is_equal_approx(bounds.end.y,2.46),
        "visual jambs close the actual gallery width and rise without narrowing the inlet")
    for side: float in [-1,1]:
        for y: float in [0.0,2.39]:
            var inlet := Vector3(3.84,y,side*INLET_HALF_WIDTH)
            expect(vertices.has(inlet),"preview meets the original 2.32 m by 2.39 m inlet")
