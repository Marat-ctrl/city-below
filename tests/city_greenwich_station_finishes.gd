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
        {"id":"134","official":"Houston St","historic":"HOUSTON ST.","art":"houston_h_tiles",
         "detail":"houston_column_plate","style":"irt"},
        {"id":"133","official":"Christopher St-Stonewall","historic":"CHRISTOPHER ST.\nSHERIDAN SQ.",
         "art":"stonewall_heritage_tiles","detail":"stonewall_newgate_relief","style":"irt"},
    ]
    for spec: Dictionary in specs:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":spec.id,"name":spec.official,"routes":["1","2"]},
            {"form":"side","style":spec.style,"tracks":4,"environment":"tunnel","connector_open":true,"city_walk":true})
        await physics_frame
        await physics_frame
        verify(station,spec)
        station.free()
    var network: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_network.json"))
    var current := false
    for station: Dictionary in network.stations:
        if station.id == "133":
            current = station.name == "Christopher St-Stonewall"
    expect(current,"map retains current MTA Stonewall name")
    print("Greenwich Line 1 finishes: %d checks, %d failures." % [checked,failed])
    quit(failed)

func verify(station: Node3D,spec: Dictionary) -> void:
    var kit := station.get_node("PublicStation")
    expect(station.get_meta("station_art","")==spec.art,"distinct art for "+spec.official)
    var legacy := 0
    var current := 0
    for label: Label3D in kit.find_children("*","Label3D",false,false):
        if label.name.begins_with("VillageCeramic") and label.text==spec.historic: legacy += 1
        if label.get_meta("station_text","")==spec.official: current += 1
    expect(legacy>=4,spec.official+" retains both heritage tablet rows")
    expect(current>=4,spec.official+" recognized on current wayfinding")
    var relief := 0
    var strips := 0
    for batch: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
        var name := str(batch.name).to_snake_case()
        if name.ends_with(spec.detail):
            relief += batch.multimesh.instance_count
            expect(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,spec.official+" no new shadow draw")
        if not name.ends_with("varick_frieze"): continue
        strips += batch.multimesh.instance_count
        for i in batch.multimesh.instance_count:
            var piece := batch.multimesh.get_instance_transform(i)
            if piece.origin.x<0: continue
            expect(absf(piece.origin.z-Kit.passage_z(spec.id))>piece.basis.z.length()*.5+1.20,
                spec.official+" frieze is cut at the existing public mouth")
    expect(strips>=3,spec.official+" frieze mounted to both walls")
    expect(relief>=8,spec.official+" documented small details batched")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.official+" unchanged light budget")
    var space := root.world_3d.direct_space_state
    for side: float in [-1,1]:
        for z: float in [-65,-47,-18,8,36,65]:
            for point in [Vector3(side*4.29,Kit.PLATFORM_Y,z),Vector3(side*Kit.TRACK_X,Kit.TRACK_SLAB_TOP,z)]:
                var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,
                    point-Vector3.UP*.18,1))
                expect(not hit.is_empty() and absf(hit.position.y-point.y)<.04,spec.official+" platform / rail slab unchanged")
