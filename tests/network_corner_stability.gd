extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const Rails := preload("res://scripts/manhattan/network_tracks.gd")
const TURN := [
    Vector3(-28,0,0), Vector3(-12,0,0), Vector3(-3.6,0,0), Vector3(-.06,0,0),
    Vector3(0,0,0), Vector3(0,0,.03), Vector3(0,0,3.8), Vector3(0,0,10), Vector3(0,0,26),
]

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",label)
        print_stack()


func run() -> void:
    var service := Service.new()
    var rail := Service.Corridor.new()
    rail.family = "fixture"
    rail.points = PackedVector3Array(TURN)
    service._spacing_at = func(_point: Vector3,_family: String) -> float: return 5.2
    service._mark_distances(rail,Callable())
    var max_step := 0.0
    var max_yaw := 0.0
    var previous := service._pose(rail,20.0,1,1.0)
    var outside_previous := service._pose(rail,20.0,1,-1.0)
    var outside_step := 0.0
    var outside_yaw := 0.0
    for i in range(1,151):
        var offset := 20.0+float(i)*.10
        var pose := service._pose(rail,offset,1,1.0)
        max_step = maxf(max_step,pose.origin.distance_to(previous.origin))
        max_yaw = maxf(max_yaw,rad_to_deg(pose.basis.z.angle_to(previous.basis.z)))
        var outside := service._pose(rail,offset,1,-1.0)
        outside_step = maxf(outside_step,outside.origin.distance_to(outside_previous.origin))
        outside_yaw = maxf(outside_yaw,rad_to_deg(outside.basis.z.angle_to(outside_previous.basis.z)))
        outside_previous = outside
        var reverse := service._pose(rail,offset,-1,1.0)
        if i%20 == 0:
            expect(pose.origin.distance_to(reverse.origin)<.001 and pose.basis.z.dot(reverse.basis.z) < -.999,
                "same rail centre does not jump when train facing reverses")
        previous = pose
    print("Corner sample: ",max_step," m per .10 m, ",max_yaw,"° per frame")

    expect(max_step < .165,"inside track does not whip sideways, measured %.3f m per .10 m" % max_step)
    expect(outside_step < .185 and outside_yaw < 2.8,
        "outer track stays smooth while taking the wider route, %.3f m and %.2f°" % [outside_step,outside_yaw])
    expect(max_yaw < 2.8,"wagon follows a wheelbase-length chord instead of snapping through a corner (%.2f°)" % max_yaw)
    var straight := service._pose(rail,10.0,1,1.0)
    expect(absf(straight.origin.z-5.2)<.01 and straight.basis.z.dot(Vector3.LEFT)>.999,
        "straight station deck alignment keeps an exact authored side offset")
    print("Network corner stability: %d checks, %d failures." % [checks,failures])
    quit(failures)
