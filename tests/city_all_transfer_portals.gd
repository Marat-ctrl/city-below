extends SceneTree

const ATLANTIC := ["R31", "235", "D24"]
const OTHERS := [["A38","229"], ["414","D11"], ["719","F09"], ["A51","L22"]]
const PORTAL_DESTINATION_DEPTH := .22

class Walker extends Node:
    var scene: Node3D
    var until := Vector3.ZERO
    var minimum_y := INF
    var walk := false

    func _physics_process(delta: float) -> void:
        if not walk:
            scene.walk_step(delta,Vector2.ZERO,false)
            return
        var feet: Vector3 = scene.body.global_position
        var direction := until-feet
        direction.y = 0.0
        if direction.length_squared() < .00004:
            scene.walk_step(delta,Vector2.ZERO,false)
            return
        scene.body.global_rotation.y = atan2(-direction.x,-direction.z)
        scene.walk_step(delta,Vector2(0,-1),false)

var scene: Node3D
var player: CharacterBody3D
var walker: Walker
var checks := 0
var failures := 0
var traced := []
var clean_portals := 0
var shown_directional_links := 0
var failures_by_kind := {}

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String, kind := "other") -> bool:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1
        failures_by_kind[kind] = int(failures_by_kind.get(kind,0))+1
    return ok

func direction(a: Vector3, b: Vector3) -> Vector3:
    var outward := b-a
    outward.y = 0.0
    return outward.normalized()

func horizontal_distance(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x,a.z).distance_to(Vector2(b.x,b.z))

func settle(ticks: int = 5) -> void:
    walker.walk = false
    walker.set_physics_process(true)
    for i in ticks: await physics_frame
    walker.set_physics_process(false)

func floor_at(point: Vector3, scale := .40) -> Dictionary:
    var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP*scale,point-Vector3.UP*scale,1,[player.get_rid()])
    return scene.get_world_3d().direct_space_state.intersect_ray(ray)

func travel(target: Vector3, stop_check: Callable = Callable(), path_floor := -INF) -> Dictionary:
    var limit := ceili(horizontal_distance(target,player.global_position)*44.0)+86
    var minimum := INF
    var early := false
    var cast := true
    walker.until = target
    walker.walk = true
    walker.set_physics_process(true)
    for i in limit:
        await physics_frame
        if stop_check.is_valid() and bool(stop_check.call()):
            early = true
            break
        minimum = minf(minimum,player.global_position.y)
        if minimum < path_floor:
            cast = false
            break
        if horizontal_distance(target,player.global_position) < .09:
            break
    walker.set_physics_process(false)
    return {"hit":early,"y":minimum,"well":cast,"end":player.global_position}

func portal_for(index: int) -> Node3D:
    return scene.transfer_portals.get(index) as Node3D

func edge_label(from: int, to: int) -> String:
    return "%s → %s" % [scene.stops[from].id,scene.stops[to].id]

func link_group() -> Dictionary:
    var groups := {}
    for pair: Vector2i in scene.transfer_layouts:
        if String(scene.transfer_layouts[pair])=="shared_platform": continue
        if not groups.has(pair.x): groups[pair.x]=[]
        groups[pair.x].append(pair.y)
    return groups

