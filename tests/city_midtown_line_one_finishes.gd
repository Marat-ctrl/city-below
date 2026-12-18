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
    for spec: Dictionary in [
        {"id":"128","title":"34 St-Penn Station","style":"irt","form":"side","art":"penn_faience_and_floor_grid",
            "marker":"PENNSYLVANIA","batch":"Penn Banded Floor"},
        {"id":"127","title":"Times Sq-42 St","style":"modern","form":"dual","art":"times_square_green_steel_and_faience",
            "marker":"T","batch":"Times Track Warning"},
    ]:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":spec.id,"name":spec.title,"routes":["1","2","3"]},
            {"form":spec.form,"style":spec.style,"tracks":4,"environment":"tunnel","connector_open":true,"city_walk":true})
        await physics_frame
        await physics_frame
        verify(station,spec)
        station.free()
    print("Midtown Line 1 finishes: %d checks, %d failures." % [checked,failed])
    quit(failed)


func verify(station: Node3D,spec: Dictionary) -> void:
    var kit := station.get_node("PublicStation")
    expect(station.get_meta("station_art","")==spec.art,"distinct art for "+spec.title)
    expect(station.get_meta("station_form","")==spec.form,"existing playable shell unchanged")
    var ceramic := 0
    var names := 0
    var columns := 0
    var instances := 0
    var t_positions: Array[float] = []
    var penn_letters: Array[Vector3] = []
    var penn_names: Array[Vector3] = []
    for label: Label3D in kit.find_children("*","Label3D",false,false):
        if label.name.begins_with("MidtownFaience") and label.text=="P": penn_letters.append(label.position)
        if label.name.begins_with("MidtownFaience") and label.text=="PENNSYLVANIA": penn_names.append(label.position)
        if label.name.begins_with("MidtownFaience") and label.text==spec.marker:
            ceramic += 1
            if label.position.x<0: t_positions.append(label.position.z)
        if label.get_meta("station_text","")==spec.title:
            names += 1
        if label.name.begins_with("MidtownColumnFace"):
            columns += 1
    for batch: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
        if str(batch.name).ends_with(spec.batch):
            instances += batch.multimesh.instance_count
            expect(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,spec.title+" finishes do not cast extra shadows")
    expect(ceramic>=10,spec.title+" heritage motifs on both sides")
    expect(names>=8,spec.title+" current overhead station name preserved")
    expect(columns>=12,spec.title+" has attached column signs")
    expect(instances>=2,spec.title+" platform floor grid or trackside stripe rendered")
    if spec.id=="128":
        for letter in penn_letters:
            for name in penn_names:
                if signf(letter.x)==signf(name.x):
                    expect(absf(letter.z-name.z)>=2.33,"Penn mosaic names and small plaques do not overlap")
    if spec.id=="127":
        t_positions.sort()
        for i in range(1,t_positions.size()):
            expect(is_equal_approx(t_positions[i]-t_positions[i-1],4.572),"Times Square T every third five-foot panel")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.title+" unchanged light budget")
    var world := root.world_3d.direct_space_state
    for side: float in [-1,1]:
        for z: float in [-71,-57,-19,8,32,71]:
            for point in [Vector3(side*4.20,Kit.PLATFORM_Y,z),Vector3(side*Kit.TRACK_X,Kit.TRACK_SLAB_TOP,z)]:
                var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,point-Vector3.UP*.23,1)
                var hit := world.intersect_ray(ray)
                expect(not hit.is_empty() and absf(hit.position.y-point.y)<.04,spec.title+" unchanged floor collisions")
