extends SceneTree

const West := preload("res://scripts/manhattan/times_square_landmark_west.gd")
const Central := preload("res://scripts/manhattan/times_square_landmark_central.gd")
const East := preload("res://scripts/manhattan/times_square_landmark_east.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, note: String) -> void:
    checks += 1
    if ok: return
    failures += 1
    print("FAIL ",note)

func run() -> void:
    var script_path := "res://scripts/manhattan/landmark_footprints.gd"
    if not ResourceLoader.exists(script_path):
        expect(false,"the sidewalk movement helper exists")
        quit(failures)
        return
    var kit: Script = load(script_path)
    var walls: RefCounted = kit.new()
    var square := PackedVector2Array([Vector2(0,0),Vector2(4,0),Vector2(4,4),Vector2(0,4)])
    expect(walls.constrain(Vector2(-2,2),Vector2(8,2)) == Vector2(8,2),"an empty district changes no movement")
    expect(not walls.add_outline(PackedVector2Array([Vector2.ZERO,Vector2.ONE])), "missing geometry never blocks movement")
    expect(walls.add_outline(square,.26),"the square forms a public street obstruction")
    var direct: Vector2 = walls.constrain(Vector2(-2,2),Vector2(10,2))
    expect(is_equal_approx(direct.y,2.0) and direct.x < -.26 and direct.x > -.28,
        "a long step stops at the wall instead of skipping through")
    var diagonal: Vector2 = walls.constrain(Vector2(-2,1),Vector2(2,3))
    expect(absf(diagonal.y-3.0)<.01 and diagonal.x < -.26 and diagonal.x > -.28,
        "a diagonal step preserves the component parallel to the façade")
    var slide: Vector2 = diagonal
    for i in 12:
        slide = walls.constrain(slide,slide+Vector2(.05,.06))
    expect(slide.y>diagonal.y+.68 and slide.x<-.26,"repeated diagonal input slides without sticking")
    expect(walls.constrain(Vector2(-.28,1),Vector2(-1,1)) == Vector2(-1,1),"the player can back away from the façade")
    expect(walls.constrain(Vector2(1,1),Vector2(.6,1)) == Vector2(.6,1),"a spawn inside can move toward its nearest exit")
    expect(walls.constrain(Vector2(1,1),Vector2(-1,1)) == Vector2(-1,1),"inside spawn can leave without teleporting")
    expect(walls.constrain(Vector2(.2,2),Vector2(1,2)) == Vector2(.2,2),"inside spawn cannot go deeper into the model")
    expect(walls.constrain(Vector2(-1,-1),Vector2(5,-1)) == Vector2(5,-1),"an adjacent sidewalk is untouched")
    expect(walls.constrain(Vector2(-1,2),Vector2(-1,2)) == Vector2(-1,2),"standing still stays still")

    var recessed: RefCounted = kit.new()
    var notch := PackedVector2Array([Vector2(0,0),Vector2(4,0),Vector2(4,4),Vector2(3,4),
        Vector2(3,1),Vector2(1,1),Vector2(1,4),Vector2(0,4)])
    expect(recessed.add_outline(notch,.26),"concave street footprints are supported")
    expect(recessed.constrain(Vector2(2,5),Vector2(2,2)) == Vector2(2,2),"a ground setback remains walkable")
    var recess_end: Vector2 = recessed.constrain(Vector2(2,5),Vector2(2,0))
    expect(recess_end.y>1.26 and recess_end.y<1.28,"the player stops at the recessed wall")
    var back_in: Vector2 = recessed.constrain(Vector2(.25,2),Vector2(3.75,2))
    expect(back_in.x>2.72 and back_in.x<2.74,"leaving one side of a recess does not permit crossing back into the other")
    var reflected := square.duplicate()
    reflected.reverse()
    var other_winding: RefCounted = kit.new()
    expect(other_winding.add_outline(reflected,.26),"either survey polygon winding can be registered")
    var reverse: Vector2 = other_winding.constrain(Vector2(-2,1),Vector2(2,3))
    expect(reverse.distance_to(diagonal)<.01,"winding does not change wall sliding")

    var survey_space := Vector2(2200,-6200)
    var world_ring := PackedVector2Array()
    for point in square: world_ring.append(point+survey_space)
    var tiny_step: RefCounted = kit.new()
    expect(tiny_step.add_outline(world_ring,.26),"the same square at Midtown world coordinates registers")
    var world_stop: Vector2 = tiny_step.constrain(survey_space+Vector2(-.268,1),survey_space+Vector2(-.247,1))
    expect((world_stop-survey_space).x<-.26,"relative precision at Midtown does not disable a short step")
    check_times_square(kit)
    print("Landmark sidewalk movement: %d checks, %d failures." % [checks,failures])
    quit(failures)


func check_times_square(kit: Script) -> void:
    var scene := Node3D.new()
    root.add_child(scene)
    West.build(scene,project,ground_at)
    Central.build(scene,project,ground_at)
    East.build(scene,project,ground_at)
    var walls: RefCounted = kit.new()
    expect(scene.get_child_count()==6,"the six visual landmarks load without a city scene")
    for building: Node3D in scene.get_children():
        expect(walls.add_outline(building.get_meta("footprint_xz"),.26),building.name+" accepts the passenger radius")

    var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_public_entrances.json"))
    var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/city_walk_pins.json"))
    var audited := 0
    for entry: Dictionary in source.entries:
        if entry.complex not in ["609","611"] or entry.kind in ["Easement - Passage","Elevator"]: continue
        expect(saved.has(entry.id),entry.id+" has an archived playable stair approach")
        if not saved.has(entry.id): continue
        var record: Dictionary = saved[entry.id]
        var published := project(entry.lat,entry.lon)
        var at := Vector2(published.x,published.z)
        var outward := Vector2(record.out[0],record.out[2])
        var right := Vector2(outward.y,-outward.x)
        for across: float in [-1.50,-1.0,-.50,0.0,.50,1.0,1.50]:
            var along := at+right*across
            var first := along-outward*float(record.hole_depth)
            var last := along+outward*3.29
            var arrival: Vector2 = walls.constrain(first,last)
            var descent: Vector2 = walls.constrain(last,first)
            expect(arrival.distance_to(last)<.001 and descent.distance_to(first)<.001,
                entry.id+" keeps the entire street approach and stair opening clear")
        audited += 1
    expect(audited==38,"all outdoor public Times Square and Bryant Park records were audited")
    scene.free()


func project(lat: float, lon: float) -> Vector3:
    return Vector3((lon+74.01419)*111320.0*cos(deg_to_rad(40.70078)),0.0,-(lat-40.70078)*111047.0)


func ground_at(_x: float, _z: float) -> float:
    return 12.0
