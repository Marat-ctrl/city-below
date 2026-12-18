extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Art := preload("res://scripts/manhattan/penn_approach_station_art.gd")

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
        {"id":"130","title":"23 St","art":"twenty_third_olive_and_terracotta","tablet":"23RD STREET",
            "marker":"23","ornament":"Twenty Third Tile Crossing"},
        {"id":"129","title":"28 St","art":"twenty_eighth_hexagonal_faience","tablet":"28TH STREET",
            "marker":"28","ornament":"Twenty Eighth Hex"},
    ]:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":spec.id,"name":spec.title,"routes":["1","2"]},
            {"form":"side","style":"irt","tracks":4,"environment":"tunnel","connector_open":true,"city_walk":true})
        await physics_frame
        await physics_frame
        verify(station,spec)
        station.free()
    var full := Vector2(-83.0,83.0)
    var north := Art.historic_zone("129",full,166.0,true)
    var reversed := Art.historic_zone("129",full,166.0,false)
    var excluded := Art.historic_zone("129",Vector2(-83.0,-56.0),166.0,true)
    var third := Art.historic_zone("130",full,166.0,true)
    expect(north.x>full.x and north.y==full.y,"only 28 north extension loses the original frieze")
    expect(reversed.x==full.x and reversed.y==-north.x,"north extension follows reversed station axes")
    expect(excluded.x==excluded.y,"a separated wall ends inside the plain extension")
    expect(third.x>full.x and third.y<full.y,"23 has visually plain extensions")
    print("23 St and 28 St Line 1 finishes: %d checks, %d failures." % [checked,failed])
    quit(failed)


func verify(station: Node3D,spec: Dictionary) -> void:
    var kit := station.get_node("PublicStation")
    expect(station.get_meta("station_art","")==spec.art,"distinct art for "+spec.title)
    expect(station.get_meta("station_form","")=="side",spec.title+" stays a side-platform station")
    var historic := 0
    var digits := 0
    var live := 0
    var ornaments := 0
    var centers: Array[Vector3] = []
    var tablets: Array[Vector3] = []
    var notices: Array[Vector3] = []
    for label: Label3D in kit.find_children("*","Label3D",false,false):
        if label.get_meta("ceramic_title","")==spec.tablet:
            historic += 1
            tablets.append(label.position)
        if label.name.begins_with("FixtureNotice"):
            notices.append(label.position)
        if label.name.begins_with("PennCeramicNumber") and label.text==spec.marker:
            digits += 1
            if label.position.x<0: centers.append(label.position)
        if label.get_meta("station_text","")==spec.title or label.name.begins_with("PennColumnNumber"):
            live += 1
    for batch: MultiMeshInstance3D in kit.find_children("*","MultiMeshInstance3D",false,false):
        if not str(batch.name).ends_with(spec.ornament): continue
        ornaments += batch.multimesh.instance_count
        expect(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,spec.title+" ornaments are non-shadowed")
        if spec.id=="129":
            expect(batch.multimesh.mesh is CylinderMesh and batch.multimesh.mesh.radial_segments==6,"28 uses six-sided plaques")
    expect(historic>=8,spec.title+" historic name tiles appear on both platforms")
    expect(digits>=8,spec.title+" small numerals appear")
    expect(live>=12,spec.title+" overhead/collared identity remains readable")
    expect(ornaments>=10,spec.title+" distinct motif appears")
    if spec.id=="129":
        for notice in notices:
            for tablet in tablets:
                if signf(notice.x)==signf(tablet.x):
                    expect(absf(notice.z-tablet.z)>1.80,"28 safety signs do not overlap historic tablets")
        centers.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.z<b.z)
        for i in range(1,centers.size()):
            expect(is_equal_approx(centers[i].z-centers[i-1].z,4.572),"28 number spacing follows the NPS nomination")
    expect(kit.find_children("*","Light3D",false,false).size()==9,spec.title+" unchanged light budget")
    var world := root.world_3d.direct_space_state
    for side: float in [-1,1]:
        for z: float in [-71,-57,-19,8,32,71]:
            for point in [Vector3(side*4.20,Kit.PLATFORM_Y,z),Vector3(side*Kit.TRACK_X,Kit.TRACK_SLAB_TOP,z)]:
                var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,point-Vector3.UP*.23,1)
                var hit := world.intersect_ray(ray)
                expect(not hit.is_empty() and absf(hit.position.y-point.y)<.04,spec.title+" unchanged collisions")
