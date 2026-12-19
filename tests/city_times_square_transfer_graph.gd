extends SceneTree

const HUB := ["127", "725", "902", "A27", "R16", "D16", "724"]
const LINKS := [
    "127|725", "127|902", "127|A27", "127|R16", "725|R16", "725|A27", "902|R16", "724|D16", "902|D16",
]

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(value: bool, message: String) -> void:
    if value: return
    failures += 1
    print("FAIL ", message)

func run() -> void:
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built:
        await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    scene.select_station(scene.by_id["127"])
    var counted := 0
    for a: String in HUB:
        for b: String in HUB:
            if a >= b: continue
            var from: int = scene.by_id[a]
            var to: int = scene.by_id[b]
            var key := a + "|" + b
            var edge: bool = to in scene.available_transfers(from)
            var wanted: bool = key in LINKS
            expect(edge == wanted, key + (" missing" if wanted else " unsupported direct corridor"))
            var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(from, to), PackedVector3Array())
            expect((path.size() >= 4) == wanted, key + " physical path does not match public graph")
            if not wanted or path.size() < 4: continue
            var entry: Node3D = scene._transfer_portal_for(from,to)
            var exit: Node3D = scene._transfer_portal_for(to,from)
            expect(entry.global_position.distance_to(path[0])<.02 and exit.global_position.distance_to(path[-1])<.02,
                key+" joins the signed landings")
            if a=="127":
                expect((entry==scene._times_upper_portal)==(b in ["902","R16"]),key+" uses its assigned mezzanine")
            if b=="R16" or a=="725":
                for point in path:
                    expect(point.y>=minf(path[0].y,path[-1].y)-4.5,key+" avoids a deep bypass")
            var backward: PackedVector3Array = scene._world_transfer_paths[Vector2i(to, from)].duplicate()
            backward.reverse()
            expect(path == backward, key + " cannot be walked both ways")
            counted += 1
    print("Times Square public graph: ", counted, " corridors / ", failures, " failures")
    quit(failures)
