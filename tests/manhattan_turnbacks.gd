extends SceneTree
## Exercises the actual Manhattan scene and long-lived public train snapshot IDs.

const SCENE := preload("res://scenes/manhattan_preview.tscn")
const KEEP := {"1":"142","7X":"726","GS":"902"}
const STEP_SECONDS := 2.0
const SAMPLES := 2500
const MAX_STEP_METRES := 38.0

var checks := 0
var failures := 0

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var preview := SCENE.instantiate()
    root.add_child(preview)
    if not preview.get("network_built"):
        await preview.network_ready
    preview.set_process(false)
    preview.set_physics_process(false)
    var service = preview.traffic
    var previous := {}
    var terminal_dwells := {}
    var signed_pairs := {}
    var wrong_way_moves := {}
    var jumped := {}
    var turnover_coverage := {}
    var samples_by_route := {}
    var worst := {}
    for tick in SAMPLES:
        var active := {}
        for row: Dictionary in service.map_snapshot(false):
            var route := String(row["route"])
            if not KEEP.has(route):
                continue
            var id := String(row["id"])
            var direction := int(row["direction"])
            var center := _map_point(preview,row)
            var prior: Dictionary = previous.get(id,{})
            if active.has(id):
                wrong_way_moves["duplicate-"+id] = true
            active[id]=true
            var previous_signs: int = signed_pairs.get(id,0)
            signed_pairs[id] = previous_signs | (1 if direction<0 else 2)
            samples_by_route[route] = int(samples_by_route.get(route,0))+1
            if row.get("station_id","") == KEEP[route] and bool(row.get("dwell",false)) and absf(row.get("speed",0.0)) < .001:
                terminal_dwells[route]=true
            if bool(row.get("turnaround",false)):
                turnover_coverage[route]=true
            if not prior.is_empty():
                var displacement := center.distance_to(prior["center"])
                worst[route]=maxf(worst.get(route,0.0),displacement)
                if not center.is_finite() or displacement > MAX_STEP_METRES:
                    jumped[id] = ["%s %s→%s" % [route,prior["tick"],tick],displacement]
                if direction != prior["direction"]:
                    if displacement > 9.0 or maxf(float(row["speed"]),prior["speed"]) > 3.0:
                        wrong_way_moves[id] = true
            previous[id] = {"center":center,"direction":direction,"tick":tick,"speed":float(row["speed"])}
        service.advance(STEP_SECONDS)
    for route: String in KEEP:
        var reversed := 0
        for id: String in signed_pairs:
            if id.begins_with(route+":") and signed_pairs[id] == 3:
                reversed += 1
        _expect(int(samples_by_route.get(route,0)) >= roundi(.8*SAMPLES),"service %s remains represented apart from off-map layover" % route)
        _expect(terminal_dwells.has(route),"service %s dwells at documented in-scene terminal %s" % [route,KEEP[route]])
        _expect(reversed > 0,"a persistent train ID reverses on %s, rather than disappearing and respawning" % route)
        _expect(turnover_coverage.has(route),"service %s publishes the turnaround state" % route)
        print("%s: %d persistent train reversals, %.2f m largest map step." % [route,reversed,worst.get(route,0.0)])
    _expect(jumped.is_empty(),"no train marker jumps above line-speed allowance: %s" % str(jumped))
    _expect(wrong_way_moves.is_empty(),"reversal occurs nearly stationary at the same geographic point: %s" % str(wrong_way_moves))
    print("Manhattan turnback service: %d cases, %d checks, %d failures." % [KEEP.size(),checks,failures])
    preview.queue_free()
    await process_frame
    quit(0 if failures == 0 else 1)

func _map_point(preview: Node, row: Dictionary) -> Vector3:
    return preview.project(float(row["lat"]),float(row["lon"]))

func _expect(ok: bool, description: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",description)
