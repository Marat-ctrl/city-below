extends SceneTree

const Painter := preload("res://scripts/manhattan/network_train_visuals.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1


func sample(pose: Transform3D, dwell := true) -> Dictionary:
    return {"id":"train", "route":"A", "position":pose.origin, "basis":pose.basis, "cars":1,
        "station_id":"platform" if dwell else "", "dwell":dwell, "speed":0.0 if dwell else 2.0,
        "departs_in":4.0, "boards":true}


func run() -> void:
    var painter := Painter.new()
    root.add_child(painter)
    var pose := Transform3D(Basis(Vector3(0,1,.05).normalized(), .39),Vector3(-8.2,2.1,7.0))
    var row := sample(pose)
    var view := pose*Vector3(2.7,1.1,0.0)
    var select_side := func(_row: Dictionary, _pose: Transform3D) -> int: return 1
    var floor_y := 1.11125
    # A walker approaches the geometrical door along the canonical car frame.
    var outside := pose*Vector3(1.82,floor_y,0.0)
    var inside := pose*Vector3(1.42,floor_y,0.0)
    painter.update_trains([row],view,Callable(),Vector3.INF,"platform",select_side,0.0)
    expect(painter.visible_consist_ids() == ["train"],"rendered stable ID can be retained through departure")
    expect(painter.blocks_walking_step(outside,inside),"closed passenger doors have a solid hull")
    expect(not painter.blocks_walking_step(outside,outside-pose.basis.z*.12),"walking beside a body is not blocked")
    expect(not painter.blocks_walking_step(inside,outside),"clear path away from the hull")
    expect(not painter.blocks_walking_step(outside+pose.basis.y*3.4,inside+pose.basis.y*3.4),
        "a floor above the car isn't blocked by the hull")

    painter.update_trains([row],view,Callable(),Vector3.INF,"platform",select_side,.25)
    expect(painter.blocks_walking_step(outside,inside),"partly open doors remain impassable")
    painter.update_trains([row],view,Callable(),Vector3.INF,"platform",select_side,1.0)
    expect(not painter.blocks_walking_step(outside,inside),"authorised visible open side allows a transition")
    expect(painter.blocks_walking_step(outside,inside,.26,false),
        "a jump cannot cross an opening without transferring to a car")
    expect(painter.blocks_walking_step(pose*Vector3(-1.82,floor_y,0),pose*Vector3(-1.42,floor_y,0)),
        "far side stays solid")
    expect(painter.blocks_walking_step(outside+pose.basis.z*1.35,inside+pose.basis.z*1.35),
        "panel next to the open doors stays solid")
    expect(painter.blocks_walking_step(pose*Vector3(0,floor_y,-8.0),pose*Vector3(0,floor_y,-7.42)),
        "front of cab has a solid hull")

    var state: Dictionary = painter._detailed["train/0"]
    var train: Node3D = state.node
    var shadow := train.get_node("BedContact") as MeshInstance3D
    expect(shadow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
        "contact mark adds no dynamic light or shadow render")
    expect(shadow.position.y < 0 and (shadow.mesh as PlaneMesh).size.x <= 2.5,
        "mark is kept underneath the model within the rail bed")
    row["boards"] = false
    painter.update_trains([row],view,Callable(),Vector3.INF,"platform",select_side,.032)
    expect(painter.blocks_walking_step(outside,inside),
        "exit-only service does not allow walking into the body")
    painter.update_trains([sample(pose,false)],view,Callable(),Vector3.INF,"platform",select_side,.033)
    expect(painter.blocks_walking_step(outside,inside),"moving consist remains solid")
    expect(painter.visible_consist_ids().has("train"),"close-to-departure frame remains drawn")
    painter.reset_after_time_warp()
    expect(painter.visible_consist_ids().is_empty() and not painter.blocks_walking_step(outside,inside),
        "no stale hull or scheduling preference after time skip")
    painter.free()
    print("Network train hull: %d checks, %d failures." % [checks,failures])
    quit(failures)
