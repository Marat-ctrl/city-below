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
    Engine.max_fps = 0
    run.call_deferred()


func run() -> void:
    city = CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var west: int = city.by_id["A27"]
    var seventh: int = city.by_id["127"]
    var shuttle: int = city.by_id["902"]
    var bryant: int = city.by_id["D16"]
    var fifth: int = city.by_id["724"]
    capsule = city.body.get_rid()

    mark("Port Authority sidewalk")
    city.select_station(west)
    if not city._load_nearby_mouth(west,WEST_PIN):
        fail("could not load the documented street stair")
        return
    var street: Node3D = door(WEST_PIN)
    if street == null:
        fail("the selected stair has no scene node")
        return
    var west_pin: Vector3 = street.street_position()
    var west_out: Vector3 = street.street_out()
    var start := west_pin+west_out*1.95
    city._start_street(start)
    city._enable_city_street()
    await physics_frame
    await physics_frame
    if not floor_at(start):
        fail("the starting sidewalk lacks floor")
        return
    if not await walk_to(west_pin-west_out*.49,false,false): return
    if city.street_active or city.current_index!=west or city.street_entrance!=street:
        fail("the sidewalk crossing did not enter the selected stair")
        return

    mark("Port Authority street descent")
    var points: PackedVector3Array = street.walk_points()
    points.reverse()
    if not await follow(points): return
    var landing: Vector3 = street.station_position()-street.station_out()*.48
    if not await walk_to(landing): return
    if city._inside_street_entrance or city.current_index!=west:
        fail("the stair does not lead to the station landing")
        return

    if not await paid(west,seventh): return
    if not await paid(seventh,shuttle): return
    if not await paid(shuttle,bryant): return
    mark("Bryant Park north gallery to south gallery")
    if not city._has_bryant_galleries(bryant):
        fail("the two public gallery mouths did not load")
        return
    if not await cross_bryant(bryant,fifth): return
    if not await paid(bryant,fifth): return

    mark("Fifth Avenue street ascent")
    var feet: Vector3 = city.body.global_position
    city._transfer_key()
    var menu := city.transfer_menu as PopupMenu
    if not menu.visible:
        fail("cannot reach the exit menu from the paid passage landing")
        return
    var selection: int = city._street_choices.find_custom(func(row: Dictionary) -> bool: return row.id==EAST_PIN)
    if selection<0:
        fail("the documented Fifth Avenue east stair is absent from the menu")
        return
    menu.id_pressed.emit(10000+selection)
    menu.hide()
    street = door(EAST_PIN)
    if not selection_stayed_put(feet): return
    if street == null or city.street_entrance != street:
        fail("the selected exit cannot be loaded as a walk")
        return
    var east_pin: Vector3 = street.street_position()
    var east_out: Vector3 = street.street_out()
    await physics_frame
    await physics_frame
    var ascent: PackedVector3Array = street.walk_points()
    print("EXIT pins ",ascent[-3]," / ",ascent[-2]," / ",ascent[-1]," toward ",east_out)
    if not await follow(ascent,true,"--sprint-fifth" in OS.get_cmdline_user_args()): return
    var end := east_pin+east_out*1.95
    if not await walk_to(end,false,false): return
    if not city.street_active or city.current_index!=fifth or city.street_entrance!=street or not floor_at(end):
        fail("did not return to the Fifth Avenue sidewalk")
        return
    print("Port Authority to Fifth Avenue: 4 paid passages, 2 street thresholds, %d walking ticks, maximum stride %.3f m." %
        [steps,max_stride])
    quit()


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


func cross_bryant(bryant: int, fifth: int) -> bool:
    var kit: Node3D = city.station_nodes[bryant]
    var north: Dictionary = city._bryant_gallery_layout["902"]
    var south: Dictionary = city._bryant_gallery_layout["724"]
    var first: PackedVector3Array = north.stairs[1]
    var next: PackedVector3Array = south.stairs[1]
    var north_axis := Vector3(0,0,float(north.north))
    var bypass: float = kit.boarding_geometry().edge+.405
    var first_foot := first[0]-north_axis*.83
    var next_foot := next[0]-north_axis*.83
    var portal: Node3D = city._transfer_portal_for(bryant,fifth)
    return await follow(PackedVector3Array([
        city.body.global_position,
        kit.to_global(Vector3(first[1].x,north.mouth.y,north.mouth.z)),
        kit.to_global(first[1]),
        kit.to_global(first[0]),
        kit.to_global(first_foot),
        kit.to_global(Vector3(bypass,first_foot.y,first_foot.z)),
        kit.to_global(Vector3(bypass,next_foot.y,next_foot.z)),
        kit.to_global(next_foot),
        kit.to_global(next[0]),
        kit.to_global(next[1]),
        kit.to_global(Vector3(next[1].x,south.mouth.y,south.mouth.z)),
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
