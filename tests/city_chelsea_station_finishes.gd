extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Art := preload("res://scripts/manhattan/chelsea_station_art.gd")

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
        {"id":"132","title":"14 St","form":"dual","routes":["1","2","3"],"art":"fourteenth_trackside_faience",
         "detail":"fourteenth_column_plate","marker":"14"},
        {"id":"131","title":"18 St","form":"side","routes":["1","2"],"art":"eighteenth_two_tile_eras",
         "detail":"eighteenth_extension_band","marker":"18TH STREET"},
    ]:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":spec.id,"name":spec.title,"routes":spec.routes},
            {"form":spec.form,"style":"irt","tracks":4,"environment":"tunnel","connector_open":true,"city_walk":true})
        await physics_frame
        await physics_frame
        verify(station,spec)
        station.free()
    print("Chelsea Line 1 finishes: %d checks, %d failures." % [checked,failed])
    quit(failed)

func verify(station: Node3D,spec: Dictionary) -> void:
    var kit := station.get_node("PublicStation")
    expect(station.get_meta("station_art","")==spec.art,"distinct art for "+spec.title)
    expect(station.get_meta("station_form","")==spec.form,"unchanged form for "+spec.title)
    var historic := 0
    var live := 0
    for label: Label3D in kit.find_children("*","Label3D",false,false):
        if label.name.begins_with("ChelseaCeramic") and label.text==spec.marker:
            historic += 1
        if label.get_meta("station_text","")==spec.title:
            live += 1
    expect(historic>=4,spec.title+" retains historic numerals / name tablets")
    expect(live>=4,spec.title+" retains current platform signs")
    var batches := 0
    for batch: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
        if not str(batch.name).to_snake_case().ends_with(spec.detail): continue
        batches += batch.multimesh.instance_count
        expect(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,spec.title+" details cast no extra shadows")
    if spec.id=="131":
        var south := Art.eighteenth_zones(Vector2(-16.74,83),166.0,true)
        var reverse := Art.eighteenth_zones(Vector2(-83,16.74),166.0,false)
        var other := Art.eighteenth_zones(Vector2(-83,-19.26),166.0,true)
        expect(south[1].x>34.0 and south[1].y==83.0,"the later tilework belongs on the south extension")
        expect(reverse[1].y< -34.0 and reverse[1].x==-83.0,"the extension stays south if the station is reversed")
        expect(other[1].x==other[1].y,"no extension is drawn on the isolated north wall")
    expect(batches>=2,spec.title+" has its station-specific details")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.title+" unchanged light budget")
    var world := root.world_3d.direct_space_state
    for side: float in [-1,1]:
        for z: float in [-71,-57,-19,8,32,71]:
            for point in [Vector3(side*4.20,Kit.PLATFORM_Y,z),Vector3(side*Kit.TRACK_X,Kit.TRACK_SLAB_TOP,z)]:
                var hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,
                    point-Vector3.UP*.23,1))
                expect(not hit.is_empty() and absf(hit.position.y-point.y)<.04,spec.title+" still has platform / rail slab collision")
