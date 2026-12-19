extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const PORT_AUTHORITY := "row-k8xr_b4ma.69y6"
const FIFTH_AVENUE := "row-mgz3.dqab_twyt"
const REFERENCE_LIFT := "row-x3iq~d3qq-wk9j"

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if ok: return
    failures += 1
    printerr("FAIL ",label)


func run() -> void:
    root.size = Vector2i(1280,720)
    var city := Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city._publish_street_entrances()
    var map = city.borough_map
    map.open_overview()
    var initial: Vector3 = city.body.global_position
    await city._request_exit_fast_travel("not-an-official-exit")
    expect(map.opened and initial==city.body.global_position,"unknown ID leaves map, player and location intact")
    await city._request_exit_fast_travel(REFERENCE_LIFT)
    expect(map.opened and initial==city.body.global_position,"reference-only Bryant Park lift cannot move player")
    for id: String in [PORT_AUTHORITY,FIFTH_AVENUE]:
        map.open_overview()
        var before: Vector3 = city.body.global_position
        var rows: Array = map._surface.entrances.filter(func(dot): return dot.row.id==id)
        expect(rows.size()==1,id+" is a selectable built exit")
        if rows.size()!=1: continue
        map._map_entrance_picked(rows[0])
        expect(city.body.global_position==before and map.opened,id+" single selection is only a waypoint")
        expect(map._entrance_travel_button.visible and not map._entrance_travel_button.disabled,
            id+" offers its own explicit action")
        map._entrance_travel_button.pressed.emit()
        var i := 0
        while map.opened and i<180:
            i += 1
            await physics_frame
        var after: Vector3 = city.body.global_position
        expect(not map.opened and after!=before and city.street_active and city.camera.current,
            id+" explicit action lands in walkable street view")
        var entry: Dictionary = city._street_records[id]
        expect(city.selector.current_index==city.by_id[entry.stop_id],
            id+" street HUD names the destination, not the previously loaded station")
        var source: Vector3 = city.project(entry.lat,entry.lon)
        var gap := Vector2(after.x-source.x,after.z-source.z).length()
        expect(gap>.25 and gap<12.0,id+" lands just outside the specific marked exit")
        var grade: float = city.terrain.ground_at(after.x,after.z)
        expect(is_finite(grade) and absf(grade-after.y)<.22,id+" landing rests on actual terrain")
        expect(not city.terrain.street_open_at(after),id+" landing is not inside the stair cutout")
        await physics_frame
        var floor := PhysicsRayQueryParameters3D.create(after+Vector3.UP*.18,after-Vector3.UP*.35,
            1,[city.body.get_rid()])
        expect(not root.world_3d.direct_space_state.intersect_ray(floor).is_empty(),
            id+" the real street collision supports the landing")
        print(id," landing offset ",gap," m")
    print("Map exit fast travel: %d checks, %d failures." % [checks,failures])
    quit(failures)
