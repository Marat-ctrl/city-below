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
    for spec: Dictionary in [
        {"id":"136","name":"Franklin St","tablet":"FRANKLIN ST.","letter":"F","art":"franklin_terrazzo_and_tiles",
         "surfaces":["varick_frieze","varick_glaze","franklin_terrazzo"]},
        {"id":"135","name":"Canal St","tablet":"CANAL ST.","letter":"C","art":"canal_glazed_tile_and_chapel",
         "surfaces":["varick_frieze","varick_glaze","varick_relief"]},
    ]:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":spec.id,"name":spec.name,"routes":["1"]},
            {"form":"side","style":"irt","tracks":4,"environment":"tunnel","connector_open":true,"city_walk":true})
        await physics_frame
        await physics_frame
        verify(station,spec)
        station.free()
    print("Varick Line 1 finishes: %d checks, %d failures." % [checks,failures])
    quit(failures)

func verify(station: Node3D,spec: Dictionary) -> void:
    expect(station.get_meta("station_art","")==spec.art,spec.name+" named finish")
    var kit := station.get_node("PublicStation")
    var count := {}
    for batch: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
        var label := String(batch.name).to_snake_case()
        for kind: String in spec.surfaces:
            if not label.ends_with(kind): continue
            count[kind] = int(count.get(kind,0))+batch.multimesh.instance_count
            expect(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,spec.name+" no extra shadow draw")
        if not label.ends_with("varick_frieze"): continue
        for i in batch.multimesh.instance_count:
            var at := batch.multimesh.get_instance_transform(i)
            if at.origin.x<0: continue
            var half := at.basis.z.length()*.5
            expect(absf(at.origin.z-Kit.passage_z(spec.id))>half+1.20,spec.name+" does not cover the public opening")
    for kind: String in spec.surfaces:
        expect(count.get(kind,0)>1,spec.name+" draws "+kind)
    var tablets := 0
    var letters := 0
    for label: Label3D in kit.find_children("Ceramic*","Label3D",false,false):
        if label.text==spec.tablet: tablets += 1
        if label.text==spec.letter: letters += 1
    expect(tablets>=4,spec.name+" has station name tablets on both platforms")
    expect(letters>=4,spec.name+" has the documented letter tiles")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.name+" untouched light budget")
    var deck := root.world_3d.direct_space_state
    for side: float in [-1,1]:
        for z: float in [-71,-57,-19,8,32,71]:
            var plat := Vector3(side*4.48,Kit.PLATFORM_Y,z)
            var hit := deck.intersect_ray(PhysicsRayQueryParameters3D.create(plat+Vector3.UP*.13,plat-Vector3.UP*.19,1))
            expect(not hit.is_empty() and absf(hit.position.y-plat.y)<.04,spec.name+" retains both physical platform levels")
            var road := Vector3(side*Kit.TRACK_X,Kit.TRACK_SLAB_TOP,z)
            hit = deck.intersect_ray(PhysicsRayQueryParameters3D.create(road+Vector3.UP*.14,road-Vector3.UP*.21,1))
            expect(not hit.is_empty() and absf(hit.position.y-road.y)<.04,spec.name+" retains the track slab")
