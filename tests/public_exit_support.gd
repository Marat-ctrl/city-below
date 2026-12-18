extends SceneTree

const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")

var checked := 0
var failed := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checked += 1
    if ok: return
    failed += 1
    printerr(label)

func run() -> void:
    verify_hangers()
    var entrance := PublicExit.new()
    root.add_child(entrance)
    expect(entrance.build(Vector3(0,-4,-55),{"id":"test","lat":40.0,"lon":-73.0,
        "kind":"stair","name":"Exit test","point":Vector3.ZERO},0.0),"synthetic exit builds")
    var deck := entrance.get_node("SchematicStreetLanding") as Node3D
    verify_exit_board(deck)
    await verify_deck_safety(deck)
    entrance.free()
    print("Public exit and passage supports: %d checks, %d failures." % [checked,failed])
    quit(failed)

func verify_hangers() -> void:
    for rise: float in [0.0,4.0]:
        var passage := Passage.new()
        root.add_child(passage)
        passage.build(Vector3.ZERO,Vector3(0,rise,-72),"Exit test")
        var mesh := (passage.get_node("PassageFinishes") as MeshInstance3D).mesh as ArrayMesh
        var floor := rise*(2.84-Passage.LANDING)/(72.0-2.0*Passage.LANDING)
        for side: float in [-1,1]:
            var top := -INF
            var bottom := INF
            for i in mesh.get_surface_count():
                var positions: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
                for at in positions:
                    if absf(at.x-side*.99) < .027 and absf(at.z+2.84) < .032:
                        top = maxf(top,at.y)
                        bottom = minf(bottom,at.y)
            expect(top >= floor+Passage.HEIGHT+.001 and bottom <= floor+2.324+Passage.GUIDE_HEIGHT*.5,
                "Hanger meets sign and soffit on rise %.1f, side %s, span %.3f…%.3f" % [rise,side,bottom,top])
        passage.free()

func verify_exit_board(deck: Node3D) -> void:
    for side: float in [-1,1]:
        var sample := Vector3(side*1.12,.99,PublicExit.DECK_LENGTH-.074)
        var attached := false
        for child in deck.get_children():
            if child is MeshInstance3D:
                var piece := child as MeshInstance3D
                var box := piece.get_aabb()
                if box.has_point(piece.to_local(deck.to_global(sample))):
                    attached = true
                    break
        expect(attached,"EXIT sign has a structural support above rail, side "+str(side))

func verify_deck_safety(deck: Node3D) -> void:
    var body := CharacterBody3D.new()
    body.collision_layer = 0
    body.collision_mask = 1
    body.floor_snap_length = .21
    body.floor_max_angle = deg_to_rad(49)
    root.add_child(body)
    var capsule := CapsuleShape3D.new()
    capsule.height = 1.77
    capsule.radius = .26
    var collision := CollisionShape3D.new()
    collision.shape = capsule
    collision.position.y = .885
    body.add_child(collision)
    body.global_position = deck.to_global(Vector3(0,.026,3.04))
    for tick in 8:
        await physics_frame
        body.velocity = Vector3.DOWN * .5
        body.move_and_slide()
    expect(body.is_on_floor(),"player settles on the supported exit landing")
    body.velocity = Vector3.UP*5.5
    for tick in 68:
        await physics_frame
        var walk := deck.global_basis.z * 3.05
        body.velocity = walk+Vector3.UP*(body.velocity.y-17.0/60.0)
        body.move_and_slide()
    var at := deck.to_local(body.global_position)
    expect(at.y >= -.08 and at.z < PublicExit.DECK_LENGTH,
        "jump cannot escape onto unsupported staged pavement, player at "+str(at))
    body.free()
