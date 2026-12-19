extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const LINKS := [
    {"stop":"902","gallery":"north_connector","side":1.0,"max_run":286.57},
    {"stop":"724","gallery":"south_mezzanine","side":-1.0,"max_run":295.0},
]

var failures := 0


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
    for link: Dictionary in LINKS:
        var stop: int = city.by_id[link.stop]
        city.select_station(stop)
        var portal: Node3D = city.transfer_portals.get(stop)
        if not is_instance_valid(portal):
            expect(false,link.stop+" has a paid portal")
            continue
        city.body.global_position = portal.trigger_point()+Vector3.UP*.025
        if not city.start_transfer(bryant):
            expect(false,link.stop+" has a continuous paid passage to Bryant Park")
            continue
        var route: PackedVector3Array = city.active_passage.walk_points()
        var path: PackedVector3Array = city._world_transfer_paths[Vector2i(stop,bryant)]
        var station: Node3D = city.station_nodes[bryant]
        var landing: Vector3 = city._transfer_portal_for(bryant,stop).global_position
        var north := station.global_basis.z
        if north.z>0.0: north = -north
        var station_flight := path[-3]-path[-2]
        var hits := 0
        var samples := 0
        var run_m := 0.0
        for i in range(1,route.size()):
            var a := route[i-1]
            var b := route[i]
            var flat_run := Vector2(a.x-b.x,a.z-b.z).length()
            run_m += flat_run
            var cuts := maxi(1,ceili(a.distance_to(b)/.6))
            for cut in range(cuts+1):
                samples += 1
                if Passage.blocked_by_rails(a.lerp(b,float(cut)/cuts),city.track_mesh): hits += 1
        expect(hits==0,link.stop+" staircase and gallery stay out of the rail envelope")
        expect(city.active_passage.get_meta("level_variant","")==link.gallery,link.stop+" uses its own public gallery")
        expect(city.active_passage.get_meta("approximate_geometry",false),link.stop+" geometry is not treated as surveyed")
        expect(path[-1].distance_to(landing)<.025,link.stop+" joins Bryant Park without moving the station portal")
        expect(path[-3].y>station.global_position.y+6.7,link.stop+" gallery stays above the modeled IND station roof")
        if city._has_bryant_galleries(bryant):
            expect(path[-1].y>station.global_position.y+6.7,link.stop+" enters its own upper gallery")
        else:
            expect(station_flight.y>3.0 and station_flight.dot(north)*link.side>7.0,
                link.stop+" descends to Bryant Park from its own north/south side")
        expect(run_m<float(link.max_run),link.stop+" does not take a long detour")
        print("%s → D16: %.1f m, %d/%d rail clearance samples blocked." % [link.stop,run_m,hits,samples])
    print("Bryant Park rail clearance: %d failures." % failures)
    quit(failures)
