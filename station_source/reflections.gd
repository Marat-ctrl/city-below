extends SceneTree
## Render the static platforms as seen from the running track.
## godot --path . --audio-driver Dummy --script res://station_source/reflections.gd
const TILE := Vector2i(512, 128)
const SECTIONS := 12

func _initialize() -> void:
    call_deferred("_capture")

func _capture() -> void:
    var scene := load("res://scenes/line_1_stations.tscn").instantiate() as Node3D
    root.add_child(scene)
    scene.get_node("R62A").hide()
    var day := scene.get_node("Daylight")
    day.beam.hide()
    day.desk.hide()
    day.environment.ssr_enabled = false
    day.environment.glow_enabled = false
    day.environment.fog_enabled = false
    var alignment = scene.get_node("Railway").layout
    var rector := scene.get_node("RectorSt") as Node3D
    var viewport := SubViewport.new()
    viewport.size = TILE
    viewport.msaa_3d = Viewport.MSAA_4X
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    scene.add_child(viewport)
    var eye := Camera3D.new()
    eye.set_orthogonal(4, .02, 14)
    viewport.add_child(eye)
    var strip := Image.create_empty(TILE.x * SECTIONS, 2*TILE.y, false, Image.FORMAT_RGB8)
    for row in 2:
        scene.get_node("Observer").jump_to(1 + row)
        for i in SECTIONS:
            var s := (i + .5)*16.0 - 96.0
            var at: Vector3 = alignment.sf_point(s, 3.78) if row == 0 else rector.to_global(Vector3(3.35, 0, -s))
            var aim: Vector3 = alignment.sf_point(s, 0) if row == 0 else rector.to_global(Vector3(6, 0, -s))
            eye.look_at_from_position(at + Vector3.UP*3, aim + Vector3.UP*3)
            for f in 4: await process_frame
            var tile := viewport.get_texture().get_image()
            tile.convert(Image.FORMAT_RGB8)
            if row == 1: tile.flip_x()
            strip.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(i, row)*TILE)
    var error := strip.save_png("res://materials/platform_reflection.png")
    scene.queue_free()
    for f in 6: await process_frame
    quit(error)
