extends "res://tests/stations.gd"
## Run without --headless to also measure light transmitted into the cabin.
## godot --path . --script res://tests/tunnel_light.gd

func _test() -> void:
    var world: Node3D = load("res://scenes/line_1_stations.tscn").instantiate()
    root.add_child(world)
    var train = world.get_node("R62A")
    var lamps := world.get_node("Tunnel").find_children("*", "OmniLight3D", true, false)
    var nearest: OmniLight3D
    for light: OmniLight3D in lamps:
        var axis: Vector3 = train.route.get_closest_point(light.global_position)
        var gap := (light.global_position - axis) * Vector3(1,0,1)
        check(float(gap.length() > 1.4), 1, "lamp outside car at %s" % axis)
        check(float(light.shadow_enabled), 1, "wall lamp casts shadows")
        if gap.length() < 2 and (not nearest or light.global_position.z < nearest.global_position.z):
            nearest = light
    check(float(nearest != null), 1, "tunnel lamps present")
    if nearest and DisplayServer.get_name() != "headless":
        await _measure(world, train, nearest)
    print("Tunnel light: ", measurements, " measurements, ", failures, " failures.")
    await finish(world)

func _measure(world: Node3D, train: Node3D, source: OmniLight3D) -> void:
    # Move the consist past a lamp at the narrow Rector Street portal.
    # The white card and camera are just inside the wall, facing each other.
    train.take_controls()
    train.set_physics_process(false)
    train.door_amount = 0.0
    train._place_doors()
    var day := world.get_node("Daylight")
    day.set_process(false)
    for light: Light3D in world.find_children("*", "Light3D", true, false):
        light.visible = light == source
    for layer: CanvasLayer in world.find_children("*", "CanvasLayer", true, false):
        layer.hide()
    day.environment.ambient_light_energy = 0
    day.environment.background_energy_multiplier = 0
    day.environment.fog_enabled = false
    day.environment.ssr_enabled = false
    var card := MeshInstance3D.new()
    card.mesh = QuadMesh.new()
    card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    world.add_child(card)
    var car: Node3D = train.cars[3]
    var offset: float = train.route.get_closest_offset(source.global_position) - 1.5 * train.PITCH
    var samples := {}
    for z: float in [1.18, 2.4, 0.32, 0.06]:
        train.progress = offset + z
        train._place_cars()
        var pos := car.to_local(source.global_position)
        card.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, PI/2), Vector3(.9, pos.y, pos.z))
        train.camera.look_at_from_position(card.to_global(Vector3(0,0,.2)), card.global_position)
        for i in 8: await process_frame
        var image := root.get_texture().get_image()
        samples[z] = image.get_pixelv(image.get_size()/2).get_luminance()
    print("Transmitted light (wall, side glass, door glass, door frame) ", samples.values())
    check(float(samples[2.4] > .3 and samples[.32] > .3), 1, "glass passes light")
    check(float(samples[1.18] < .05 and samples[.06] < .05), 1, "metal blocks light")
