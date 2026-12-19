extends SceneTree

var failures := 0
var count := 0
var samples := 0
const CORRIDORS := [
    "127|725", "127|902", "127|A27", "127|R16", "725|R16", "725|A27", "902|R16", "724|D16", "902|D16",
]

func _initialize() -> void: run.call_deferred()

func run() -> void:
    Engine.max_fps = 30
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    for i: int in scene.neighbors:
        for j: int in scene.available_transfers(i):
            if i==j: continue
            var ids := [String(scene.stops[i].id), String(scene.stops[j].id)]
            ids.sort()
            if "|".join(ids) not in CORRIDORS: continue
            count += 1
            var pair := "%s-%s" % [scene.stops[i].id,scene.stops[j].id]
            scene.select_station(i)
            var key := Vector2i(i,j)
            if not scene._world_transfer_paths.has(key):
                print("Missing ",pair," ",scene._landing(scene.station_nodes[i]),scene._landing(scene.station_nodes[j]))
                failures += 1
                continue
            var path: PackedVector3Array = scene._world_transfer_paths[key]
            var reverse: PackedVector3Array = scene._world_transfer_paths[Vector2i(j,i)].duplicate()
            reverse.reverse()
            assert(path==reverse)
            var portal: Node3D = scene._transfer_portal_for(i,j)
            scene.body.global_position = portal.trigger_point()+Vector3.UP*.025
            scene.body.velocity = Vector3.ZERO
            var before: Vector3 = scene.body.global_position
            if not scene.start_transfer(j) or scene.body.global_position!=before:
                print("Failed start ",pair)
                failures += 1
                continue
            if scene.transfer_layouts.get(key)=="shared_platform":
                assert(scene.current_index==j)
                continue
            var route: PackedVector3Array = scene.active_passage.walk_points()
            route.insert(0,path[0]-portal.approach_direction()*.70)
            route.append(path[-1]-scene._transfer_portal_for(j,i).approach_direction()*.70)
            await physics_frame
            await physics_frame
            var space := root.world_3d.direct_space_state
            var broken := false
            for k in range(1,route.size()):
                var a := route[k-1]
                var b := route[k]
                scene._stream_transfer_halls(a.lerp(b,.5))
                var steps := maxi(1,ceili(a.distance_to(b)/.6))
                for n in steps:
                    var pos := a.lerp(b,float(n)/steps)
                    samples += 1
                    var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
                        pos+Vector3.UP*.25,pos-Vector3.UP*.25,1,[scene.body.get_rid()]))
                    if floor_hit.is_empty():
                        print("Gap ",pair," ",pos," leg ",k," ",a,b," fraction ",float(n)/steps)
                        broken = true
                        break
                if broken: break
                for y: float in [.55,1.66]:
                    var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
                        a+Vector3.UP*y,b+Vector3.UP*y,1,[scene.body.get_rid()]))
                    if not hit.is_empty():
                        print("Block ",pair," ",hit.collider.get_path()," ",hit.position," segment ",k," / ",route.size())
                        broken = true
                        break
                if broken: break
            scene._stream_transfer_halls(before)
            if not broken:
                await physics_frame
                broken = not walk(scene,route,pair) or scene.current_index!=j or is_instance_valid(scene.active_passage)
            if broken:
                print("Failed traversal ",pair)
                failures += 1
            if count % 10 == 0: print("Checked ",count," pairs")
    if count != CORRIDORS.size() * 2 or samples < 500: failures += 1
    print("Times Square paid transfers: ", count, " directions, ", samples, " floor samples, ", failures, " failures.")
    quit(failures)

# Run the game's actual movement and seam handling, batching physics steps
# within the same tick so the test need not wait for hours of real time.
func walk(scene: Node3D, route: PackedVector3Array, pair: String) -> bool:
    # Begin just past the selector. The first two samples cover the approach.
    for k in range(2,route.size()):
        if k==2 and scene.body.global_position.distance_to(route[k])<.45: continue
        var limit := ceili(scene.body.global_position.distance_to(route[k])*17)+30
        for tick in limit:
            var before: Vector3 = scene.body.global_position
            var motion := route[k]-before
            motion.y = 0.0
            if motion.length()<.10: break
            scene.body.global_rotation.y = atan2(-motion.x,-motion.z)
            scene.walk_step(1./60,Vector2(0,-1),false,true)
            if tick==limit-1 or before.distance_to(scene.body.global_position)>.24:
                print("Blocked or jumped ",pair," leg ",k," at ",before," aiming for ",route[k]," delta ",scene.body.global_position-before," ticks ",tick,"/",limit)
                return false
    return true
