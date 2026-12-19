extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Galleries := preload("res://scripts/manhattan/bryant_park_galleries.gd")
const WEST_BADGES := ["1","2","3","A","C","E","N","Q","R","S","W"]

var failures := 0
var walks := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ",note)


func run() -> void:
    var city := Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var bryant: int = city.by_id["D16"]
    var shuttle: int = city.by_id["902"]
    var fifth: int = city.by_id["724"]
    city.select_station(bryant)
    if not city._has_bryant_galleries(bryant):
        printerr("FAIL the distinct Bryant Park gallery plan did not fit; fallback stayed active")
        quit(1)
        return
    var kit: Node3D = city.station_nodes[bryant]
    var north: Node3D = city._transfer_portal_for(bryant,shuttle)
    var south: Node3D = city._transfer_portal_for(bryant,fifth)
    expect(north!=south and north.global_position.distance_to(south.global_position)>10.0,
        "Times Sq and 5 Av use distinct paid mouths")
    expect(north.approach_direction().dot(south.approach_direction())<-.99,
        "Times Sq faces west and 5 Av faces east")
    expect(north.approach_direction().x<0.0 and south.approach_direction().x>0.0,
        "the two mouths face the correct avenues")
    expect(north.global_position.z<south.global_position.z,
        "the Shuttle door lies north of the 5 Av door")
    expect(city.transfer_portals[bryant]!=north and city.transfer_portals[bryant]!=south,
        "the existing street exit uses neither paid mouth")
    expect(shuttle not in city.available_transfers(fifth),"5 Av must reach Shuttle through Bryant Park")
    var street: Node3D = city.transfer_portals[bryant]
    expect(route_codes(street.find_children("*","Label3D",true,false),"route_code").is_empty()
            and street.find_children("*","Label3D",true,false).any(func(label: Label3D) -> bool: return label.text=="Exit"),
        "street exit advertises no paid transfers")
    check_times_stairs(kit,city._bryant_gallery_layout["902"])
    for pair in [[north,fifth],[south,shuttle]]:
        city.body.global_position = pair[0].trigger_point()+Vector3.UP*.025
        var feet: Vector3 = city.body.global_position
        expect(not city.start_transfer(pair[1]) and city.body.global_position==feet,
            "a neighboring gallery cannot be activated from the wrong mouth")

    await physics_frame
    await physics_frame
    var deck: Dictionary = kit.boarding_geometry()
    var roof_y := kit.global_position.y+6.70
    var space := root.world_3d.direct_space_state
    for target: String in Galleries.TARGETS:
        var gallery: Dictionary = city._bryant_gallery_layout[target]
        var portal: Node3D = city._transfer_portal_for(bryant,city.by_id[target])
        expect(portal.global_position.y>roof_y, target+" floor clears the modeled station roof")
        var labels := portal.find_children("*","Label3D",true,false)
        var routes := route_codes(labels,"route_code")
        expect(routes==(WEST_BADGES if target=="902" else ["7","7X"]),
            target+" signs the correct trains at its own paid mouth")
        if target=="902":
            expect(labels.any(func(label: Label3D) -> bool: return label.text=="To Times Sq"),
                "west landing advertises continuing to Times Square")
            expect(labels.filter(func(label: Label3D) -> bool: return label.has_meta("route_code")).all(
                func(label: Label3D) -> bool: return readable_at(label,5.0)),
                "west landing badges meet the 720p and 1080p text-size budget")
        for stair: PackedVector3Array in gallery.stairs:
            var x := absf(stair[0].x)
            var outer_rail := float(deck.outer)+1.42
            var inner_rail := float(deck.edge)-1.43
            expect(minf(x-inner_rail,outer_rail-x)>Galleries.STAIR_HALF+1.82,
                target+" stair lies between the two running envelopes")
            var direction := Vector3(0,0,float(gallery.north))
            var mouth: Vector3 = gallery.mouth
            var exit: Vector3 = gallery.out
            var walk := PackedVector3Array([
                kit.to_global(stair[0]-direction*.80),
                kit.to_global(stair[0]),
                kit.to_global(stair[1]),
                kit.to_global(Vector3(stair[1].x,mouth.y,mouth.z)),
                kit.to_global(mouth-exit*.75),
            ])
            expect(floor_is_continuous(city,space,walk),target+" has floor collision from each island")
            expect(walk_route(city,walk),target+" physically walks up and across from each island")
            walk.reverse()
            expect(walk_route(city,walk),target+" physically walks back down to each island")
    var shuttle_stair_signs := 0
    for label: Label3D in kit.find_children("PlatformMarker*", "Label3D", true, false):
        if label.get_meta("station_text","") != "Times Sq": continue
        shuttle_stair_signs += 1
        expect(label.text=="Times Sq","the stair sign title stays on one line above the S badge")
    expect(shuttle_stair_signs==2,"each Shuttle staircase has its own legible sign")
    var stair_walks := walks
    expect(stair_walks==8,"both public galleries were walked in each direction from both islands")
    var has_chain := await walk_chain(city,shuttle,bryant,fifth)
    expect(has_chain,"the Port Authority to 5 Av chain never resets the player between stops")
    print("Bryant Park gallery mouths: %d staircase walks, through-walk=%s, %d failures." % [
        stair_walks,has_chain,failures])
    quit(failures)


func route_codes(labels: Array, key: String) -> Array[String]:
    var routes: Array[String] = []
    for label: Label3D in labels:
        if label.has_meta(key): routes.append(String(label.get_meta(key)))
    routes.sort()
    return routes


