extends SceneTree

var failures := 0
var checks := 0
var footprint_checks := 0

func _initialize() -> void:
    run.call_deferred()

func expect(value: bool, why: String) -> void:
    checks += 1
    if value: return
    print("FAIL ", why)
    failures += 1

func run() -> void:
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built:
        await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    expect(scene.street_paving.get_node_or_null("TimesSquareLandmarks")==null,
        "Times Square buildings do not spawn in the initial Coney Island scene")
    scene.select_station(scene.by_id["902"])
    var near: Vector3 = scene.project(40.7561767,-73.9863927)
    near.y = scene.terrain.ground_at(near.x,near.z)
    scene._start_street(near)
    var district := scene.street_paving.get_node_or_null("TimesSquareLandmarks") as Node3D
    expect(district!=null and district.is_visible_in_tree(),"moving on the surface near Times Square loads the landmarks")
    if district != null:
        var buildings: Array[Node] = []
        for zone: String in ["West","Central","East"]:
            var group := district.get_node_or_null(zone)
            var meshes := [] if group == null else group.find_children("*","MeshInstance3D",true,false)
            expect(group != null and group.get_child_count()==2 and not meshes.is_empty(),
                "the %s zone has two exterior models" % zone)
            if group != null:
                buildings.append_array(group.get_children())
        await physics_frame
        await physics_frame
        check_walking(scene,buildings)
        check_footprints(scene,buildings)
        expect(district.find_children("*","CollisionObject3D",true,false).is_empty(),
            "landmark façades do not introduce subway, street-threshold or platform collisions")
        scene._start_street(near)
        expect(scene.street_paving.get_node_or_null("TimesSquareLandmarks")==district,"revisiting does not duplicate world meshes")
        var distant := near+Vector3.RIGHT*1000.0
        scene._stream_sidewalk(distant)
        expect(not district.visible,"the district turns off beyond its street display range")
        scene._start_street(near)
        expect(district.visible,"the district returns when the surface is revisited")
        scene._leave_street()
        expect(not district.is_visible_in_tree(),"leaving street mode hides the surface-only landmarks")
    print("Times Square street landmarks: %d checks, %d footprint samples, %d failures." % [checks,footprint_checks,failures])
    quit(failures)

func check_footprints(scene: Node3D, buildings: Array[Node]) -> void:
    var outlines: Array[PackedVector2Array] = []
    for building: Node3D in buildings:
        var outline: PackedVector2Array = building.get_meta("footprint_xz",PackedVector2Array())
        expect(outline.size()>=3,"%s has a street-level footprint" % building.name)
        expect(float(building.get_meta("roof_height_m",0))>0,"%s has a source roof height" % building.name)
        expect(String(building.get_meta("source_url","")).begins_with("https://"),"%s has a source" % building.name)
        if outline.size()>=3: outlines.append(outline)
    var loaded := 0
    for complex: String in ["611","609"]:
        for entry: Dictionary in scene.evidence.entrances_by_complex[complex]:
            if not scene._street_records.has(entry.id): continue
            var owner: int = scene.by_id[entry.stop_id]
            var ok: bool = scene._load_nearby_mouth(owner,entry.id)
            expect(ok,"%s still builds its own mouth" % entry.id)
            if not ok: continue
            for door: Node3D in scene._street_links.values():
                if door.get_meta("official_id","")!=entry.id: continue
                var hole: Array = door.street_hole()
                expect(hole.size()==4,"%s has a public stair opening" % entry.id)
                if hole.size()!=4: break
                loaded += 1
                check_apron(hole,outlines,entry.id)
                check_straight_entry(scene,hole,entry.id)
                break
    expect(loaded==38,"all 38 outdoor entrances and exits loaded")

