extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")

var checked := 0
var failed := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checked += 1
    if not ok:
        failed += 1
        print("FAIL ",label)


func run() -> void:
    var specs := [
        {"id":"126","title":"50 St","style":"modern","art":"fiftieth_blue_ceramic_and_iron",
            "tablet":"50TH ST","fixture":"Fiftieth Blue Trim"},
        {"id":"125","title":"59 St-Columbus Circle","style":"irt","art":"columbus_roman_brick_and_ships",
            "tablet":"COLUMBUS CIRCLE","fixture":"Columbus Caravel"},
    ]
    for spec: Dictionary in specs:
        var station := _build(spec,spec.id)
        await physics_frame
        await physics_frame
        verify(station,spec)
        var new_shapes := _collision_shapes(station)
        station.free()
        var baseline := _build(spec,"nondeco-control")
        await physics_frame
        expect(new_shapes == _collision_shapes(baseline),spec.title+" exact station collision positions and extents unchanged")
        baseline.free()
    print("Original IRT station finishes: %d checks, %d failures." % [checked,failed])
    quit(failed)


func _build(spec: Dictionary,id: String) -> Node3D:
    var kit := Kit.new()
    root.add_child(kit)
    kit.build({"id":id,"name":spec.title,"routes":["1","2"]},
        {"form":"side","style":spec.style,"tracks":4,"environment":"tunnel","connector_open":true,"city_walk":true})
    return kit


func _collision_shapes(kit: Node3D) -> Dictionary:
    var shapes: Dictionary = {}
    for shape: CollisionShape3D in kit.find_children("*","CollisionShape3D",false,false):
        var key := str(shape.transform)+":"+str((shape.shape as BoxShape3D).size)
        shapes[key] = int(shapes.get(key,0))+1
    return shapes


func verify(station: Node3D,spec: Dictionary) -> void:
    var kit := station.get_node("PublicStation")
    expect(station.get_meta("station_art","")==spec.art,"distinct art for "+spec.title)
    expect(station.get_meta("station_form","")=="side",spec.title+" remains a side-platform station")
    var historic := 0
    var names := 0
    var collars := 0
    var attachments := 0
    var fixture := 0
    for label: Label3D in kit.find_children("*","Label3D",false,false):
        if label.get_meta("ceramic_title","")==spec.tablet:
            historic += 1
        if label.get_meta("station_text","")==spec.title:
            names += 1
        if label.name.begins_with("EarlyIrtColumnName"):
            attachments += 1
    for batch: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
        if str(batch.name).ends_with(spec.fixture):
            fixture += batch.multimesh.instance_count
            expect(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,spec.title+" enamel decor has no shadows")
        if str(batch.name).ends_with("Early Irt Iron"):
            collars += batch.multimesh.instance_count
            expect(batch.multimesh.mesh is CylinderMesh,spec.title+" has round early IRT column geometry")
    expect(historic>=4,spec.title+" has readable period tablets")
    expect(names>=8,spec.title+" retains current platform boards")
    expect(attachments>=14,spec.title+" has identity plates attached to columns")
    expect(collars>=32,spec.title+" renders iron columns and rings")
    expect(fixture>=12,spec.title+" renders distinctive station trim")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.title+" unchanged light budget")
