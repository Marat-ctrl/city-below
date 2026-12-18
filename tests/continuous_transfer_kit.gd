extends SceneTree

const Transfer := preload("res://scripts/manhattan/transfer_kit.gd")
const FIRST := Vector3(14.38,-3.7378,-18)
const LAST := Vector3(91.62,-2.3378,8)

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func run() -> void:
    var passage = Transfer.new()
    root.add_child(passage)
    expect(passage.has_method("plan_continuous"),"public corridor can be fitted without an isolated scene")
    if failures > 0:
        quit(failures)
        return
    var first := Transform3D(Basis.IDENTITY,Vector3(0,-6,0))
    var last := Transform3D(Basis(Vector3.UP,PI),Vector3(106,-4.6,-10))
    var bounds: Array = [{"frame":first,"half_length":83.0},{"frame":last,"half_length":83.0}]
    var path: PackedVector3Array = passage.plan_continuous(FIRST,LAST,Vector3.RIGHT,Vector3.LEFT,bounds)
    expect(path.size()>=4 and path[0].is_equal_approx(FIRST) and path[-1].is_equal_approx(LAST),
        "route endpoints retain exact world space landings")
    if path.size() < 4:
        quit(failures)
        return
    var reverse: PackedVector3Array = passage.plan_continuous(LAST,FIRST,Vector3.LEFT,Vector3.RIGHT,bounds)
    reverse.reverse()
    expect(reverse == path,"the reverse connection uses the same real corridor, not a second mirrored route")
    var rail_volume := {"frame":Transform3D(Basis.IDENTITY,Vector3(52,-5,-5)),"half_length":9.,
        "half_width":5.0,"bottom":-1.0,"top":6.0}
    var detour: PackedVector3Array = passage.plan_continuous(FIRST,LAST,Vector3.RIGHT,Vector3.LEFT,bounds+[rail_volume])
    expect(detour.size()>path.size(),"the shortest blocked connector is routed around a real keep-out volume")
    var impossible: Array = bounds+[
        {"frame":Transform3D(Basis.IDENTITY,FIRST+Vector3.RIGHT*2),"half_length":12.,"half_width":.6,"bottom":-2.0,"top":5.0}]
    expect(passage.plan_continuous(FIRST,LAST,Vector3.RIGHT,Vector3.LEFT,impossible).is_empty(),
        "no connection can be promised when its physical mouth is obstructed")
    var blocked := func(point: Vector3) -> bool: return point.x >= 40 and point.x <= 44
    expect(passage.plan_continuous(FIRST,LAST,Vector3.RIGHT,Vector3.LEFT,bounds,{},"","",blocked).is_empty(),
        "a crossing through modeled rail volume is rejected, not hidden")
    passage.build(FIRST,LAST,"Fixture","schematic",Vector3.ZERO,Vector3.ZERO,{"continuous_route":path})
    var route: PackedVector3Array = passage.walk_points()
    expect(passage.get_meta("continuous_world",false) and route[0].is_equal_approx(FIRST)
        and route[-1].is_equal_approx(LAST),"mesh follows the exact world-space plan through both physical doors")
    expect((route[1]-route[0]).normalized().dot(Vector3.RIGHT) > .999
        and (route[-1]-route[-2]).normalized().dot(Vector3.RIGHT)> .999,
        "both approaches are level and aligned with existing station mouths")
    await physics_frame
    await physics_frame
    for at: Vector3 in [route[0],route[route.size()/2],route[-1]]:
        var hit := root.world_3d.direct_space_state.intersect_ray(
            PhysicsRayQueryParameters3D.create(at+Vector3.UP*.38,at-Vector3.UP*.25,1))
        expect(not hit.is_empty() and absf(float(hit.position.y)-at.y) < .07,
            "a physical floor meets the walking anchor "+str(at))
    print("Continuous transfer kit: %d checks, %d failures." % [checks,failures])
    quit(failures)
