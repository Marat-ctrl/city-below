extends RefCounted

const POSTERS := "res://local_posters/"
const FRAME := Vector2(1.13, 1.58)

static func place(south: Node3D, rector: Node3D, layout) -> void:
    var installed: Array[Material] = []
    for index in 4:
        var texture := _local_texture(index)
        if texture == null:
            installed.clear()
            break
        installed.append(_billboard_material(texture, "LocalPoster%d" % index))
    var campaign: Dictionary[int, Material] = {}
    for station in [south, rector]:
        for node in station.get_node("Model").find_children("*", "MeshInstance3D", true, false):
            var mesh := node as MeshInstance3D
            for index in mesh.mesh.get_surface_count():
                var original := mesh.get_active_material(index) as StandardMaterial3D
                if original == null or not original.resource_name.begins_with("CB_advert_"):
                    continue
                var art := original.resource_name.trim_prefix("CB_advert_").to_int()
                if not campaign.has(art):
                    campaign[art] = _billboard_material(original.albedo_texture, "CourtesyPoster%d" % art)
                if not installed.is_empty():
                    mesh.set_surface_override_material(index, installed[art % installed.size()])
    var posters := installed
    if posters.is_empty():
        for art in [1, 0, 3, 5]:
            if not campaign.has(art):
                return
            posters.append(campaign[art])
    for panel in [
        [-54.9, 3.309, 10.64, -1.0, 2],
        [54.1, -3.309, 8.53, 1.0, 0],
        [-60.7, 43.057, 10.67, -1.0, 3],
        [-63.9, 23.643, 10.67, 1.0, 1],
    ]:
        var facing: Vector3 = (layout.sf_point(panel[0], panel[1] + panel[3])
                - layout.sf_point(panel[0], panel[1])).normalized()
        var point: Vector3 = layout.sf_point(panel[0], panel[1]) + Vector3.UP * panel[2]
        _hang(south, point, facing, posters[panel[4]], panel[4])

static func _local_texture(index: int) -> Texture2D:
    var path := POSTERS + "%d.jpg" % index
    if not FileAccess.file_exists(path):
        return null
    var image := Image.load_from_file(path)
    if image == null or image.is_empty():
        return null
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

static func _billboard_material(texture: Texture2D, label: String) -> Material:
    var material := StandardMaterial3D.new()
    material.albedo_texture = texture
    material.emission_enabled = true
    material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
    material.emission = Color.WHITE
    material.emission_texture = texture
    material.emission_energy_multiplier = 0.36
    material.roughness = 0.92
    material.resource_name = label
    return material

static func _hang(parent: Node3D, position: Vector3, facing: Vector3, material: Material, index: int) -> void:
    var frame := MeshInstance3D.new()
    frame.name = "ConcoursePoster%d" % index
    var shell := BoxMesh.new()
    shell.size = Vector3(FRAME.x, FRAME.y, 0.034)
    var steel := StandardMaterial3D.new()
    steel.albedo_color = Color("#353638")
    steel.metallic = 0.62
    steel.roughness = 0.52
    shell.material = steel
    frame.mesh = shell
    frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(frame)
    frame.global_position = position
    frame.look_at(position + facing, Vector3.UP, true)
    var print_mesh := QuadMesh.new()
    var tex := (material as StandardMaterial3D).albedo_texture
    var aspect := float(tex.get_width()) / tex.get_height()
    print_mesh.size = Vector2(minf(FRAME.x - 0.04, (FRAME.y - 0.04)*aspect), FRAME.y - 0.04)
    print_mesh.material = material
    var art := MeshInstance3D.new()
    art.name = "Artwork"
    art.mesh = print_mesh
    art.position.z = 0.019
    art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    frame.add_child(art)
