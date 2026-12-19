extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Art := preload("res://scripts/manhattan/times_square_station_art.gd")

class SectionProbe extends Node3D:
    var paint: Array[Color] = []
    var bounds: Array[Vector2] = []

    func _box(kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
        if kind==Art.PLATFORM_STEEL:
            paint.append(tint)
            bounds.append(Vector2(at.y-size.y*.5,at.y+size.y*.5))

    func _detail_box(_kind: String, _at: Vector3, _size: Vector3, _tint: Color) -> void:
        pass

var checked := 0
var failed := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failed += 1
        print("FAIL ",label)


func run() -> void:
    verify("127","modern",["1","2","3"],"MidtownColumnFace")
    verify("R16","bmt",["N","Q","R","W"],"TimesColumnPlate")
    var probe := SectionProbe.new()
    var blue: Color = Art.palette("R16").girder
    Art.platform_column(probe,"R16",Vector3(0,2.4,0),Vector3(.30,2.8,.263),1,1.10,blue)
    expect(probe.paint==[blue,Art.BROADWAY_UPPER_PAINT],"Broadway paint reads blue below cream")
    expect(probe.bounds.size()==2 and is_equal_approx(probe.bounds[0].y,probe.bounds[1].x),
        "Broadway paint sections meet without a hole")
    probe.free()
    print("Times Square eye-level platform steel: %d checks, %d failed." % [checked,failed])
    quit(failed)


func verify(id: String, style: String, routes: Array, sign_prefix: String) -> void:
    var station := Kit.new()
    root.add_child(station)
    station.build({"id":id,"name":"Times Sq-42 St","routes":routes},
        {"form":"dual","style":style,"tracks":4,"environment":"tunnel","fourth_tracks":true,
            "connector_open":true,"city_walk":true})
    var art := station.get_node("PublicStation")
    var steel := art.get_node_or_null("Times Platform Steel") as MultiMeshInstance3D
    expect(steel!=null,id+" recessed steel profile batch")
    var colliders: Array[Node] = station.find_children("*","CollisionShape3D",true,false)
    var column_count := 0
    for node in colliders:
        var shape := (node as CollisionShape3D).shape as BoxShape3D
        if shape!=null and is_equal_approx(shape.size.x,.30) and is_equal_approx(shape.size.z,.263):
            column_count += 1
    expect(column_count>=40,id+" original rectangular column colliders")
    if steel:
        var sections := steel.multimesh
        expect(sections.instance_count==column_count*(1 if id=="127" else 2),
            id+" one visual section per paint band and collider")
        expect(sections.mesh.get_aabb().size.is_equal_approx(Vector3.ONE),
            id+" profile fits previous column envelope")
    var seen_forward := false
    var seen_backward := false
    var signs := art.find_children(sign_prefix+"*","Label3D",false,false)
    for sign_node in signs:
        var sign := sign_node as Label3D
        seen_forward = seen_forward or sign.basis.z.z>.99
        seen_backward = seen_backward or sign.basis.z.z<-.99
    expect(signs.size()>=12 and seen_forward and seen_backward,
        id+" signs face along both directions of the platform")
    var splices := art.find_children("*Times Column Splice","MultiMeshInstance3D",false,false)
    expect(not splices.is_empty() if id=="127" else splices.is_empty(),id+" station-specific rivet plates")
    expect(splices.all(func(n: MultiMeshInstance3D) -> bool:
        return n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n.visibility_range_end==32.0),
        id+" rivets are distance-culled with no new shadow casters")
    expect(art.find_children("*","Light3D",false,false).size()==9,id+" same fixture pool")
    expect(int(station.get_meta("station_detail_batches",0))<=45,id+" detail batch budget")
    expect(int(station.get_meta("station_detail_instances",0))<=1250,id+" detail instance budget")
    station.free()
