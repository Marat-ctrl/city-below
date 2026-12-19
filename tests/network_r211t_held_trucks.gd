extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const Visuals := preload("res://scripts/manhattan/network_train_visuals.gd")

var checked := 0
var failed := 0


func _initialize() -> void: _run.call_deferred()


func _check(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failed += 1
        print("FAIL ",label)


func _head(service: RefCounted, run, at: float, direction: int, side: float) -> Dictionary:
    return {"run":run,"distance":at,"direction":direction,"track_side":side,
        "station_id":"G22","destination_id":"G22","call_kind":"terminal_arrival",
        "dwell":true,"turnaround":false,"departs_in":4.0,"dwell_elapsed":2.0,
        "speed":0.0,"pose":service._pose(run.corridor,at,direction,side)}


func _run() -> void:
    var traffic := Service.new()
    var road := Service.Corridor.new()
    road.route = "G"
    road.index = 0
    road.color = "6cbe45"
    road.traffic_source = "manhattan_3d"
    road.set_stock("R211T")
    road.points = PackedVector3Array([Vector3.ZERO,Vector3(0,0,1000)])
    road.metres = PackedFloat64Array([0.0,1000.0])
    road.track_rights = PackedVector3Array([Vector3.LEFT,Vector3.LEFT])
    road.track_widths = PackedFloat32Array([3.81,3.81])
    var run := Service.Run.new()
    run.id = "G:held-qa"
    run.corridor = road
    traffic._stale = false
    for direction: int in [-1,1]:
        traffic._spotted[run.id] = _head(traffic,run,420.0,direction,1.0)
        var waiting := traffic.ride_row(run.id)
        var held := traffic.held_ride_row(run.id)
        _check(not waiting.has("holds_running_gear") and bool(held.holds_running_gear),
            "only the held row captures bogies")
        for index: int in road.car_count:
            var offset := road.car_pitch*index
            var front := traffic.bogie_pose_at(run.id,offset-road.half_truck_span)
            var rear := traffic.bogie_pose_at(run.id,offset+road.half_truck_span)
            var pair := Visuals.held_truck_poses(held,index)
            _check(pair.size()==2 and pair[0].is_equal_approx(front) and pair[1].is_equal_approx(rear),
                "held bogies agree with the selected rail and original travel order")
            _check(pair.size()==2 and held.car_samples[index].position.is_equal_approx((front.origin+rear.origin)*.5),
                "the held body and its two bogies share the same frozen track")
            var sample: Dictionary = held.car_samples[index]
            var physical := index if direction>0 else road.car_count-1-index
            _check(int(sample.car_index)==physical and int(sample.model_facing)==(-direction if physical==4 else direction)
                and (front.origin-rear.origin).dot(sample.forward)>0.0,
                "the captured pair uses forward travel orientation without changing physical car identity")
        var frozen := Visuals.held_truck_poses(held,0)
        traffic._spotted[run.id] = _head(traffic,run,420.75,direction,.4)
        if frozen.size()==2:
            var live := traffic.bogie_pose_at(run.id,-road.half_truck_span)
            var room := live.origin.distance_to(held.car_samples[0].position)
            _check(live.origin.distance_to(frozen[0].origin)>1.0
                and room>road.half_truck_span*.55 and room<road.half_truck_span+2.4,
                "a synthetic mid-slide moves the old sampler inside follow_track range")
            traffic._spotted[run.id] = _head(traffic,run,420.75,-direction,-1.0)
            _check(frozen==Visuals.held_truck_poses(held,0),
                "held gear is unchanged when the live run reverses and changes road")
            waiting.car_samples[0]["held_front_truck"] = frozen[0]
            waiting.car_samples[0]["held_rear_truck"] = frozen[1]
        _check(Visuals.held_truck_poses(waiting,0).is_empty()
            and Visuals.held_truck_poses(held,-1).is_empty()
            and Visuals.held_truck_poses(held,road.car_count).is_empty(),
            "uncaptured and invalid pairs don't read live gear")
        held.car_samples[0].erase("held_front_truck")
        _check(Visuals.held_truck_poses(held,0).is_empty(),
            "a missing half fails closed to local trucks")
    road.set_stock("R142")
    traffic._spotted[run.id] = _head(traffic,run,420.0,1,1.0)
    var r142 := traffic.held_ride_row(run.id)
    _check(String(r142.model_id)=="R142" and not r142.has("holds_running_gear")
        and Visuals.held_truck_poses(r142,0).is_empty(),"R142 follows its existing sampler unchanged")
    print("R211T held running gear: ",checked-failed,"/",checked)
    quit(failed)
