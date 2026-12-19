extends SceneTree

const Corridor := preload("res://scripts/manhattan/transfer_kit.gd")
const PublicExit := preload("res://scripts/manhattan/public_exit.gd")

var checked := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func run() -> void:
    var passage := Corridor.new()
    root.add_child(passage)
    var a := Vector3.ZERO
    var b := Vector3(82.0,4.0,0.0)
    var names := {"a":"Halsey Street","b":"Fulton Street"}
    var routes := {"a":"J / Z","b":"A / C / 5 / 6X"}
    passage.build(a,b,"Fixture","schematic",Vector3.ZERO,Vector3.ZERO,
        {"platform_names":names,"platform_routes":routes},"a","b")
    var points := passage.walk_points()
    expect(points[0].is_equal_approx(a) and points[-1].is_equal_approx(b),"no change to passage anchors")
    var guides := passage.find_children("PassageGuide*","Label3D",true,false)
    var markers := passage.find_children("PassageRoute*","Label3D",true,false)
    expect(guides.size()==4 and markers.size()==12,"two readable double-sided station signs and route badges")
    var facing_next := false
    for guide: Label3D in guides:
        if guide.text.contains("Fulton Street"):
            var at := guide.global_position
            if at.x > 1.25 and at.x < 6.0 and guide.global_basis.z.dot(Vector3.LEFT) > .9:
                facing_next = true
        expect(guide.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"sign casts no shadow")
        expect(guide.visibility_range_end <= 64.0 and guide.visibility_range_end >= 20.0,"bounded guide detail")
    expect(facing_next,"destination sign ahead of the actual spawn, facing player")
    var express_found := false
    for marker: Label3D in markers:
        if marker.get_meta("route_code","") == "6X":
            express_found = marker.text == "6"
    expect(express_found,"express symbol has a separate route code")
    expect(passage.get_meta("decorative_portals",0)==2,"framed interior thresholds")
    expect(passage.find_children("PassageCollision","StaticBody3D",true,false).size()==1,"only the original walk collider")
    passage.free()

    var exits := PublicExit.new()
    root.add_child(exits)
    expect(exits.build(Vector3(0,-8,0),{"id":"fixture","lat":40.0,"lon":-73.0,"kind":"stair",
        "name":"E 161 St and River Av","point":Vector3(24,0,9)},0.0),"eligible street exit remains usable")
    var labels := exits.find_children("*","Label3D",true,false)
    var named := false
    var return_guide := false
    for guide: Label3D in labels:
        named = named or guide.text.contains("E 161 St and River Av")
        return_guide = return_guide or guide.text.contains("To platforms")
    expect(named and return_guide,"street wayfinding uses the actual public point and return direction")
    expect(exits.physical_street_position() == Vector3(24,0,9),"public street anchor unchanged")
    var exit_kit := exits.get_node("SchematicPublicPassage")
    expect(exit_kit.get_meta("decorative_portals",0) == 1,"no closed interior portal at the street opening")
    exits.free()

    print("Passage wayfinding: %d checks, %d failures." % [checked,failures])
    quit(failures)
