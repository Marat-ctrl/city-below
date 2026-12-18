extends SceneTree

const SCENE := preload("res://scenes/city_preview.tscn")
const Builder := preload("res://scripts/manhattan/street_builder.gd")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    scene._prepare_street_paving()
    if "--pins" in OS.get_cmdline_user_args():
        await audit_pins(scene)
        return
    var available := 0
    var failed := []
    var valid := 0
    var ids := {}
    for i in scene.stops.size():
        if scene.stops[i].has("public_stop_id"): continue
        var options := Builder.options(scene,i)
        if options.is_empty():
            print("NO PUBLIC PIN ",scene.stops[i].id)
            continue
        available+=1
        var start := Time.get_ticks_msec()
        if not Builder.build(scene,i):
            failed.append(scene.stops[i].id)
            print("BLOCKED ",scene.stops[i].id," ",scene.stops[i].environment," ",options.size())
        else:
            var link: Node3D = scene._street_links[i]
            var points: PackedVector3Array = link.walk_points()
            assert(points.size()>=2 and points[-1].distance_to(link.street_position())<.01)
            assert(points[0].distance_to(link.station_position())<.01)
            ids[link.get_meta("official_id")] = true
            valid+=1
            scene._street_links.erase(i)
            link.free()
        if i%20==0 or Time.get_ticks_msec()-start>200: print(i," ",scene.stops[i].id," ",Time.get_ticks_msec()-start,"ms")
        if i%10==0: await process_frame
    print("Public walk coverage ",valid,"/",available," unique pins ",ids.size()," blocked ",failed)
    quit(0 if valid==496 else 1)

func audit_pins(scene: Node) -> void:
    var owner := {}
    for i in scene.stops.size():
        for entry in Builder.options(scene,i):
            if not owner.has(entry.id) or str(scene.stops[i].id)==str(entry.stop_id):
                owner[entry.id]=i
    var save := "--save" in OS.get_cmdline_user_args()
    var archive := {}
    if "--missing" in OS.get_cmdline_user_args():
        for id: String in Builder.saved_pins():
            if owner.has(id) and scene.stops[owner[id]].id==Builder.saved_pins()[id].stop_id:
                archive[id]=Builder.saved_pins()[id]
    var count := 0
    var exact := 0
    var blocked := 0
    var biggest := 0.0
    for id: String in owner:
        var index: int = owner[id]
        count+=1
        if archive.has(id):
            var previous := float(archive[id].offset_m)
            biggest = maxf(biggest,previous)
            if previous<.01: exact+=1
            continue
        if Builder.build(scene,index,id):
            var link: Node3D = scene._street_links[index]
            assert(link.get_meta("official_id")==id)
            var offset := float(link.get_meta("apron_offset_m",0.0))
            biggest = maxf(biggest,offset)
            if offset<.01: exact+=1
            var street: Vector3 = link.street_position()
            var outward: Vector3 = link.street_out()
            var hole: Array = link.street_hole()
            archive[id] = {"stop_id":scene.stops[index].id,"position":[street.x,street.y,street.z],
                "out":[outward.x,outward.y,outward.z],"hole_depth":0.0 if hole.is_empty() else hole[3],
                "offset_m":offset,"entry_allowed":not link.get_meta("exit_only",false),
                "exit_allowed":not link.get_meta("entry_only",false),
                "kind":link.get_meta("official_kind"),"name":scene.stops[index].name}
            if link.get_meta("official_kind")=="Elevator": verify_lift(link)
            if link.get_meta("exit_only",false):
                var p: Vector3 = link.street_position()
                var v: Vector3 = link.street_out()
                assert(not link.entered_from_street(p+v,p-v))
            scene._street_links.erase(index)
            link.free()
        else:
            print("BLOCKED ",scene.stops[index].id," ",id)
            blocked+=1
        if count%10==0: await process_frame
        if count%100==0: print(count," of ",owner.size())
    if save:
        var file := FileAccess.open(Builder.PIN_ARCHIVE,FileAccess.WRITE)
        assert(file!=null)
        file.store_line(JSON.stringify(archive,"",true,true))
        file.close()
    print("Pins ",count," exact ",exact," displaced ",count-exact-blocked," max ",biggest," blocked ",blocked)
    quit(1 if blocked>0 else 0)

func verify_lift(link: Node3D) -> void:
    var cabin: Node3D = link.get_node("StreetLift/Cabin")
    var points: PackedVector3Array = link.walk_points()
    var passenger := CharacterBody3D.new()
    root.add_child(passenger)
    passenger.global_position = cabin.global_position
    for goal: float in [points[-3].y,points[-1].y]:
        var frames := 0
        while link.lift_step(passenger,1.0/60):
            frames+=1
            assert(frames<6000)
        assert(absf(passenger.global_position.y-goal)<.01)
        passenger.global_position = cabin.to_global(Vector3(0,0,-1.7))
        link.lift_step(passenger,1.0/60)
        passenger.global_position = cabin.global_position
    passenger.free()
