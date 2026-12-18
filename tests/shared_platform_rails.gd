extends SceneTree

const SCENE := preload("res://scenes/city_preview.tscn")
const TARGETS := {
    "A14":["B"], "A15":["B","D"], "A24":["B","D"], "D14":["B","D"],
    "F11":["F","FX"], "F12":["F","FX"], "M18":["J","Z"],"B08":["Q"],"D26":["FS"],
}
const MIN_CLEARANCE := -.13
const MAX_GAP := .27
const MAX_HEIGHT_STEP := .14
const MAX_TRACK_DRIFT := .23

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func run() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    expect(scene.track_ready,"3D rail mesh was built before a rider can enter")
    for station_id: String in TARGETS:
        var index: int = scene.by_id[station_id]
        var station: Dictionary = scene.stops[index]
        var frame: Transform3D = scene.placements[index]
        var finish: Dictionary = scene._finish(station)
        var island: bool = finish.form == "island" and station.environment == "tunnel"
        var edge := 2.32 if island else 3.335
        var half := .5*clampf(float(finish.get("platform_m",182)),145,187)
        for route: String in TARGETS[station_id]:
            for direction: int in [-1,1]:
                var arrivals: Array = scene.traffic.next_arrivals(station_id,1,[route],direction)
                var label := "%s %s %+d" % [station_id,route,direction]
                expect(not arrivals.is_empty(),"scheduled public stop "+label)
                if arrivals.is_empty(): continue
                var arrival: Dictionary = arrivals[0]
                scene.traffic.advance(float(arrival.seconds)+.005)
                var state: Dictionary = scene.traffic.ride_state(arrival.id)
                expect(state.physical and state.dwell and state.station_id == station_id,"public dwell "+label)
                var safe := 0
                for car: int in scene.traffic.CAR_COUNT:
                    var pose: Transform3D = scene.traffic.ride_state(arrival.id,car).pose
                    if not has_door(frame,pose,edge,half,island): continue
                    if not has_rail(scene,pose.origin): continue
                    safe += 1
                expect(safe > 0,"at least one passenger car has a clear door and visible track "+label)
    print("Shared platform rails: %d checks, %d failures." % [checks,failures])
    scene.queue_free()
    await process_frame
    quit(failures)


func has_door(frame: Transform3D, pose: Transform3D, edge: float, half: float, island: bool) -> bool:
    var car := frame.affine_inverse()*pose
    var track_side := signf(car.origin.x)
    var toward_platform := -track_side if island else track_side
    var local_side := 1.0 if car.basis.x.x*toward_platform >= 0.0 else -1.0
    if absf(car.basis.x.x)<.96: return false
    for bay: float in [-4.8006,0.0,4.8006]:
        var sill := car*Vector3(local_side*1.31,1.11125,bay)
        var gap := (sill.x-track_side*edge)*toward_platform
        if gap >= MIN_CLEARANCE and gap <= MAX_GAP and absf(sill.y-1.0922)<MAX_HEIGHT_STEP                 and absf(sill.z)<half-.4:
            return true
    return false


func has_rail(scene: Node3D, centre: Vector3) -> bool:
    var builder = scene.track_mesh
    var tile := Vector2i(floori(centre.x/builder.MESH_CELL),floori(centre.z/builder.MESH_CELL))
    for x in range(-1,2):
        for z in range(-1,2):
            for span in builder._render_grid.get(tile+Vector2i(x,z),[]):
                if centre.distance_squared_to(span.begin)>26.0: continue
                var offset_a: float = scene._local_spacing(span.begin,span.family)
                var offset_b: float = scene._local_spacing(span.end,span.family)
                for side: int in [-1,1]:
                    var a: Vector3 = span.begin+span.right_begin*offset_a*side
                    var b: Vector3 = span.end+span.right_end*offset_b*side
                    if centre.distance_to(Geometry3D.get_closest_point_to_segment(centre,a,b))<MAX_TRACK_DRIFT:
                        return true
    return false
