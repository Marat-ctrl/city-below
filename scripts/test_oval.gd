extends Node3D

const STRAIGHT := 82.0
const RADIUS := 28.0
const ARC := PI * RADIUS
const GAUGE := 1.435

func loop_length() -> float:
    return 2.0 * (STRAIGHT + ARC)

func sample(meters: float) -> Vector3:
    var s := fposmod(meters, loop_length())
    var end := STRAIGHT * 0.5
    if s < STRAIGHT:
        return Vector3(0, 0, s - end)
    s -= STRAIGHT
    if s < ARC:
        var angle := s / RADIUS
        return Vector3(RADIUS * (cos(angle) - 1.0), 0, end + RADIUS * sin(angle))
    s -= ARC
    if s < STRAIGHT:
        return Vector3(-2.0 * RADIUS, 0, end - s)
    var angle := (s - STRAIGHT) / RADIUS
    return Vector3(-RADIUS * (1.0 + cos(angle)), 0, -end - RADIUS * sin(angle))

func tangent(meters: float) -> Vector3:
    return (sample(meters + 0.1) - sample(meters - 0.1)).normalized()

func build(platform_start: float, platform_end: float) -> void:
    _ribbon("Ballast", 0.0, 3.25, 0.002, 0.018, Color(0.22, 0.23, 0.25), 0.0)
    var rail_center := GAUGE * 0.5 + 0.035
    _ribbon("LeftRail", -rail_center, 0.07, 0.045, 0.09, Color(0.51, 0.53, 0.55), 0.6)
    _ribbon("RightRail", rail_center, 0.07, 0.045, 0.09, Color(0.51, 0.53, 0.55), 0.6)
    _sleepers()
    _platform(platform_start, platform_end)

func _right(meters: float) -> Vector3:
    return Vector3.UP.cross(tangent(meters))

func _ribbon(label: String, offset: float, width: float, low: float, high: float, color: Color, metal: float) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count := ceili(loop_length() / 0.50)
    for i in count:
        var a := float(i) * loop_length() / count
        var b := float(i + 1) * loop_length() / count
        var ra := _right(a)
        var rb := _right(b)
        var p := sample(a) + offset * ra
        var q := sample(b) + offset * rb
        var left_a := p - ra * width * 0.5
        var right_a := p + ra * width * 0.5
        var left_b := q - rb * width * 0.5
        var right_b := q + rb * width * 0.5
        _quad(surface, left_a + Vector3.UP * high, left_b + Vector3.UP * high, right_b + Vector3.UP * high, right_a + Vector3.UP * high, Vector3.UP)
        _quad(surface, left_a + Vector3.UP * low, left_b + Vector3.UP * low, left_b + Vector3.UP * high, left_a + Vector3.UP * high, -ra)
        _quad(surface, right_a + Vector3.UP * high, right_b + Vector3.UP * high, right_b + Vector3.UP * low, right_a + Vector3.UP * low, ra)
    var mesh := MeshInstance3D.new()
    mesh.name = label
    mesh.mesh = surface.commit()
    mesh.material_override = _material(color, metal)
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mesh)

func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
    for vertex in [a, c, b, a, d, c]:
        surface.set_normal(normal)
        surface.add_vertex(vertex)

func _material(color: Color, metal: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.metallic = metal
    mat.roughness = 0.52 if metal > 0.0 else 0.87
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    return mat

func _sleepers() -> void:
    var box := BoxMesh.new()
    box.size = Vector3(2.42, 0.038, 0.22)
    box.material = _material(Color(0.25, 0.19, 0.15), 0.0)
    var instances := MultiMesh.new()
    instances.transform_format = MultiMesh.TRANSFORM_3D
    instances.mesh = box
    instances.instance_count = floori(loop_length() / 0.72)
    for i in instances.instance_count:
        var s := i * loop_length() / instances.instance_count
        var forward := tangent(s)
        var pose := Basis(Vector3.UP.cross(forward), Vector3.UP, forward)
        instances.set_instance_transform(i, Transform3D(pose, sample(s) + Vector3.UP * 0.027))
    var sleepers := MultiMeshInstance3D.new()
    sleepers.name = "Sleepers"
    sleepers.multimesh = instances
    sleepers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(sleepers)

func _platform(start: float, end: float) -> void:
    var base := StaticBody3D.new()
    base.name = "BoardingPlatform"
    add_child(base)
    var length := end - start
    base.position = Vector3(3.21, 0.62, (start + end) * 0.5)
    var size := Vector3(3.62, 1.24, length)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    base.add_child(collision)
    _platform_box(base, Vector3.ZERO, size, Color(0.30, 0.31, 0.33))
    _platform_box(base, Vector3(-1.61, 0.623, 0.0), Vector3(0.35, 0.006, length), Color(0.88, 0.64, 0.14))

func _platform_box(body: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
    var box := BoxMesh.new()
    box.size = size
    box.material = _material(color, 0.0)
    var piece := MeshInstance3D.new()
    piece.mesh = box
    body.add_child(piece)
    piece.position = at
