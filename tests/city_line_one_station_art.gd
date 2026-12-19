extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)

func run() -> void:
    var specs := [
        {"id":"138","name":"WTC Cortlandt","routes":["1"],"style":"modern","form":"side",
         "surfaces":["Wtc_marble","Wtc_ceiling","Wtc_soffit"],"visual":"cortlandt_marble_and_steel"},
        {"id":"137","name":"Chambers St","routes":["1","2","3"],"style":"irt","form":"dual",
         "surfaces":["Chambers_frieze","Chambers_pipe","Chambers_faience"],"visual":"chambers_steel_and_faience"},
    ]
    for spec: Dictionary in specs:
        var station := Kit.new()
        root.add_child(station)
        station.build(spec,{"form":spec.form,"style":spec.style,"tracks":4 if spec.id=="137" else 2,
            "connector_open":true,"city_walk":true,"environment":"tunnel"})
        await physics_frame
        await physics_frame
        check_station(station,spec)
        station.free()
    var station := Kit.new()
    root.add_child(station)
    station.build({"id":"control","name":"Neighboring Station","routes":["1"]})
    expect(not station.has_meta("station_art"),"neighboring stations do not inherit custom finishes")
    station.free()
    print("Line 1 station finishes: %d checks, %d failures." % [checks,failures])
    quit(failures)

func check_station(station: Node3D,spec: Dictionary) -> void:
    expect(station.get_meta("station_art","")==spec.visual,spec.name+" has its own station finish")
    expect(station.get_meta("station_form","")==spec.form,spec.name+" unchanged platform form")
    var batches := 0
    var kit := station.get_node("PublicStation")
    for kind: String in spec.surfaces:
        var count := 0
        for mesh: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
            if String(mesh.name).to_snake_case().ends_with(kind.to_lower()):
                count += mesh.multimesh.instance_count
                batches += 1
                expect(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
                    spec.name+" decorative surfaces do not add shadow passes")
        expect(count>1,spec.name+" draws "+kind)
    expect(batches<=22,spec.name+" keeps its new surfaces batched")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.name+" unchanged realtime light budget")
    var space := root.world_3d.direct_space_state
    for side: float in [-1,1]:
        for z: float in [-72,-46,-22,14,48,72]:
            var floor := Vector3(side*4.12,Kit.PLATFORM_Y,z)
            var deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(floor+Vector3.UP*.15,
                floor-Vector3.UP*.27,1))
            expect(not deck.is_empty() and absf(deck.position.y-floor.y)<.04,spec.name+" retains both physical decks")
            var lane := Vector3(side*Kit.TRACK_X,Kit.TRACK_SLAB_TOP,z)
            var bed := space.intersect_ray(PhysicsRayQueryParameters3D.create(lane+Vector3.UP*.15,
                lane-Vector3.UP*.24,1))
            expect(not bed.is_empty() and absf(bed.position.y-lane.y)<.04,spec.name+" retains physical track trench")