func readable_at(label: Label3D, metres: float) -> bool:
    var letter_height := label.font.get_ascent(label.font_size)*label.pixel_size
    var field_height := 2.0*tan(deg_to_rad(32.0))*metres
    return 720.0*letter_height/field_height>=9.0 and 1080.0*letter_height/field_height>=13.5


func check_times_stairs(kit: Node3D, gallery: Dictionary) -> void:
    var titles := kit.find_children("PlatformMarker*","Label3D",true,false).filter(
        func(label: Label3D) -> bool: return label.get_meta("station_text","")=="To Times Sq")
    expect(titles.size()==2,"both Bryant Park islands show the west transfer before the stair")
    var all_badges := kit.find_children("RouteBadge*","Label3D",true,false)
    var toward := kit.global_basis.z*float(gallery.north)
    for title: Label3D in titles:
        expect(title.global_basis.z.dot(toward)<-.99,"west sign faces the platform approach")
        var badges := all_badges.filter(func(label: Label3D) -> bool:
            var offset := title.to_local(label.global_position)
            return absf(offset.x)<.99 and absf(offset.z)<.06 and offset.y<0.0 and offset.y>-.6)
        var rows := {}
        for label: Label3D in badges: rows[roundi(title.to_local(label.global_position).y*100)] = true
        expect(route_codes(badges,"route_id")==WEST_BADGES and rows.size()==2,
            "each north staircase lists all onward trains on two rows")
        expect(readable_at(title,6.0) and badges.all(func(label: Label3D) -> bool: return readable_at(label,6.0)),
            "stair sign meets the 720p and 1080p text-size budget")


func floor_is_continuous(city: Node3D, space: PhysicsDirectSpaceState3D, route: PackedVector3Array) -> bool:
    for i in range(1,route.size()):
        var a := route[i-1]
        var b := route[i]
        var samples := maxi(1,ceili(a.distance_to(b)/.42))
        for sample in range(samples+1):
            var point := a.lerp(b,float(sample)/samples)
            var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.24,point-Vector3.UP*.24,
                1,[city.body.get_rid()])
            if space.intersect_ray(ray).is_empty():
                printerr("Missing stair floor at ",point)
                return false
    return true


func walk_route(city: Node3D, route: PackedVector3Array, place_at_start := true) -> bool:
    if place_at_start:
        city.body.global_position = route[0]+Vector3.UP*.035
        city.body.velocity = Vector3.ZERO
    for i in range(1,route.size()):
        var length := route[i-1].distance_to(route[i])
        var steps := ceili(length*20.0)+65
        for step in steps:
            var feet: Vector3 = city.body.global_position
            var toward := route[i]-feet
            toward.y = 0.0
            if toward.length()<.10 and absf(feet.y-route[i].y)<.28: break
            city.body.rotate_y(atan2(-toward.x,-toward.z)-city.body.rotation.y)
            city.walk_step(1./60,Vector2(0,-1),false,true)
            if step==steps-1 or feet.distance_to(city.body.global_position)>.24:
                printerr("Blocked stair walk at ",feet," for ",route[i],"; current ",city.body.global_position)
                return false
    walks += 1
    return true


func walk_chain(city: Node3D, shuttle: int, bryant: int, fifth: int) -> bool:
    var port: int = city.by_id["A27"]
    var seventh: int = city.by_id["127"]
    city.select_station(port)
    city.body.global_position = city._transfer_portal_for(port,seventh).trigger_point()+Vector3.UP*.03
    city.body.velocity = Vector3.ZERO
    await physics_frame
    if not await walk_paid(city,port,seventh): return false
    if not await walk_paid(city,seventh,shuttle): return false
    if not await walk_paid(city,shuttle,bryant): return false
    var kit: Node3D = city.station_nodes[bryant]
    var north: Dictionary = city._bryant_gallery_layout["902"]
    var south: Dictionary = city._bryant_gallery_layout["724"]
    var first: PackedVector3Array = north.stairs[1]
    var next: PackedVector3Array = south.stairs[1]
    var north_axis := Vector3(0,0,float(north.north))
    var bypass: float = kit.boarding_geometry().edge+.405
    var first_foot := first[0]-north_axis*.83
    var next_foot := next[0]-north_axis*.83
    var crossing := PackedVector3Array([
        city.body.global_position,
        kit.to_global(Vector3(first[1].x,north.mouth.y,north.mouth.z)),
        kit.to_global(first[1]),
        kit.to_global(first[0]),
        kit.to_global(first_foot),
        kit.to_global(Vector3(bypass,first_foot.y,first_foot.z)),
        kit.to_global(Vector3(bypass,next_foot.y,next_foot.z)),
        kit.to_global(next_foot),
        kit.to_global(next[0]),
        kit.to_global(next[1]),
        kit.to_global(Vector3(next[1].x,south.mouth.y,south.mouth.z)),
        city._transfer_portal_for(bryant,fifth).trigger_point()
            -city._transfer_portal_for(bryant,fifth).approach_direction()*.21,
    ])
    if not walk_route(city,crossing,false): return false
    return await walk_paid(city,bryant,fifth)


func walk_paid(city: Node3D, source: int, target: int) -> bool:
    var feet: Vector3 = city.body.global_position
    if city.current_index!=source or not city.start_transfer(target) or city.body.global_position!=feet:
        return false
    var path: PackedVector3Array = city._world_transfer_paths[Vector2i(source,target)]
    var route: PackedVector3Array = city.active_passage.walk_points()
    if route[0].distance_to(path[-1])<route[0].distance_to(path[0]): route.reverse()
    route.append(path[-1]-city._transfer_portal_for(target,source).approach_direction()*.75)
    await physics_frame
    return walk_route(city,route,false) and city.current_index==target and not is_instance_valid(city.active_passage)
