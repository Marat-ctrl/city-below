extends SceneTree

const Tracks := preload("res://scripts/manhattan/network_tracks.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ", label)


func run() -> void:
    var track := Tracks.new()
    root.add_child(track)
    var path: Array = [[0,-161],[0,223]]
    var ground := func(at: Vector2) -> float:
        if at.y >= 146.0: return NAN
        return 2.0 if at.y >= 106.0 else 8.0
    var clears := func(at: Vector3) -> bool:
        return absf(at.z) > 40.0
    if track.has_method("configure_enclosures"):
        track.call("configure_enclosures",ground,clears)
    track.build([{"id":"1","paths":[path]}],
        func(x: float, z: float) -> Vector3: return Vector3(x,0,z),Callable(),Callable(),
        Callable(),Callable(),Callable(),true)
    expect(track.find_children("Tunnel lining","MeshInstance3D",true,false).is_empty(),
        "linings are allocated by the existing stream")
    track.stream_view(Vector3.ZERO,20)
    var shells := track.find_children("Tunnel lining","MeshInstance3D",true,false)
    expect(shells.size() >= 2,"covered track has linings")
    var points := 0
    for instance: MeshInstance3D in shells:
        expect(instance.mesh.get_surface_count() == 1,"one lining draw per existing loaded cell")
        expect(instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no shadow casters")
        expect(instance.get_child_count() == 0,"no shell collision bodies")
        var arrays := instance.mesh.surface_get_arrays(0)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        for local in vertices:
            var at := instance.to_global(local)
            expect(absf(at.z) > 39.9,"station envelope stays open")
            expect(at.z < 106.1,"open or unknown cover remains unmodeled")
            expect(absf(at.x) <= 3.63,"close-fitting two-track lining")
            points += 1
    expect(points > 48,"solid walls, roof, and floor per covered span")
    track.stream_view(Vector3(7800,0,7800),20)
    expect(track.find_children("Tunnel lining","MeshInstance3D",true,false).is_empty(),"linings evict with chunks")
    track.free()
    print("Tunnel shells: %d checks, %d failures." % [checks,failures])
    quit(failures)
