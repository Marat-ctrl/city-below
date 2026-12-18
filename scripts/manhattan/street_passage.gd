extends "res://scripts/manhattan/transfer_kit.gd"
## Stairs can rise more steeply than the default walking ramp. Preserve the
## full turn and self-intersection checks in the shared passage planner.
var steps := false
var enclosed_parts: Array[Node3D] = []


func set_enclosed_visible(enabled: bool) -> void:
    for part: Node3D in enclosed_parts:
        part.visible = enabled
        part.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED


func _capture_enclosed() -> void:
    for part in get_children():
        if part is Node3D: enclosed_parts.append(part)

func _usable_route_length(path: PackedVector3Array) -> float:
    var length := super._usable_route_length(path)
    return length * (MAX_FLIGHT_GRADE / GRADE) if steps else length


func build_straight_stair(station: Vector3, street: Vector3, street_out: Vector3,
        keepouts: Array, rail_blocked: Callable) -> float:
    _world_origin = global_position
    var base := station-_world_origin
    var threshold := street-_world_origin
    var run := (threshold-base).dot(street_out)
    var rise := threshold.y-base.y
    var sill := threshold-street_out*.85
    var first_step := sill-street_out*(rise/.465)
    first_step.y = base.y
    if rise < .5 or (first_step-base).dot(street_out)<.30 \
            or (_flat_heading(base,threshold)-street_out).length()>.001:
        return 0.0
    var checked_bounds: Array[Dictionary] = []
    for keepout: Dictionary in keepouts:
        var volume := keepout.duplicate()
        var frame: Transform3D = volume.frame
        volume["inverse"] = frame.affine_inverse()
        checked_bounds.append(volume)
    for span: Array in [[base,first_step],[first_step,sill],[sill,threshold]]:
        if not _street_flight_clear(span[0],span[1],checked_bounds,rail_blocked):
            return 0.0
        _street_flight(span[0],span[1],threshold.y,"stairs")
    _points = PackedVector3Array([station,first_step+_world_origin,sill+_world_origin,street])
    _finish_meshes()
    return run
