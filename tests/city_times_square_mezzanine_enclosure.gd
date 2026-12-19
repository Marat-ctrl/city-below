extends SceneTree

const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const STOPS := {
    "R16": {"routes":["N","Q","R","W"], "width":Vector2(2.05,11.38), "stagger":0.0,
        "hall_z":-18.0, "stair_x":6.715},
    "A27": {"routes":["A","C","E"], "width":Vector2(2.16,12.55), "stagger":76.0,
        "hall_z":0.0, "stair_x":7.355},
}
const TOP_STEP := 4.77
const BOTTOM_STEP := 1.0922

# Record the real mesh transforms as they are batched. The headless renderer does
# not retain MultiMesh instance transforms for visual ray checks.
class StationProbe extends StationKit:
    const UNIT_BOX := AABB(Vector3(-.5,-.5,-.5),Vector3.ONE)
    var shell_boxes: Array[Transform3D] = []

    func _instance(kind: String, at: Vector3, basis: Basis, tint: Color, detail := false) -> void:
        if kind in ["structure","tile"]:
            shell_boxes.append(Transform3D(basis,at).affine_inverse())
        super._instance(kind,at,basis,tint,detail)

    func shell_intersects(from: Vector3, to: Vector3) -> bool:
        for inverse in shell_boxes:
            if UNIT_BOX.intersects_segment(inverse*from,inverse*to)!=null:
                return true
        return false

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",note)


func run() -> void:
    for id: String in STOPS:
        await verify_station(id,STOPS[id])
    print("Times Square raised stair enclosures: %d checks, %d failures." % [checks,failures])
    quit(failures)


func verify_station(id: String, spec: Dictionary) -> void:
    var station := StationProbe.new()
    root.add_child(station)
    station.build({"id":id,"name":"42 St","routes":spec.routes},
        {"form":"dual","four_track_widths":spec.width,"platform_stagger_m":spec.stagger})
    await physics_frame
    await physics_frame
    var world := root.world_3d.direct_space_state
    var z: float = spec.hall_z
    for side: float in [-1,1]:
        var title := "%s stair %+.0f " % [id,side]
        var x: float = side*spec.stair_x
        var track_bay := Vector3(x-side*1.52,3.54,z+4.10)
        expect(station.shell_intersects(track_bay,track_bay+Vector3.UP*.94),
            title+"adjacent low soffit remains over the track room")
        var cap_ray := Vector3(x,6.20,z+4.58)
        expect(station.shell_intersects(cap_ray,cap_ray+Vector3.UP*1.28),
            title+"stair volume joins the upper soffit")
        var eye := Vector3(x,TOP_STEP+1.62,z+.10)
        expect(station.shell_intersects(eye,eye+Vector3.BACK*16.0),
            title+"upper sight line ends at an interior surface rather than the sky")
        expect(station.shell_intersects(cap_ray,cap_ray+Vector3.RIGHT*24.0)
            and station.shell_intersects(cap_ray,cap_ray+Vector3.LEFT*24.0),
            title+"both lateral sight lines at the upper opening are enclosed")
        expect(station.shell_intersects(eye,eye+Vector3(side*12.0,1.8,17.0))
            and station.shell_intersects(eye,eye+Vector3(-side*13.0,-.8,18.0)),
            title+"diagonal views over the stair opening stay in the station shell")
        var render_clear := true
        var walk_clear := true
        for run_z: float in [1.50,3.40,5.63,7.88,9.78]:
            var y := lerpf(TOP_STEP,BOTTOM_STEP,(run_z-1.21)/9.0)
            for offset: float in [-.54,0.0,.54]:
                var foot := Vector3(x+offset,y,z+run_z)
                render_clear = render_clear and not station.shell_intersects(foot+Vector3.UP*.25,foot+Vector3.UP*2.28)
                var step_lip := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.16,foot-Vector3.UP*.18,1)
                var headroom := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.25,foot+Vector3.UP*1.89,1)
                walk_clear = walk_clear and not world.intersect_ray(step_lip).is_empty() and world.intersect_ray(headroom).is_empty()
        expect(render_clear,title+"at least 2.28 m remains below visual ceiling pieces across the walk lane")
        expect(walk_clear,title+"unchanged walkable floor and player clearance")
        var above_track := PhysicsRayQueryParameters3D.create(track_bay,track_bay+Vector3.UP*.94,1)
        var above_stair := PhysicsRayQueryParameters3D.create(cap_ray,cap_ray+Vector3.UP*1.28,1)
        expect(world.intersect_ray(above_track).is_empty() and world.intersect_ray(above_stair).is_empty(),
            title+"enclosure is visual only, not a track or player collider")
    station.queue_free()
    await process_frame
