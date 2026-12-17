@tool
extends EditorScenePostImport
## Godot loads uncompressed embedded PNGs without mipmaps. Filter them at import time
## so that repeated joints, the red ribbon and small text stay stable at grazing angles.

func _filtered(tex: Texture2D, normal: bool) -> Texture2D:
    if tex == null:
        return null
    var image := tex.get_image()
    if image == null or image.has_mipmaps():
        return tex
    image.generate_mipmaps(normal)
    return ImageTexture.create_from_image(image)

func _post_import(scene: Node) -> Object:
    var done := {}
    for obj: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
        if obj.name.begins_with("GEO-Walk slope"):
            obj.visible = false
        var mesh := obj.mesh
        for i in mesh.get_surface_count():
            var mat := mesh.surface_get_material(i) as StandardMaterial3D
            if mat == null or done.has(mat):
                continue
            done[mat] = true
            mat.albedo_texture = _filtered(mat.albedo_texture, false)
            mat.normal_texture = _filtered(mat.normal_texture, true)
            mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    return scene
