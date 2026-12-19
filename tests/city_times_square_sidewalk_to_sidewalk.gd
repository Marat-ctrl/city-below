extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const WEST_PIN := "row-k8xr_b4ma.69y6"
const EAST_PIN := "row-mgz3.dqab_twyt"
const WALK_TICK := 1.0/60
const MAX_STRIDE := .24

var city: Node3D
var capsule: RID
var stage := ""
var steps := 0
var max_stride := 0.0


func _initialize() -> void:
    Engine.max_fps = 30
    run.call_deferred()


func run() -> void:
    city = CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    capsule = city.body.get_rid()
    var options := OS.get_cmdline_user_args()
    var reverse := "--reverse" in options
    var route := PackedStringArray(["A27","127","902","D16","724"])
    if reverse: route.reverse()
    var start_pin := EAST_PIN if reverse else WEST_PIN
    var end_pin := WEST_PIN if reverse else EAST_PIN
    var start_name := "Fifth Avenue" if reverse else "Port Authority"
    var end_name := "Port Authority" if reverse else "Fifth Avenue"
    if not await descend(city.by_id[route[0]],start_pin,start_name,not reverse): return
    for i in range(1,route.size()):
        var from: int = city.by_id[route[i-1]]
        var to: int = city.by_id[route[i]]
        if route[i-1]=="127":
            mark("Seventh Avenue lower and upper concourses")
            var irt: Node3D = city.station_nodes[from]
            var steps_across := PackedVector3Array([
                irt.transfer_landing(),Vector3(6.885,-3.2,-18),Vector3(6.885,-3.2,-16.79),
                Vector3(6.885,1.0922,-7.79),Vector3(6.885,1.0922,-6.5),
                Vector3(5,1.0922,-6.5),Vector3(5,1.0922,-36.5),Vector3(6.885,1.0922,-36.5),
                Vector3(6.885,1.0922,-37.79),Vector3(6.885,4.77,-46.79),
                Vector3(6.885,4.77,-48),Vector3(13.41,4.77,-48),Vector3(16.92,2.2622,-48),irt.get_meta("times_upper")])
            if reverse: steps_across.reverse()
            if not await follow(irt.global_transform*steps_across): return
        if route[i-1]=="D16":
            mark("Bryant Park south gallery to north gallery" if reverse else
                "Bryant Park north gallery to south gallery")
            if not city._has_bryant_galleries(from):
                fail("the two public gallery mouths did not load")
                return
            if not await cross_bryant(from,route[i-2],route[i]): return
        if not await paid(from,to): return
    var sprint_exit := end_pin==EAST_PIN and "--sprint-fifth" in options
    if not await ascend(city.by_id[route[-1]],end_pin,end_name,sprint_exit): return
    print("%s to %s: 4 paid passages, 2 street thresholds, %d walking ticks, maximum stride %.3f m." %
        [start_name,end_name,steps,max_stride])
    quit()


func descend(index: int, id: String, name: String, sprinting: bool) -> bool:
    mark(name+" sidewalk")
    city.select_station(index)
    if not city._load_nearby_mouth(index,id):
        return fail("could not load the documented street stair")
    var street := door(id)
    if not uses_published_pin(street,id):
        return fail("the selected stair did not keep its documented point")
    var threshold: Vector3 = street.street_position()
    var outward: Vector3 = street.street_out()
    var start := threshold+outward*1.95
    city._start_street(start)
    city._enable_city_street()
    await physics_frame
    await physics_frame
    if not floor_at(start):
        return fail("the starting sidewalk lacks floor")
    if not await walk_to(threshold-outward*.49,false,false): return false
    if city.street_active or city.current_index!=index or city.street_entrance!=street:
        return fail("the sidewalk crossing did not enter the selected stair")
    mark(name+" street descent")
    var points: PackedVector3Array = street.walk_points()
    points.reverse()
    if not await follow(points,false,sprinting): return false
    var landing: Vector3 = street.station_position()-street.station_out()*.48
    if not await walk_to(landing): return false
    if city._inside_street_entrance or city.current_index!=index:
        return fail("the stair does not lead to the station landing")
    return true


func ascend(index: int, id: String, name: String, sprinting: bool) -> bool:
    mark(name+" street ascent")
    var feet: Vector3 = city.body.global_position
    city._transfer_key()
    var menu := city.transfer_menu as PopupMenu
    if not menu.visible:
        return fail("cannot reach the exit menu from the paid passage landing")
    var selection: int = city._street_choices.find_custom(func(row: Dictionary) -> bool: return row.id==id)
    if selection<0:
        return fail("the documented stair is absent from the exit menu")
    menu.id_pressed.emit(10000+selection)
    menu.hide()
    var street := door(id)
    if not selection_stayed_put(feet): return false
    if not uses_published_pin(street,id) or city.street_entrance!=street:
        return fail("the selected exit cannot be loaded at its documented point")
    var threshold: Vector3 = street.street_position()
    var outward: Vector3 = street.street_out()
    await physics_frame
    await physics_frame
    if not await follow(street.walk_points(),true,sprinting): return false
    var sidewalk := threshold+outward*1.95
    if not await walk_to(sidewalk,false,false): return false
    if not city.street_active or city.current_index!=index or city.street_entrance!=street or not floor_at(sidewalk):
        return fail("did not return to the documented sidewalk")
    return true


func uses_published_pin(street: Node3D, id: String) -> bool:
    if street==null: return false
    var row: Dictionary = city._street_records.get(id,{})
    if row.is_empty(): return false
    var projected: Vector3 = city.project(row.lat,row.lon)
    var actual: Vector3 = street.street_position()
    return Vector2(projected.x,projected.z).distance_to(Vector2(actual.x,actual.z))<.01


