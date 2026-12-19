extends SceneTree

const Painter := preload("res://scripts/manhattan/network_train_visuals.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func sample(id: String, origin: Vector3, cars: int, station := "") -> Dictionary:
    return {"id":id,"route":"A","position":origin,"basis":Basis.IDENTITY,"cars":cars,
        "direction":1,"dwell":not station.is_empty(),"station_id":station,
        "speed":0.0,"boards":true,"departs_in":8.0,"dwell_elapsed":4.0}


func run() -> void:
    var fleet := Painter.new()
    root.add_child(fleet)
    var rows: Array[Dictionary] = []
    for i in 6:
        rows.append(sample("background_%d" % i,Vector3(26.0 + i * 3.8,0,0),4))
    var tail_z := -9 * Painter.CAR_PITCH
    var train := sample("tail",Vector3(1.0,0,tail_z),10,"platform")
    rows.push_back(train)
    var side := func(_train: Dictionary,_pose: Transform3D) -> int: return 1
    var centre_door := func(_train: Dictionary,_pose: Transform3D,_side: int) -> Array[float]: return [0.0]
    var view := Vector3(3.0,1.1,0.0)
    fleet.update_trains(rows,view,Callable(),Vector3.INF,"platform",side,0.0,centre_door)
    expect(fleet.visible_consist_ids().has("tail"),"near tail beats six closer head coordinates")
    expect(fleet.can_display_detailed("tail",9),"near tail gets the original source model")
    expect(not fleet.can_display_detailed("tail",0),"its distant lead remains a proxy")
    var ready := fleet.boardable_cars()
    expect(ready.any(func(car: Dictionary) -> bool: return car.id == "tail" and car.car_index == 9),
        "a late promotion preserves open-door state")
    var choice := ready.filter(func(car: Dictionary) -> bool: return car.id == "tail" and car.car_index == 9)
    expect(not choice.is_empty() and choice[0].slots == [0.0],"only door with a proven landing is available")
    var floor_y := 1.11125
    var doorway_start := Vector3(2.90,floor_y,0)
    var doorway_end := Vector3(2.39,floor_y,0)
    expect(not fleet.blocks_walking_step(doorway_start,doorway_end),"permitted middle door is passable")
    expect(fleet.blocks_walking_step(doorway_start+Vector3.BACK*4.8006,doorway_end+Vector3.BACK*4.8006),
        "neighbor door without landing remains blocked")
    var assembly := Painter.SOURCE.instantiate()
    var model := assembly.get_node("CarA")
    var detailed: Node3D = fleet._detailed["tail/9"].node
    for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
        var same_part := detailed.model.get_node(model.get_path_to(part)) as MeshInstance3D
        expect(same_part.mesh == part.mesh,"same original asset surface: " + String(part.name))
    var reference := model.get_node("A_Body") as MeshInstance3D
    var original := reference.mesh.surface_get_material(0) as ShaderMaterial
    var skin := detailed.body.get_surface_override_material(0) as ShaderMaterial
    expect(skin.get_shader_parameter("albedo_atlas") == original.get_shader_parameter("albedo_atlas"),
        "original atlas reused at full resolution")
    expect(detailed._saloon_lit and detailed._saloon_lights.size() == 5,
        "near interior has the original fluorescent fill")
    for lamp: OmniLight3D in detailed._saloon_lights:
        expect(not lamp.shadow_enabled and lamp.light_cull_mask == 2,
            "interior fill does not cast station shadows")
    assembly.free()

    rows.clear()
    fleet.clear()
    for i in 6:
        rows.append(sample("crowd_%d" % i,Vector3(i*3.8-9.5,0,-7.3),4))
    fleet.update_trains(rows,Vector3(0,1.1,0))
    expect(int(fleet.get_meta("detailed_cars")) > Painter.DETAIL_CARS,
        "normal LOD budget cannot take away a near full-resolution model")
    expect(int(fleet.get_meta("detailed_cars")) <= 18,"clustered platform remains a bounded draw")
    for row in rows:
        expect(fleet.can_display_detailed(row.id,0) and fleet.can_display_detailed(row.id,1),
            "both near passenger cars keep original geometry: " + String(row.id))
    var lit_count := 0
    for record: Dictionary in fleet._detailed.values():
        if record.node._saloon_lit: lit_count += 1
    expect(lit_count == 3,"shadowless fill capped at three nearby cars")
    fleet.pin_passenger("crowd_0",1)
    fleet.update_trains(rows,Vector3(0,1.1,700))
    expect(fleet.can_display_detailed("crowd_0",1),"occupied car does not lose its interior")
    expect(int(fleet.get_meta("detailed_cars")) == 1,"far crowd still uses efficient LODs")
    fleet.free()
    print("Close fleet detail: %d checks, %d failures." % [checks,failures])
    quit(failures)
