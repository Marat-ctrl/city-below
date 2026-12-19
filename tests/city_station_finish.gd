extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ", label)


func run() -> void:
    var fixtures: Array[Dictionary] = [
        {"id":"R25", "environment":"tunnel", "style":"bmt", "setting":"subway", "form":"side"},
        {"id":"Q03", "environment":"tunnel", "style":"modern", "setting":"subway", "form":"island"},
        {"id":"D43", "environment":"elevated", "style":"elevated", "setting":"viaduct", "form":"side"},
        {"id":"101", "environment":"elevated", "style":"elevated", "setting":"viaduct", "form":"side"},
        {"id":"F28", "environment":"open", "style":"elevated", "setting":"cut", "form":"side"},
        {"id":"S31", "environment":"open", "style":"elevated", "setting":"surface", "form":"side"},
    ]
    var palettes := {}
    for spec in fixtures:
        var station := {"id":spec.id,"name":"Station " + spec.id,"routes":["Q","SI"],
            "city_evidence":{"structure":"Open Cut" if spec.setting == "cut" else "At Grade" if spec.setting == "surface" else ""}}
        var model := Kit.new()
        root.add_child(model)
        model.build(station, spec.merged({"through_offset":3.75 if spec.form == "island" else 1.905}))
        expect(model.get_meta("station_setting", "") == spec.setting, spec.id + " setting from public evidence")
        var kit := model.get_node("PublicStation")
        var pads := kit.get_node_or_null("Tactile") as MultiMeshInstance3D
        expect(is_instance_valid(pads) and pads.multimesh.instance_count == (8 if spec.id=="D43" else 2), spec.id + " warning strips along each edge")
        if is_instance_valid(pads):
            var pad := pads.multimesh.get_instance_transform(0)
            expect(pad.origin.y + pad.basis.y.length() * .5 <= Kit.PLATFORM_Y + .025,
                spec.id + " only decorative height")
            expect(pads.multimesh.mesh.material is ShaderMaterial, spec.id + " low-cost tactile surface")
        var guidance := model.find_children("FixtureNotice*","Label3D",true,false)
        expect(guidance.size() >= 2, spec.id + " public notices")
        for label: Label3D in guidance:
            expect(label.visibility_range_end < 30.0 and label.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
                spec.id + " bounded detail sign")
        if spec.id == "D43":
            var glazing := kit.get_node_or_null("Train Shed") as MultiMeshInstance3D
            expect(is_instance_valid(glazing) and glazing.multimesh.instance_count >= 8,
                "Coney Island broad glazed train shed")
        if spec.id == "S31":
            var ferry_notice := false
            for label: Label3D in guidance:
                ferry_notice = ferry_notice or "Staten Island Ferry" in label.text
            expect(ferry_notice, "St George documented ferry connection signage")
        var lighting := model.find_children("*","Light3D",true,false)
        expect(lighting.size() <= 9, spec.id + " no extra dynamic fixture shadows")
        expect(model.get_meta("station_detail_batches",0) <= 23, spec.id + " bounded station batches")
        expect(model.get_meta("station_detail_instances",0) <= 1150, spec.id + " bounded detail instances")
        expect(is_equal_approx(model.walk_spawn().y,Kit.PLATFORM_Y + .024), spec.id + " same walk height")
        if spec.environment != "tunnel":
            palettes[spec.setting] = model.get_meta("station_finish_palette","")
        model.free()
    var open_colors := {}
    for palette in palettes.values():
        open_colors[palette] = true
    expect(open_colors.size() == 3 and not open_colors.has(""), "outdoor structures have distinct materials")
    print("Station finish: %d checks, %d failures." % [checks,failures])
    quit(failures)
