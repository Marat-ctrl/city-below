extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const ARCHIVE := "res://data/mta_f_terminal_passenger_tracks.json"
const TERMINALS := ["F01","D43"]

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func read_points(city: Node3D, record: Dictionary) -> PackedVector3Array:
    var points := PackedVector3Array()
    for coordinate: Array in record.coordinates:
        points.append(city.project(float(coordinate[0]),float(coordinate[1])))
    return points


func section_x(city: Node3D, frame: Transform3D, record: Dictionary, z: float) -> float:
    var points := read_points(city,record)
    var local := frame.affine_inverse()
    for index in range(1,points.size()):
        var start := local*points[index-1]
        var finish := local*points[index]
        if z < minf(start.z,finish.z) or z > maxf(start.z,finish.z): continue
        if absf(finish.z-start.z) < .001: continue
        return lerpf(start.x,finish.x,inverse_lerp(start.z,finish.z,z))
    return INF


func point_to_route(point: Vector3, route: PackedVector3Array) -> float:
    var nearest := INF
    for i in range(1,route.size()):
        var on := Geometry3D.get_closest_point_to_segment(point,route[i-1],route[i])
        nearest = minf(nearest,point.distance_to(on))
    return nearest


func archive_check(city: Node3D, source: Dictionary) -> void:
    expect(source.F01.station_tracks.size() == 4 and not source.F01.relay_modeled,
        "Jamaica contains only the four station roads and no claimed relay")
    var f_platform: Array = source.D43.f_platform_fids
    expect(source.D43.station_tracks.size() == 8 and f_platform.size() == 2
        and int(f_platform[0]) == 356 and int(f_platform[1]) == 357,
        "Coney Island retains all eight reference station tracks and identifies the F island pair")
    var approach := {}
    var station := {}
    for track: Dictionary in source.D43.station_tracks:
        station[int(track.fid)] = read_points(city,track)
    for road: Dictionary in source.D43.f_approach:
        var path := read_points(city,road)
        var berth_id := int(road.from_platform_fid)
        var port: PackedVector3Array = station[berth_id]
        var connection := minf(point_to_route(path[0],port),point_to_route(path[-1],port))
        expect(connection < .015 and float(road.ind_connection_m) < .015,
            "Culver passenger road connects its station track and the W 8 St through road")
        approach[int(road.fid)] = path
    for link: Dictionary in source.D43.f_crossovers:
        var path := read_points(city,link)
        var left: PackedVector3Array = approach[int(link.joins_fids[0])]
        var right: PackedVector3Array = approach[int(link.joins_fids[1])]
        expect(link.joins_fids[0] != link.joins_fids[1]
            and point_to_route(path[0],left) < .015 and point_to_route(path[-1],right) < .015,
            "the named crossover joins both F roads, not the adjacent Brighton pair")


func describe_deck(city: Node3D, station: String, records: Array) -> void:
    var deck: Dictionary = city._preview_stock_deck(station)
    var frame: Transform3D = deck.frame
    var transverse := {}
    for record: Dictionary in records:
        var x := section_x(city,frame,record,0.0)
        expect(is_finite(x),"public track intersects the game station's central cross-section")
        if is_finite(x): transverse[String(record.track)] = snappedf(x,.001)
    var spans: Array = []
    for span: Vector2 in deck.get("platform_spans",[]):
        spans.append([snappedf(span.x,.001),snappedf(span.y,.001)])
    print("F_TERMINAL_SECTION ",station," ",JSON.stringify({
        "public_track_x_at_game_z0_m":transverse,"game_form":deck.form,
        "game_half_length_m":deck.half_length,"game_edge_m":deck.edge,
        "game_island_edge_m":deck.island_edge,"game_spans_m":spans}))


func aperture_counts(poses: Array[Transform3D], deck: Dictionary) -> Array:
    var counts := []
    for side in [-1,1]:
        var cars := 0
        var apertures := 0
        for index in poses.size():
            var kind := Stock.car_kind("R160B",index)
            var turned := Stock.cab_reversed("R160B",index)
            var slots := Passenger.platform_door_slots(poses[index],side,deck,"R160B",kind,turned)
            if not slots.is_empty(): cars += 1
            apertures += slots.size()
        counts.append([cars,apertures])
    return counts


func describe_calls(city: Node3D) -> void:
    var service = city.traffic
    var seen := {}
    for train in service._runs:
        var corridor = train.corridor
        if corridor.route != "F": continue
        var previous_model := String(corridor.profile.id)
        var old_half := float(corridor.half_body_centres)
        for leg: Dictionary in train.legs:
            if leg.kind != service.Leg.DWELL or leg.station_id not in TERMINALS: continue
            var station := String(leg.station_id)
            var direction := int(leg.direction)
            var key := "%d:%s:%d" % [corridor.index,station,direction]
            if seen.has(key): continue
            seen[key] = true
            var deck: Dictionary = city._preview_stock_deck(station)
            var frame: Transform3D = deck.frame
            var centre := float(leg.distance)-direction*old_half
            corridor.set_stock("R160B")
            var candidate: float = service._fit_stop_center(corridor,centre)
            var reserve := minf(centre,float(corridor.metres[-1])-centre)-float(corridor.half_consist)
            var side: float = service._physical_side(corridor,direction)
            var initial: Array[Transform3D] = service._physical_car_poses(corridor,
                centre+direction*float(corridor.half_body_centres),direction,side)
            var shifted: Array[Transform3D] = []
            if is_finite(candidate):
                shifted = service._physical_car_poses(corridor,
                    candidate+direction*float(corridor.half_body_centres),direction,side)
            var physical: bool = service._has_terminal_road(corridor,station)
            var native_fit := Passenger.formation_fits_platform(initial,deck,"R160B")
            var shifted_fit := Passenger.formation_fits_platform(shifted,deck,"R160B")
            var nearest := frame.affine_inverse()*Vector3(service._track_point(corridor,centre,side))
            var endpoints := []
            for location: Vector3 in [corridor.points[0],corridor.points[-1]]:
                var relative := frame.affine_inverse()*location
                endpoints.append([snappedf(relative.x,.001),snappedf(relative.y,.001),snappedf(relative.z,.001)])
            print("F_TERMINAL_CALL ",key," ",JSON.stringify({
                "role":leg.call_kind,"original_rail_reserve_m":snappedf(reserve,.001),
                "fit_shift_m":snappedf(candidate-centre,.001) if is_finite(candidate) else null,
                "original_centres_open_by_side":aperture_counts(initial,deck),
                "shifted_centres_open_by_side":aperture_counts(shifted,deck),
                "strict_formation":native_fit,"strict_shifted":shifted_fit,"physical_turnback":physical,
                "game_berth_xz_m":[snappedf(nearest.x,.001),snappedf(nearest.z,.001)],
                "game_route_ends_in_station_frame":endpoints}))
            expect(initial.size() == 10 and nearest.is_finite(),"both terminal calls sample all ten R160B car poses")
            if "--require-docking" in OS.get_cmdline_user_args():
                expect(shifted_fit and physical,"the entire shifted formation and berth are proved")
            corridor.set_stock(previous_model)
    expect(seen.size() == 8,"both city F patterns checked in both directions at their two terminals")


func run() -> void:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    expect(archive is Dictionary,"public track observations are available")
    if not archive is Dictionary:
        quit(failures)
        return
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    archive_check(city,archive)
    for station: String in TERMINALS:
        describe_deck(city,station,archive[station].station_tracks)
    describe_calls(city)
    print("F terminal geometry: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    quit(failures)