func verify_all_mouths() -> void:
    var directions := 0
    var groups := link_group()
    for from: int in groups:
        scene.select_station(from)
        await physics_frame
        var id := str(scene.stops[from].id)
        var model: Node3D = scene.station_nodes[from]
        var portal := portal_for(from)
        var desk_ok := true
        desk_ok = expect(is_instance_valid(portal),id+" official source has a public mouth","graph") and desk_ok
        if not desk_ok: continue
        desk_ok = expect(model.find_child("TransferThreshold",true,false)==null,id+" legacy solid barrier removed","legacy") and desk_ok
        var codes := {}
        var saw_sign := false
        for sign: Label3D in portal.find_children("*","Label3D",true,false):
            if sign.has_meta("route_code"):
                codes[str(sign.get_meta("route_code"))] = true
            elif not sign.text.is_empty() and not sign.text.begins_with("E "):
                saw_sign = true
        desk_ok = expect(saw_sign,id+" new physical caption is not the legacy E TRANSFER","sign") and desk_ok
        var wanted := {}
        for target: int in groups[from]:
            directions += 1
            for code: String in scene.stops[target].routes:
                var normalized := "S" if code in ["GS","FS","H"] else code
                wanted[normalized] = true
            var usable := true
            for route: String in scene.stops[target].routes:
                if ("S" if route in ["GS","FS","H"] else route) not in codes: usable = false
            if expect(usable,edge_label(from,target)+" destination service badges on approach","sign"):
                shown_directional_links += 1
        var mouth: Vector3 = portal.trigger_point()
        var outward: Vector3 = portal.approach_direction()
        var width: float = portal.trigger_half_width()
        var floors := true
        for depth: float in [-1.36,-.65,0.0,.38]:
            var point := mouth+outward*depth
            var hit := floor_at(point)
            if hit.is_empty() or absf(float(hit.position.y)-point.y)>.13:
                floors = false
                print("  floor gap at ",id," x=",depth," foot=",point," hit=",hit)
        desk_ok = expect(floors,id+" physical floor runs across the new mouth","floor") and desk_ok
        var left := Vector3.UP.cross(outward)
        var usable_capsule: bool = not player.test_move(Transform3D(Basis.IDENTITY,mouth+Vector3.UP*.045),outward*.25,null,.006,false)
        desk_ok = expect(usable_capsule,id+" passage has a clear player capsule","obstruction") and desk_ok
        var crosses: bool = scene._crossed_portal(mouth-outward*.2,mouth+outward*.2,mouth,outward,width)
        var wrong: bool = scene._crossed_portal(mouth+outward*.2,mouth-outward*.2,mouth,outward,width)
        var parallel: bool = scene._crossed_portal(mouth-outward*.03-left*.3,mouth-outward*.03+left*.3,mouth,outward,width)
        var outside: bool = scene._crossed_portal(mouth-outward*.2+left*(width+.1),mouth+outward*.2+left*(width+.1),mouth,outward,width)
        desk_ok = expect(crosses and not wrong and not parallel and not outside,id+" mouth accepts only floor crossing in safe forward width","trigger") and desk_ok
        if desk_ok: clean_portals += 1
    expect(directions==146,"73 bidirectional schematic links in current public graph","graph")

func fixture_has_no_fabricated_link() -> void:
    var street_a: int = scene.by_id["254"]
    var street_b: int = scene.by_id["L26"]
    expect(street_b not in scene.available_transfers(street_a),"Junius/Livonia is still street-only","graph")
    var parallel_a: int = scene.by_id["718"]
    var parallel_b: int = scene.by_id["R09"]
    expect(scene.transfer_layouts[Vector2i(parallel_a,parallel_b)]=="shared_platform","Queensboro remains shared platform","graph")
    scene.select_station(parallel_a)
    var marker := portal_for(parallel_a)
    expect(marker != null and marker.find_child("ApproachFloorAndWalls",true,false)==null,
        "Queensboro has a shared-platform sign without decorative tunnel shell","graph")
    if expect(await cross_mouth(parallel_a),"Queensboro can select adjacent public view by walking","graph"):
        expect(scene.active_passage==null and scene.current_index==parallel_b,"Queensboro loads no fictional corridor","graph")
    var nontransfer: int = scene.by_id["S31"]
    scene.select_station(nontransfer)
    expect(portal_for(nontransfer)==null,"isolated Staten Island line has no fictitious transfer mouth","graph")

func cross_mouth(from: int) -> bool:
    scene.select_station(from)
    scene.train_draw.clear()
    await physics_frame
    var portal := portal_for(from)
    if portal == null: return false
    var origin: Vector3 = portal.trigger_point()
    var outward: Vector3 = portal.approach_direction()
    player.global_position = origin-outward*1.72+Vector3.UP*.064
    player.velocity = Vector3.ZERO
    await settle(9)
    var limit := origin.y-.45
    var crossed := await travel(origin+outward*.44,func()->bool:
        return scene.transfer_menu.visible or is_instance_valid(scene.active_passage) or scene.current_index != from,limit)
    return bool(crossed.hit) and bool(crossed.well)

