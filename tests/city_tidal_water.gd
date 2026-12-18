extends SceneTree

const Terrain := preload("res://scripts/manhattan/nyc_terrain.gd")

var failures := 0

func _initialize() -> void:
    run.call_deferred()


func check(label: String, condition: bool) -> void:
    print("PASS " if condition else "FAIL ",label)
    if not condition: failures += 1


func point(lat: float,lon: float) -> Vector2:
    return Vector2((lon+74.01419)*111320*cos(deg_to_rad(40.70078)),-(lat-40.70078)*111047.0)


func run() -> void:
    var terrain := Terrain.new()
    root.add_child(terrain)
    var battery := point(40.703084,-74.016199)
    check("Walkable land still has ground",is_finite(terrain.ground_at(battery.x,battery.y)))
    terrain.show_walkable(Vector3(battery.x,0,battery.y))
    var water := terrain.get_node_or_null("TidalWater")
    check("Tidal water exists in walking mode",water != null)
    if water == null:
        quit(failures)
        return
    var areas := {
        "Hudson River":point(40.724221,-74.020542),
        "Upper Bay":point(40.653258,-74.027803),
        "East River":point(40.733203,-73.968095),
        "Harlem River":point(40.817185,-73.933681),
        "Jamaica Bay":point(40.612594,-73.874058),
    }
    for label: String in areas:
        var at: Vector2 = areas[label]
        check(label+" has a visual surface",water.has_water(at))
        check(label+" is not classified as walkable",not is_finite(terrain.ground_at(at.x,at.y)))
    check("Battery Park is not flooded",not water.has_water(battery))
    check("Roosevelt Island is not flooded",not water.has_water(point(40.761155,-73.949865)))
    check("Water adds no collision object",water.find_children("*","CollisionObject3D",true,false).is_empty())
    check("Water is part of the city overview",terrain.show_overview() and water.is_visible_in_tree())
    terrain.clear_surface()
    check("Water hidden with terrain in underground mode",not water.is_visible_in_tree())
    quit(failures)
