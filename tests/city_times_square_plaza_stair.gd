extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Builder := preload("res://scripts/manhattan/street_builder.gd")
const StreetArt := preload("res://scripts/manhattan/street_entrance_art.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const STAIR := "row-3h8h~js4r~gixc"
const LIFT := "row-kc9g~z2dt_4y8r"

var failures := 0
var floor_samples := 0


func _initialize() -> void: run.call_deferred()


func run() -> void:
    var city := Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var station: int = city.by_id["902"]
    city.select_station(station)
    expect(Builder.build(city,station,STAIR),"Broadway Plaza stair builds with its existing path")
    var entrance := city._street_links.get(station) as Node3D
    if is_instance_valid(entrance) and entrance.get_meta("official_id","")==STAIR:
        var street: Vector3 = entrance.street_position()
        var published: Vector3 = city.project(40.7561767,-73.9863927)
        expect(Vector2(street.x,street.z).distance_to(Vector2(published.x,published.z))<.01,
            "stair mouth stays on the MTA point")
        var lifts: Array = city.evidence.entrances_by_complex["611"].filter(
            func(row: Dictionary) -> bool: return row.id==LIFT)
        expect(lifts.size()==1 and StreetArt.style(lifts[0]).is_empty(),"nearby reference lift is not dressed as this stair")
        var frontage := entrance.get_node_or_null("StreetEntranceMouth/StreetFrontage") as Node3D
        expect(frontage!=null and entrance.get_meta("street_finish","")=="times_square_plaza",
            "the exact stair has its own frontage")
        var canopy := frontage.get_node_or_null("CanopyGlass") as MeshInstance3D if frontage else null
        expect(canopy!=null,"the black canopy carries a triangular glass mesh")
        if canopy:
            var vertices: PackedVector3Array = canopy.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
            var bounds := canopy.mesh.get_aabb()
            expect(vertices.size()>=48 and bounds.size.x>3.0 and bounds.size.z>2.0 and bounds.size.y>.04,
                "the overhead silhouette spans the stair and has raised triangular facets")
        var light := frontage.get_node_or_null("CanopyDownlight") as Node3D if frontage else null
        expect(light!=null and light.position.y>3.0 and light.position.z<-.4,
            "the downlight hangs beneath the canopy lattice, clear of the stair")
        if light:
            expect(light.get_children().all(func(part: Node) -> bool: return part is MeshInstance3D),
                "the downlight is visual only")
        var paving := frontage.get_node_or_null("PlazaPavers") as MeshInstance3D if frontage else null
        expect(paving!=null,"the Broadway Plaza approach uses a paving finish")
        if paving:
            var surface := paving.mesh.get_aabb()
            expect(surface.position.z>0 and surface.end.z<9,
                "the paving is within the short street approach, never over the stair opening")
            expect(paving.get_child_count()==0,"the paving overlay does not add a collision floor")
        var hole: Array = entrance.street_hole()
        expect(hole.size()==4 and is_equal_approx(float(hole[2]),Passage.HALF_WIDTH+.041),
            "landmark frontage does not widen or displace the street cutout")
        await physics_frame
        await physics_frame
        check_floor(entrance)
    else:
        expect(false,"the walking link retains the exact stair ID")
    print("Times Square Broadway Plaza: %d floor samples, %d failures." % [floor_samples,failures])
    city.queue_free()
    await process_frame
    quit(failures)


func check_floor(entrance: Node3D) -> void:
    var street: Vector3 = entrance.street_position()
    var outward: Vector3 = entrance.street_out()
    var right := Vector3.UP.cross(outward)
    for z: float in [.22,1.30,2.50]:
        for x: float in [-.76,0,.76]:
            check_floor_point(street+outward*z+right*x)
    var path: PackedVector3Array = entrance.walk_points()
    expect(path.size()>1 and path[-1].distance_to(street)<.01,"continuous rebuilt stair reaches the public threshold")
    if path.size()<2: return
    var direction := (path[-2]-street).normalized()
    var depth := minf(4.5,path[-2].distance_to(street)-.15)
    for sample: int in range(1,10):
        check_floor_point(street+direction*(depth*float(sample)/10.0))
    var hip := Vector3.UP*1.35
    expect(ray(street+outward*1.8+hip,street+direction*2.0+hip).is_empty(),
        "canopy supports do not obstruct the pedestrian centreline")


func check_floor_point(point: Vector3) -> void:
    floor_samples += 1
    expect(not ray(point+Vector3.UP*.27,point-Vector3.UP*.36).is_empty(),"stairs or apron support the player at "+str(point))


func ray(first: Vector3, last: Vector3) -> Dictionary:
    return root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(first,last,1))


func expect(condition: bool, label: String) -> void:
    if condition: return
    printerr("FAIL ",label)
    failures += 1
