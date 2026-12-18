extends RefCounted

const STONE := preload("res://materials/slabs.png")
const PATINA := preload("res://materials/patina.png")
const PLATFORM := preload("res://materials/platform.gdshader")
const STATION := preload("res://materials/station.gdshader")
const FINISHES := {
    "china": 0, "enamel": 0, "sage": 0, "stripe": 0, "south": 0,
    "paint": 1, "steel": 3, "aluminium": 3, "nickel": 3, "silver": 3, "glass": 3,
}
const COURSES := {"rose": 0, "porcelain": 0, "edge": 1, "yellow": 2, "charcoal": 3}

static func apply(station: Node3D, shadows: Texture2D) -> MeshInstance3D:
    var platform: MeshInstance3D
    var finishes := {}
    for part: MeshInstance3D in station.get_node("Model").find_children("*", "MeshInstance3D", true, false):
        var is_deck := part.name.begins_with("GEO-Platform structure")
        if is_deck:
            platform = part
        var ceiling := part.name.begins_with("GEO-Station crown")
        for i in part.mesh.get_surface_count():
            var original := part.mesh.surface_get_material(i) as StandardMaterial3D
            var key := original.resource_name.trim_prefix("CB_")
            if is_deck and COURSES.has(key):
                if not finishes.has(key):
                    finishes[key] = _platform(key, original, shadows)
                    finishes[key].set_shader_parameter("island", station.name == &"SouthFerry")
            elif FINISHES.has(key) or ceiling and key in ["ivory", "concrete"]:
                if not finishes.has(key):
                    finishes[key] = _finish(original, FINISHES.get(key, 2 if key == "ivory" else 4))
            else:
                continue
            part.set_surface_override_material(i, finishes[key])
    return platform

static func _finish(original: StandardMaterial3D, kind: int) -> ShaderMaterial:
    var surface := ShaderMaterial.new()
    surface.shader = STATION
    surface.set_shader_parameter("patina", PATINA)
    surface.set_shader_parameter("surface", kind)
    surface.set_shader_parameter("tint", original.albedo_color)
    surface.set_shader_parameter("finish_colour", original.albedo_texture)
    surface.set_shader_parameter("relief", original.normal_texture)
    surface.set_shader_parameter("rough", original.roughness)
    surface.set_shader_parameter("metal", original.metallic)
    return surface

static func _platform(key: String, original: StandardMaterial3D, shadows: Texture2D) -> ShaderMaterial:
    var surface := ShaderMaterial.new()
    surface.shader = PLATFORM
    surface.set_shader_parameter("course", COURSES[key])
    surface.set_shader_parameter("visibility", shadows)
    surface.set_shader_parameter("patina", PATINA)
    surface.set_shader_parameter("slabs", STONE)
    # The source UV spans 4 original tiles, the stone map spans 8 larger slabs.
    surface.set_shader_parameter("slab_repeat", Vector2(0.25, 1.0/6.0) if key == "rose" else Vector2(0.25, 0.25))
    if key == "edge":
        surface.set_shader_parameter("edge_colour", original.albedo_texture)
        surface.set_shader_parameter("edge_normal", original.normal_texture)
    return surface