func choose_branch(from: int, to: int) -> bool:
    if is_instance_valid(scene.active_passage): return scene.transfer_destination == to
    if not scene.transfer_menu.visible: return false
    var wanted: Array[int] = scene.available_transfers(from)
    var popup: PopupMenu = scene.transfer_menu
    if not expect(popup.item_count==wanted.size(),str(scene.stops[from].id)+" chooser includes all actual branch groups","chooser"): return false
    var item: int = scene.transfer_targets.find(to)
    if not expect(item>=0,"chooser offers "+edge_label(from,to),"chooser"): return false
    var words := popup.get_item_text(item)
    var expected := String(scene.stops[to].name)
    if not expect(words.contains(expected) and words.contains(" / ".join(scene.stops[to].routes)),
        edge_label(from,to)+" branch label contains exact name and route group","chooser"): return false
    popup.id_pressed.emit(popup.get_item_id(item))
    # Headless PopupMenu doesn't auto-hide when built-in signal is injected.
    if popup.visible: popup.hide()
    await process_frame
    if not expect(is_instance_valid(scene.active_passage) and scene.transfer_destination==to,
        "activating offered destination follows this actual branch","chooser"): return false
    return true

func walk_route(from: int, to: int, back_out := false) -> void:
    var label := edge_label(from,to) + (" (back out)" if back_out else "")
    if not expect(await cross_mouth(from),"physical feet cross mouth, without E: "+label,"transition"): return
    if not expect(await choose_branch(from,to),"chosen corridor opens: "+label,"transition"): return
    var passage: Node3D = scene.active_passage
    var points: PackedVector3Array = passage.walk_points()
    if not expect(points.size()>=2,"stage provides a continuous passage route: "+label,"route"): return
    var min_level := INF
    for point in points:
        min_level = minf(min_level,point.y)
    var success := false
    if not back_out:
        for i in range(1,points.size()):
            var checkpoint := points[i]
            var tried := await travel(checkpoint,func()->bool:return not is_instance_valid(scene.active_passage),min_level-.62)
            if not expect(tried.well and not tried.hit and horizontal_distance(checkpoint,player.global_position)<.22,
                "%s waymark %d is reached safely (feet %s vs route %s)" % [label,i,str(player.global_position),str(checkpoint)],"route"): return
            await settle(4)
            if not expect(player.is_on_floor() and absf(player.global_position.y-checkpoint.y)<.38,
                "%s waymark %d grounded" % [label,i],"route"): return
        var forward := direction(points[-2],points[-1])
        var end := points[-1]+forward*(PORTAL_DESTINATION_DEPTH+.27)
        var tested := await travel(end,func()->bool:return not is_instance_valid(scene.active_passage),min_level-.62)
        success = tested.hit and tested.well and scene.current_index==to
    else:
        var backward := direction(points[1],points[0])
        var end := points[0]+backward*(PORTAL_DESTINATION_DEPTH+.27)
        var tested := await travel(end,func()->bool:return not is_instance_valid(scene.active_passage),min_level-.62)
        success = tested.hit and tested.well and scene.current_index==from
    if not expect(success,"walk-through emerges at linked mouth without E: "+label,"transition"): return
    await settle(8)
    var new_id := from if back_out else to
    var portal := portal_for(new_id)
    var away: Vector3 = -portal.approach_direction()
    expect(player.is_on_floor() and not floor_at(player.global_position,.25).is_empty()
        and (player.global_position-portal.trigger_point()).dot(away)>1.0,
        "emergence is facing physically supported public platform, not the void: "+label,"transition")
    traced.append(label)