func check_apron(hole: Array, outlines: Array[PackedVector2Array], id: String) -> void:
    var at: Vector3 = hole[0]
    var outward: Vector3 = hole[1]
    var right := Vector3.UP.cross(outward)
    var overlaps := 0
    var ticks := ceili((float(hole[3])+1.0)/.20)
    for i in range(-5,ticks+1):
        for j in range(-4,5):
            var sample := at-outward*clampf(i*.20,-1.0,float(hole[3]))+right*float(hole[2])*j/4.0
            var point := Vector2(sample.x,sample.z)
            for outline: PackedVector2Array in outlines:
                footprint_checks += 1
                if Geometry2D.is_point_in_polygon(point,outline): overlaps += 1
    expect(overlaps==0,"%s public stair apron intersects %d facade samples" % [id,overlaps])

func check_straight_entry(scene: Node3D, hole: Array, id: String) -> void:
    var at: Vector3 = hole[0]
    var outward: Vector3 = hole[1]
    var from := Vector2(at.x,at.z)
    var direction := Vector2(outward.x,outward.z)
    var approach := from+direction*3.0
    var lip := from-direction*float(hole[3])
    expect(scene._landmark_footprints.constrain(approach,lip).distance_to(lip)<.01,
        "%s straight approach is clear at player width" % id)
    expect(scene._landmark_footprints.constrain(lip,approach).distance_to(approach)<.01,
        "%s straight exit is clear at player width" % id)

func check_walking(scene: Node3D, buildings: Array[Node]) -> void:
    for building: Node3D in buildings:
        var shape: PackedVector2Array = building.get_meta("footprint_xz",PackedVector2Array())
        var saw_wall := false
        for i in shape.size():
            var a := shape[i]
            var b := shape[(i+1)%shape.size()]
            if a.distance_to(b)<4.0: continue
            var middle := (a+b)*.5
            var tangent := (b-a).normalized()
            var outward := Vector2(-tangent.y,tangent.x)
            if Geometry2D.is_point_in_polygon(middle+outward*.85,shape): outward = -outward
            var start := middle+outward*.85
            var end := middle-outward*.85
            if not Geometry2D.is_point_in_polygon(end,shape): continue
            var stop: Vector2 = scene._landmark_footprints.constrain(start,end)
            var travelled := start.distance_to(stop)
            if travelled<.20 or travelled>.80: continue
            var grade: float = scene.terrain.ground_at(start.x,start.y)
            var edge_grade: float = scene.terrain.ground_at(stop.x,stop.y)
            if not is_finite(grade) or not is_finite(edge_grade) or absf(grade-edge_grade)>.40: continue
            scene._start_street(Vector3(start.x,grade,start.y))
            scene.body.rotation = Vector3.ZERO
            scene._walk_surface(.26,-outward,false)
            var actual: Vector3 = scene.body.global_position
            var feet := Vector2(actual.x,actual.z)
            if not scene.street_active: continue
            var open_sidewalk := false
            for extra: float in [0.0,1.0,2.0,3.0,4.0,6.0]:
                var outside := start+outward*extra
                var sidewalk_y: float = scene.terrain.ground_at(outside.x,outside.y)
                if not is_finite(sidewalk_y): continue
                var street_landing: Dictionary = scene._flight_landing(Vector3(outside.x,sidewalk_y+1.70,outside.y))
                if street_landing.get("street",false):
                    open_sidewalk = true
                    break
            # Shared lot boundaries can face a neighboring building rather than public sidewalk.
            if not open_sidewalk: continue
            expect(start.distance_to(feet)>.20 and feet.distance_to(stop)<.04,
                "%s live player walks forward but stops at the facade" % building.name)
            expect(not Geometry2D.is_point_in_polygon(feet,shape),"%s is solid at street level" % building.name)
            var landing: Dictionary = scene._flight_landing(Vector3(end.x,grade+1.70,end.y))
            expect(landing.is_empty(),"%s interior cannot be entered by landing the free camera" % building.name)
            saw_wall = true
            break
        expect(saw_wall,"%s had a viable street-level collision check" % building.name)
