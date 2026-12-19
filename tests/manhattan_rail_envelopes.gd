extends SceneTree

const SCENE := preload("res://scenes/manhattan_preview.tscn")
const TRACKS := preload("res://scripts/manhattan/network_tracks.gd")
const TEST_CUTS := 41
const DECK_COVERAGE := .98
const HEAD_CENTER := .752425
const MAX_RAIL_DRIFT := .24
const MAX_RAIL_GRADE := .24
const MIN_DECK_CLEARANCE := .245

var passes := 0
var problems := 0


func _initialize() -> void:
    _audit.call_deferred()


func _audit() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built:
        await scene.network_ready
    var profile_sampled := _nonlinear_grade_at_midpoint()
    var failures := {"unsupported": 0, "horizontal": 0, "vertical": 0, "deck": 0}
    for index: int in scene.stops.size():
        scene.select_station(index)
        var station: Node3D = scene.station_nodes[index]
        var form := String(station.get_meta("station_form"))
        var half := float(station.get_meta("platform_length_m")) * .5
        var offset := 3.75 if form == "island" else 1.905
        var cuts := PackedFloat64Array()
        var heads: Array[Array] = []
        for division in TEST_CUTS:
            var fraction := (float(division)/(TEST_CUTS-1)-.5)*DECK_COVERAGE
            cuts.append(2.0 * half * fraction)
            heads.append([])
        _rail_cross_sections(scene.track_mesh, station, cuts, heads)
        var decks := _deck_edges(station, half)
        var station_failures := PackedStringArray()
        for cut: int in cuts.size():
            var narrowest_gap := INF
            for head: Vector2 in heads[cut]:
                if absf(head.y) > .35: continue
                for deck: Vector2 in decks:
                    var signed_gap := maxf(deck.x-head.x, head.x-deck.y)
                    narrowest_gap = minf(narrowest_gap, signed_gap)
            if narrowest_gap < MIN_DECK_CLEARANCE:
                failures.deck += 1
                station_failures.append("%+.1f deck %+.3f" % [cuts[cut],narrowest_gap])
            var covered := true
            for side: int in [-1,1]:
                for rail: int in [-1,1]:
                    var expected := side*offset + rail*HEAD_CENTER
                    var best := Vector2(INF,INF)
                    var cost := INF
                    for head: Vector2 in heads[cut]:
                        var dx := absf(head.x-expected)
                        var dy := absf(head.y)
                        var error := dx + dy * .5
                        if error < cost:
                            cost = error
                            best = Vector2(dx,dy)
                    if not best.is_finite() or best.x > .40:
                        failures.unsupported += 1
                        station_failures.append("%+.1f missing x=%+.2f" % [cuts[cut],expected])
                        covered = false
                    elif best.x > MAX_RAIL_DRIFT:
                        failures.horizontal += 1
                        station_failures.append("%+.1f drift %.3f" % [cuts[cut],best.x])
                        covered = false
                    elif best.y > MAX_RAIL_GRADE:
                        failures.vertical += 1
                        station_failures.append("%+.1f grade %.3f" % [cuts[cut],best.y])
                        covered = false
            if covered and narrowest_gap >= MIN_DECK_CLEARANCE and not decks.is_empty():
                passes += 1
            else:
                problems += 1
        if not station_failures.is_empty():
            print("RAIL ", scene.stops[index].id, " ", scene.stops[index].preview_route, " ",
                form, " ", scene.stops[index].name, ": ", "; ".join(station_failures))
        await process_frame
    print("Rail deck envelope: %d stations; %d/%d clear platform sections. Failures: %s." %
        [scene.stops.size(),passes,passes+problems,failures])
    scene.queue_free()
    await process_frame
    quit(1 if problems != 0 or not profile_sampled else 0)


func _nonlinear_grade_at_midpoint() -> bool:
    var rail := TRACKS.new()
    var origin := Node3D.new()
    root.add_child(rail)
    root.add_child(origin)
    rail.build([{"id": "1", "paths": [[[-60.0, 0.0], [60.0, 0.0]]]}],
        func (lat: float, lon: float) -> Vector3: return Vector3(lon,0.0,lat),
        func (lat: float, _lon: float, _route: String) -> float: return 2.0 * (1.0 - pow(lat / 60.0, 2.0)))
    var heads: Array[Array] = [[]]
    _rail_cross_sections(rail,origin,PackedFloat64Array([0.0]),heads)
    var head_height := -INF
    for head: Vector2 in heads[0]:
        head_height = maxf(head_height,head.y)
    rail.queue_free()
    origin.queue_free()
    if absf(head_height - 2.0) < .01: return true
    print("RAIL grade is only sampled at the sparse source vertices; midpoint y=%.3f, expected 2m." % head_height)
    return false


func _deck_edges(station: Node3D, half: float) -> Array[Vector2]:
    var slabs: Array[Vector2] = []
    for node: Node in station.find_children("*", "CollisionShape3D", true, false):
        var shape := (node as CollisionShape3D).shape as BoxShape3D
        if not shape or absf(shape.size.z - 2.0*half) > .1: continue
        var center := station.to_local((node as Node3D).global_position)
        if absf(center.y + shape.size.y*.5 - 1.0922) > .02: continue
        slabs.append(Vector2(center.x-shape.size.x*.5,center.x+shape.size.x*.5))
    return slabs


func _rail_cross_sections(tracks: Node3D, station: Node3D, cuts: PackedFloat64Array, heads: Array[Array]) -> void:
    var inverse := station.global_transform.affine_inverse()
    for chunk: Node3D in tracks.get_node("RailCorridors").get_children():
        if Vector2(station.global_position.x-chunk.global_position.x,
            station.global_position.z-chunk.global_position.z).length() > 190.0: continue
        var node := chunk.get_node("Rail profile") as MeshInstance3D
        var to_station := inverse * node.global_transform
        for surface in node.mesh.get_surface_count():
            if node.mesh.surface_get_material(surface) != tracks._palette.running: continue
            var arrays := node.mesh.surface_get_arrays(surface)
            var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
            var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            var local := PackedVector3Array()
            local.resize(positions.size())
            for i: int in positions.size(): local[i] = to_station*positions[i]
            for i: int in range(0, indices.size(), 3):
                if normals[indices[i]].y < .99: continue
                var a := local[indices[i]]
                var b := local[indices[i+1]]
                var c := local[indices[i+2]]
                if maxf(a.y,maxf(b.y,c.y)) < -3.0 or minf(a.y,minf(b.y,c.y)) > 3.0: continue
                if maxf(a.x,maxf(b.x,c.x)) < -10.0 or minf(a.x,minf(b.x,c.x)) > 10.0: continue
                var first := cuts.bsearch(minf(a.z,minf(b.z,c.z)))
                var last := cuts.bsearch(maxf(a.z,maxf(b.z,c.z)),false)
                for cut: int in range(first,last):
                    _collect_edge(a,b,cuts[cut],heads[cut])
                    _collect_edge(b,c,cuts[cut],heads[cut])
                    _collect_edge(c,a,cuts[cut],heads[cut])


func _collect_edge(from: Vector3, to: Vector3, cut: float, heads: Array) -> void:
    if absf(from.z-to.z) < .00001 or (from.z-cut)*(to.z-cut) > 0.0: return
    var p := from.lerp(to,(cut-from.z)/(to.z-from.z))
    if absf(p.x) < 10.0:
        heads.append(Vector2(p.x,p.y))
