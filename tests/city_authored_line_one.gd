extends SceneTree

const ADAPTER := "res://scripts/manhattan/authored_line_one.gd"

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)

func run() -> void:
    if not ResourceLoader.exists(ADAPTER):
        expect(false,"exact station asset adapter is available")
        finish()
        return
    var kit := load(ADAPTER) as Script
    for id in ["139","142"]:
        var station := kit.new() as Node3D
        station.transform = Transform3D(Basis(Vector3.UP,.27),Vector3(142,-10,-800))
        root.add_child(station)
        station.call("build",{"id":id,"name":"Fixture","routes":["1"]},{})
        await physics_frame
        await physics_frame
        var model := station.find_child("Model",true,false)
        expect(model != null and model.find_children("*","MeshInstance3D",true,false).size()>550,
            id+" exact imported legacy detailed geometry")
        var detail := station.find_child("GEO-Platform structure*",true,false) as MeshInstance3D
        var has_finish := false
        if detail != null:
            for surface in detail.mesh.get_surface_count():
                has_finish = has_finish or detail.get_surface_override_material(surface) is ShaderMaterial
        expect(has_finish,id+" authored station material overrides")
        var data: Dictionary = station.call("boarding_geometry")
        var to_local_floor: Callable = data.to_coordinates
        var to_world_floor: Callable = data.from_coordinates
        var x := 2.95 if id=="142" else 4.11
        for z: float in [-72,-35,31,69]:
            var local := Vector3(x,data.floor_y,z)
            var world: Vector3 = to_world_floor.call(local)
            expect((to_local_floor.call(world) as Vector3).distance_to(local)<.00015,id+" reversible authored platform coordinates")
            var query := PhysicsRayQueryParameters3D.create(world+Vector3.UP*.43,world+Vector3.DOWN*.49,1)
            var hit := root.world_3d.direct_space_state.intersect_ray(query)
            expect(not hit.is_empty() and absf(hit.position.y-world.y)<.06,id+" deck collider at authored height")
        var mouths: Array = station.call("street_mouths")
        expect(mouths.size()==(6 if id=="139" else 4),id+" actual modeled stair exits exposed")
        for mouth: Dictionary in mouths:
            expect(mouth.at.is_finite() and is_equal_approx(mouth.outward.length(),1.0),id+" finite exact stair lip")
        var first: Node3D = station.find_child("GEO-Plaza*",true,false)
        expect(first == null,id+" old multi-km backdrop cannot float above the actual city")
        station.free()
    finish()

func finish() -> void:
    print("Authored Line 1 stations: %d checks, %d failures." % [checks,failures])
    quit(failures)