func _atlantic_from_spawn() -> void:
    var index: int = scene.by_id["R31"]
    scene.select_station(index)
    scene.train_draw.clear()
    await physics_frame
    var portal := portal_for(index)
    var frame: Transform3D = scene.placements[index]
    var platform: Dictionary = scene._boarding_platform()
    if platform.form != "side": return
    var level := player.global_position.y
    var local := frame.affine_inverse()*player.global_position
    var landing: Vector3 = portal.global_position
    var landing_local := frame.affine_inverse()*landing
    var ahead := frame*Vector3(local.x,local.y,landing_local.z)
    var along_platform := await travel(ahead,Callable(),level-.60)
    if not expect(along_platform.well and horizontal_distance(ahead,player.global_position)<.18,
            "Atlantic R31: normal spawn can walk along platform to real passage entrance","spawn"): return
    var outbound: Vector3 = portal.approach_direction()
    var crossed := await travel(portal.trigger_point()+outbound*.42,func()->bool:return scene.transfer_menu.visible, minf(level,landing.y)-.45)
    expect(crossed.hit and crossed.well,"Atlantic R31: walks from platform through reconstructed station access and opens correct branch chooser without E","spawn")
    if scene.transfer_menu.visible: scene.transfer_menu.hide()


func _atlantic_cancel() -> void:
    var index: int = scene.by_id["R31"]
    if not expect(await cross_mouth(index),"Atlantic chooser opens before cancel","chooser"): return
    var popup: PopupMenu = scene.transfer_menu
    popup.hide()
    await process_frame
    await settle(7)
    var portal := portal_for(index)
    var from_plane: Vector3 = player.global_position-portal.trigger_point()
    expect(scene.current_index==index and scene.active_passage==null and not popup.visible and player.is_on_floor()
        and from_plane.dot(portal.approach_direction()) < -.25,
        "dismissing branch chooser returns to a safe spot behind mouth, not into hall","chooser")

func _test_parallel() -> void:
    var index: int = scene.by_id["R31"]
    scene.select_station(index)
    await physics_frame
    var portal := portal_for(index)
    var origin: Vector3 = portal.trigger_point()
    var forward: Vector3 = portal.approach_direction()
    var across := Vector3.UP.cross(forward)
    player.global_position = origin-forward*.48-across*.40+Vector3.UP*.05
    player.velocity = Vector3.ZERO
    await settle(8)
    var result := await travel(origin-forward*.48+across*.42,func()->bool:
        return scene.transfer_menu.visible or is_instance_valid(scene.active_passage),origin.y-.45)
    expect(not result.hit and result.well and player.is_on_floor(),"Atlantic walking parallel beside mouth stays on current platform","negative")
    player.global_position = origin+forward*.42+Vector3.UP*.05
    player.velocity = Vector3.ZERO
    await settle(8)
    var backwards := await travel(origin-forward*.56,func()->bool:
        return scene.transfer_menu.visible or is_instance_valid(scene.active_passage),origin.y-.45)
    expect(not backwards.hit and backwards.well and player.is_on_floor(),"Atlantic retreat backwards by the threshold is inert","negative")

func run() -> void:
    change_scene_to_file("res://scenes/city_preview.tscn")
    await scene_changed
    scene = current_scene
    if not scene.network_built: await scene.network_ready
    await process_frame
    player = scene.body
    scene.set_process(false)
    scene.set_physics_process(false)
    walker=Walker.new()
    walker.scene=scene
    root.add_child(walker)
    walker.set_physics_process(false)
    await verify_all_mouths()
    await fixture_has_no_fabricated_link()
    await _test_parallel()
    await _atlantic_from_spawn()
    await _atlantic_cancel()
    for from: String in ATLANTIC:
        for to: String in ATLANTIC:
            if from!=to: await walk_route(scene.by_id[from],scene.by_id[to])
    await walk_route(scene.by_id["R31"],scene.by_id["235"],true)
    for fixture in OTHERS:
        await walk_route(scene.by_id[fixture[0]],scene.by_id[fixture[1]])
    print("Portal QA: ",checks," checks, ",failures," failures. ",
        clean_portals," source portals clear; ",shown_directional_links," directional links signed; ",
        traced.size()," walked trails. ",traced,". Failures by category ",failures_by_kind)
    quit(failures)
