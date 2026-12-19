extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Art := preload("res://scripts/manhattan/times_square_station_art.gd")

var checked := 0
var failed := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, message: String) -> void:
    checked += 1
    if not condition:
        failed += 1
        print("FAIL ",message)


func run() -> void:
    var station := Kit.new()
    root.add_child(station)
    station.build({"id":"725","name":"Times Sq-42 St","routes":["7","7X"]},
        {"form":"island","style":"irt","tracks":2,"environment":"tunnel","through_offset":4.60})
    var art := station.get_node("PublicStation")
    var floor := art.get_node_or_null("Flushing Platform Floor") as MultiMeshInstance3D
    expect(floor!=null,"Flushing island uses its own floor material")
    if floor:
        expect(floor.multimesh.instance_count==1 and floor.multimesh.mesh is BoxMesh,
            "existing single floor box preserved")
        expect(floor.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"floor adds no shadows")
        var finish := floor.multimesh.mesh.surface_get_material(0) as ShaderMaterial
        expect(finish!=null and finish.shader.resource_path=="res://materials/flushing_platform_floor.gdshader",
            "Flushing floor draws with the dedicated satin tile shader")
        expect(not art.has_node("Times Square Floor"),"no duplicate floor skin")
    for id: String in ["R16","902","A27","D16","724"]:
        expect(Art.floor_kind(id,"floor")==Art.FLOOR,id+" keeps the former material")
    expect(Art.floor_kind("127","floor")=="floor","IRT floor unaffected")
    expect(art.find_children("*","Light3D",false,false).size()==9,"existing lights unchanged")
    station.free()
    print("Flushing platform floor: %d checks, %d failed." % [checked,failed])
    quit(failed)
