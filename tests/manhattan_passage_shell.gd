extends SceneTree

const Corridor := preload("res://scripts/manhattan/transfer_kit.gd")
const StairExit := preload("res://scripts/manhattan/public_exit.gd")

var misses := 0
var fired := 0
var cap_misses := 0
var exterior_misses := 0
var floor_misses := 0
var roof_misses := 0
var wall_misses := 0
var checks := 0

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    for index in 4:
        var passage := Corridor.new()
        world.add_child(passage)
        passage.position = Vector3(-4500+index*430,0,-2600)
        var start := passage.position+Vector3(0,-32,0)
        var end := passage.position+Vector3(2+index*19,-32+index*5,28+index*3)
        var public_order := {"alignment":"documented_order","source":"fixture"} if index in [1,2] else {}
        var pair := ["142","R27"] if index == 1 else ["723","631"]
        passage.build(start,end,"Fixture","tile_bands",Vector3.ZERO,Vector3.ZERO,public_order,pair[0],pair[1])
        await _audit(passage,passage.walk_points(),false)
        world.remove_child(passage)
        passage.queue_free()
    for index in 4:
        var entrance := StairExit.new()
        world.add_child(entrance)
        entrance.position = Vector3(-4500-index*480,0,-2600)
        var start := entrance.position+Vector3(0,-18-index*3,0)
        var end := entrance.position+Vector3(43+index*15,-1,29+index*9)
        assert(entrance.build(start,{"lat":40.0,"lon":-73.0,"kind":"stair","point":end},end.y))
        var passage := entrance.get_node("SchematicPublicPassage") as Node3D
        await _audit(passage,passage.walk_points(),true)
        world.remove_child(entrance)
        entrance.queue_free()
    print("Roof %d, walls %d" % [roof_misses,wall_misses])
    print("Visible shell audit %d rays; %d shell escapes (%d endcaps, %d floors), %d exterior apertures obstructed out of %d checks" %
        [fired,misses,cap_misses,floor_misses,exterior_misses,checks])
    quit(0 if misses == 0 and exterior_misses == 0 else 1)

func _audit(passage: Node3D, path: PackedVector3Array, open_air: bool) -> void:
    var shell := passage.get_node("PassageFinishes") as MeshInstance3D
    var solid := StaticBody3D.new()
    solid.collision_layer=4
    solid.collision_mask=0
    var shape := CollisionShape3D.new()
    shape.shape=shell.mesh.create_trimesh_shape()
    shape.shape.backface_collision=true
    solid.add_child(shape)
    shell.add_child(solid)
    await physics_frame
    await physics_frame
    var state := passage.get_world_3d().direct_space_state
    for i in range(1,path.size()):
        var a := path[i-1]
        var b := path[i]
        var direction := Vector3(b.x-a.x,0,b.z-a.z).normalized()
        var right := Vector3.UP.cross(direction)
        if direction.length_squared()<.001:
            continue
        for phase in [.025,.110,.25,.5,.75,.89,.975]:
            var p := a.lerp(b,phase)
            for across in [-1.22,-.73,0,.73,1.22]:
                var feet: Vector3 = p+right*across
                _shot(state,feet+Vector3.UP*.26,feet+Vector3.DOWN*.41,"floor")
                _shot(state,feet+Vector3.UP*1.65,feet+Vector3.UP*3.16,"roof")
            var eye := p+Vector3.UP*1.65
            for side in [-1.,1.]:
                for tilt in [-.2,0.0,.2]:
                    var offset: Vector3 = right*side*420.0+Vector3.UP*tilt
                    _shot(state,eye,eye+offset,"wall")
    for tip in [0,path.size()-1]:
        var toward := path[1]-path[0] if tip==0 else path[-2]-path[-1]
        var flat := Vector3(toward.x,0,toward.z).normalized()
        var right := Vector3.UP.cross(flat)
        for lateral in [-1.238,-.83,-.45,0.0,.45,.83,1.238]:
            for h in [.24,.71,1.31,1.74,2.29,2.58]:
                var from: Vector3 = path[tip]+flat*.095+Vector3.UP*h+right*lateral
                if tip==path.size()-1 and open_air:
                    checks+=1
                    if not _ray(state,from,from-flat*1.6).is_empty():
                        exterior_misses+=1
                else:
                    _shot(state,from,from-flat*1.6,"cap")

func _shot(state: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, kind: String) -> void:
    fired+=1
    if not _ray(state,from,to).is_empty():
        return
    if kind == "roof": roof_misses+=1
    if kind == "wall": wall_misses+=1
    if kind == "cap": cap_misses+=1
    if kind == "floor": floor_misses+=1
    misses+=1

func _ray(state: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
    return state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,4))
