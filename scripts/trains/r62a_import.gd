@tool
extends EditorScenePostImport
## Keep a single pair of filtered textures across all meshes and both car types.

func _with_mips(texture: Texture2D) -> Texture2D:
    var image := texture.get_image()
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

func _post_import(scene: Node) -> Object:
    var skin := ShaderMaterial.new()
    skin.shader = load("res://materials/r62a.gdshader")
    skin.resource_name = "R62A"
    var source := (scene.get_node("CarA/A_Body") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
    skin.set_shader_parameter("albedo_atlas", _with_mips(source.albedo_texture))
    skin.set_shader_parameter("erm_atlas", _with_mips(source.roughness_texture))
    for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
        # First surface is opaque. Keep the transparent glass in its own pass.
        part.mesh.surface_set_material(0, skin)
    return scene