func door(id: String) -> Node3D:
    for link: Node3D in city._street_links.values():
        if link.get_meta("official_id","")==id: return link
    return null


func paid(from: int, to: int) -> bool:
    mark("%s to %s paid passage" % [city.stops[from].id,city.stops[to].id])
    if city.current_index!=from:
        return fail("not at the incoming station")
    var from_portal: Node3D = city._transfer_portal_for(from,to)
    var to_portal: Node3D = city._transfer_portal_for(to,from)
    var feet: Vector3 = city.body.global_position
    if from_portal == null or to_portal == null or feet.distance_to(from_portal.trigger_point())>=2.7:
        return fail("could not reach the selected transfer mouth from the last landing")
    city._transfer_key()
    var menu := city.transfer_menu as PopupMenu
    if menu.visible:
        var choice: int = city.transfer_targets.find(to)
        if choice<0: return fail("the requested passage is absent from the transfer menu")
        menu.id_pressed.emit(choice)
        menu.hide()
    if not selection_stayed_put(feet): return false
    if not is_instance_valid(city.active_passage):
        return fail("the handoff from the station did not open a passage")
    var path: PackedVector3Array = city._world_transfer_paths[Vector2i(from,to)]
    var route: PackedVector3Array = city.active_passage.walk_points()
    if route[0].distance_to(path[-1])<route[0].distance_to(path[0]): route.reverse()
    route.append(path[-1]-to_portal.approach_direction()*.75)
    await physics_frame
    await physics_frame
    if not await follow(route): return false
    if city.current_index!=to or is_instance_valid(city.active_passage):
        return fail("the destination portal did not release the capsule to its platform")
    return true


func cross_bryant(bryant: int, incoming: String, outgoing: String) -> bool:
    var kit: Node3D = city.station_nodes[bryant]
    var entry_gallery: Dictionary = city._bryant_gallery_layout[incoming]
    var exit_gallery: Dictionary = city._bryant_gallery_layout[outgoing]
    var first: PackedVector3Array = entry_gallery.stairs[1]
    var next: PackedVector3Array = exit_gallery.stairs[1]
    var bypass: float = kit.boarding_geometry().edge+.405
    var first_foot := first[0]-Vector3(0,0,float(entry_gallery.north))*.83
    var next_foot := next[0]-Vector3(0,0,float(exit_gallery.north))*.83
    var portal: Node3D = city._transfer_portal_for(bryant,city.by_id[outgoing])
    return await follow(PackedVector3Array([
        city.body.global_position,
        kit.to_global(Vector3(first[1].x,entry_gallery.mouth.y,entry_gallery.mouth.z)),
        kit.to_global(first[1]),
        kit.to_global(first[0]),
        kit.to_global(first_foot),
        kit.to_global(Vector3(bypass,first_foot.y,first_foot.z)),
        kit.to_global(Vector3(bypass,next_foot.y,next_foot.z)),
        kit.to_global(next_foot),
        kit.to_global(next[0]),
        kit.to_global(next[1]),
        kit.to_global(Vector3(next[1].x,exit_gallery.mouth.y,exit_gallery.mouth.z)),
        portal.trigger_point()-portal.approach_direction()*.21,
    ]))


func follow(points: PackedVector3Array, include_first := false, sprinting := true) -> bool:
    for i in range(0 if include_first else 1,points.size()):
        if not await walk_to(points[i],true,sprinting): return false
    return true


func walk_to(target: Vector3, underground := true, sprinting := true) -> bool:
    var limit := ceili(city.body.global_position.distance_to(target)*27.0)+60
    var stalled := 0
    for _i in range(limit):
        var feet: Vector3 = city.body.global_position
        var motion := target-feet
        motion.y = 0
        if motion.length()<.10:
            if not underground: return true
            if absf(feet.y-target.y)<.32 and city.body.is_on_floor(): return true
            await physics_frame
            if not step(Vector2.ZERO,false): return false
            continue
        city.body.rotation.y = atan2(-motion.x,-motion.z)
        await physics_frame
        if not step(Vector2(0,-1),sprinting): return false
        if feet.distance_to(city.body.global_position)<.001:
            stalled += 1
            if stalled>=20: break
        else:
            stalled = 0
    return fail("blocked at %s toward %s" % [city.body.global_position,target])


func step(wish: Vector2, sprinting: bool) -> bool:
    var before: Vector3 = city.body.global_position
    city.walk_step(WALK_TICK,wish,false,sprinting)
    var stride: float = before.distance_to(city.body.global_position)
    steps += 1
    max_stride = maxf(max_stride,stride)
    if capsule != city.body.get_rid() or stride>MAX_STRIDE:
        return fail("capsule replaced or moved %.3f m in one walking tick" % stride)
    return true


func selection_stayed_put(feet: Vector3) -> bool:
    if capsule != city.body.get_rid() or city.body.global_position!=feet:
        return fail("selecting a passage moved or replaced the capsule")
    return true


func floor_at(at: Vector3) -> bool:
    var probe := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.24,at-Vector3.UP*.23,1,[capsule])
    return not root.world_3d.direct_space_state.intersect_ray(probe).is_empty()


func mark(next: String) -> void:
    stage = next
    print("WALK ",stage," after ",steps," ticks")


func fail(reason: String) -> bool:
    printerr("FAIL ",stage," after ",steps," ticks: ",reason)
    quit(1)
    return false
