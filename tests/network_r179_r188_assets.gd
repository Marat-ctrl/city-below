extends SceneTree

const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Car := preload("res://scripts/manhattan/network_authored_car.gd")
const Signs := preload("res://scripts/manhattan/network_stock_displays.gd")

var checked := 0
var failures := 0


func _initialize() -> void: _run.call_deferred()


func expect(condition: bool,label: String) -> void:
    checked += 1
    if not condition:
        failures += 1
        printerr("FAIL ",label)


func _run() -> void:
    var selected := ""
    for arg: String in OS.get_cmdline_user_args():
        if arg.begins_with("--only="): selected = arg.trim_prefix("--only=")
    expect(selected in ["","R179","R188"],"known asset selection")
    if selected in ["","R179"]: _check_model("R179",{"A":"-cab","B":"-intermediate"},4)
    if selected in ["","R188"]: _check_model("R188",{"A":"-cab","B":"-intermediate","C":"-c-car"},3)
    var signs := Signs.new()
    for assignment: Array in [["R179","J","G05-JZ","M23"],["R179","Z","G05-JZ","M23"],
            ["R188","7","701","726"],["R188","7X","726","701"]]:
        if not selected.is_empty() and assignment[0] != selected: continue
        var a := signs.variants(assignment[0],assignment[1],assignment[2])
        var b := signs.variants(assignment[0],assignment[1],assignment[3])
        expect(a.get("materials",{}).size()==4 and b.get("materials",{}).size()==4,
            assignment[1]+" has all four raster displays in both directions")
        expect(a.get("key")==("%s-%s-%s" % [String(assignment[0]).to_lower(),
            assignment[1],"G05" if assignment[2]=="G05-JZ" else assignment[2]])
            and String(b.get("key","")).ends_with("-"+String(assignment[3])),
            assignment[1]+" uses actual terminal artwork rather than a generic fallback")
    print("R179/R188 native asset and display contracts: %d/%d." % [checked-failures,checked])
    quit(failures)


func _check_model(model_id: String, roles: Dictionary, bays: int) -> void:
    var profile := Stock.get_profile(model_id)
    for role: String in roles:
        for tier: String in ["","-mid","-lod"]:
            var path := "%s%s%s.glb" % [profile.asset_prefix,roles[role],tier]
            var available := ResourceLoader.exists(path,"PackedScene")
            expect(available,path+" imports as a Godot scene")
            if not available or not tier.is_empty(): continue
            var scene := load(path) as PackedScene
            if scene == null: continue
            var detail := Car.new()
            root.add_child(detail)
            detail.configure(scene,profile,role=="A")
            for side: int in [-1,1]:
                var authored := detail.door_centres(side)
                var expected := Stock.door_slots(model_id,role,false,side)
                expect(authored.size()==bays and expected.size()==bays,path+" contains the real number of door bays")
                if authored.size()!=bays or expected.size()!=bays: continue
                var worst := 0.0
                for index: int in bays:
                    worst = maxf(worst,absf(float(authored[index])-expected[index]))
                expect(worst <= .075,path+" door slots align to imported leaves, max "+str(worst))
            expect(detail._truck_nodes.size()==2,path+" has both independently positioned trucks")
            expect(detail.model.find_child("Carbody",true,false)!=null,path+" has its full near carbody")
            detail.free()
