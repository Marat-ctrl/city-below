extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Fixture := {
    "707":["row-5ccj_9qhs~7u4s","row-7e83.qs4v.6va5"],
    "D31":["row-cdye.6pqy~9itm","row-yyiv~uu7f_mysk"],
    "R01":["row-88ev~zcn3-ygpr","row-h99f.w9ez-shfm"],
    "137":["row-35vg_zqky_6hfy","row-euar.p5kn.k2b2"],
    "138":["row-ma73~3htz.pk28","row-hfs7_e66a~57ic"],
    "R44":["row-iacz~84r4-bvwj","row-jpax.m8nk-za9j"],
    "250":["row-ivhg.a8in~ygab","row-ibx9-63bq_8k3a"],
    "A32":["row-6k7m.wrf3_h74n","row-fvyv_632d_b3sr"],
    "420":["row-fjn7.seie~xpcm","row-edw6_mqhr-krcs"],
}
const MouthBounds := preload("res://scripts/manhattan/street_mouth_bounds.gd")
const SHARED_ROWS := ["row-6r6i.rw97-3wvz","row-kk65.wqah.knab"]

var checks := 0
var failures := 0
var city: Node3D


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, note: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        printerr("FAIL ",note)


func open_mouth(row: String) -> Node3D:
    for gate: Node3D in city._street_links.values():
        if gate.get_meta("official_id","")==row: return gate
    return null


func peek_depth(gate: Node3D) -> float:
    var passage := gate.get_node_or_null("PublicStreetPassage")
    var route: PackedVector3Array = gate.walk_points()
    var throat := route[-3]
    var direction: Vector3 = gate.street_out()
    var distance := 0.0
    for child in passage.get_children():
        if not child is MeshInstance3D or not child.visible: continue
        var bounds: AABB = child.get_aabb()
        for x: float in [bounds.position.x,bounds.end.x]:
            for z: float in [bounds.position.z,bounds.end.z]:
                var corner: Vector3 = child.to_global(Vector3(x,0,z))
                distance = maxf(distance,(throat-corner).dot(direction))
    return distance


func run() -> void:
    city = Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var official := {}
    for row: Dictionary in city.evidence.entries:
        official[String(row.id)] = row
    expect(SHARED_ROWS.all(func(id: String) -> bool: return official.has(id)),
        "official shared entrance aliases remain in evidence")
    var indexed := {}
    for cell: Array in city._street_index.values():
        for pair: Array in cell:
            indexed[pair[1].id] = true
    expect(not SHARED_ROWS.all(func(id: String) -> bool: return indexed.has(id)),
        "one physical doorway is not indexed twice")
    for station: String in Fixture:
        var index: int = city.by_id[station]
        var loaded: Array[Node3D] = []
        for row: String in Fixture[station]:
            var listed: Dictionary = official[row]
            var at: Vector3 = city.project(listed.lat,listed.lon)
            if not city._load_nearby_mouth(index,row):
                expect(not city.borough_map._walkable_entrance_ids.has(row)
                    or city.StreetBuilder.saved_position(row).get("offset_m",0.0)<.075,
                    row+" does not mark a displaced archive pin as playable")
                continue
            var gate := open_mouth(row)
            expect(gate!=null,row+" has a specific doorway")
            if gate==null: continue
            var p: Vector3 = gate.street_position()
            expect(Vector2(p.x,p.z).distance_to(Vector2(at.x,at.z))<.075,
                row+" remains on its own MTA pin")
            loaded.append(gate)
        if station in ["137","138","250","A32","420"]:
            expect(loaded.size()==2,station+" retains distinct published entrances")
        if loaded.size()==2:
            var a: Vector3 = loaded[0].street_position()
            var b: Vector3 = loaded[1].street_position()
            expect(Vector2(a.x,a.z).distance_to(Vector2(b.x,b.z))>1.0 and not MouthBounds.between(loaded[0],loaded[1]),
                station+" keeps both physical openings separate")
    var duplicate := Fixture["137"][0] as String
    var before: int = city._street_links.size()
    city._load_nearby_mouth(city.by_id["137"],duplicate)
    expect(city._street_links.size()==before,"loading an existing official ID cannot duplicate a gate")
    var gate := open_mouth(Fixture["138"][0])
    expect(gate!=null,"physical Cortlandt stair still exists")
    if gate!=null:
        city.body.global_position = gate.street_position()+gate.street_out()*2.03+Vector3.UP*.026
        city._enable_city_street()
        var outer := gate.get_node_or_null("StreetEntranceMouth") as Node3D
        expect(outer!=null and outer.visible,"the Cortlandt entrance stays visible from the sidewalk")
        expect(peek_depth(gate)>2.5,"the Cortlandt liner remains visible beyond the open flight")
        var closed_parts := 0
        for entrance: Node3D in city._street_links.values():
            var passage := entrance.get_node_or_null("PublicStreetPassage")
            if passage==null or "enclosed_parts" not in passage: continue
            var interior: Array = passage.enclosed_parts
            if interior.is_empty(): continue
            closed_parts += interior.size()
            expect(interior.all(func(part: Node3D) -> bool: return not part.visible),
                String(entrance.get_meta("official_id"))+" hides the part beyond the visible turns")
        expect(closed_parts>0,"at least one bent passage has a hidden, far interior")
    for row: String in Fixture["420"]:
        var bowling := open_mouth(row)
        expect(bowling!=null and peek_depth(bowling)>2.5,
            row+" retains a lower lining instead of sky when seen from above")
    print("Street mouth placements: %d checks, %d failures." % [checks,failures])
    quit(failures)
