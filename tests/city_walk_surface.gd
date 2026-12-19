extends SceneTree

const Terrain := preload("res://scripts/manhattan/nyc_terrain.gd")
const Roads := preload("res://scripts/manhattan/street_surface.gd")
const CAPE := Vector2(40.70078,-74.01419)

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func run() -> void:
    var terrain := Terrain.new()
    root.add_child(terrain)
    var road := Roads.new()
    road.name = "StreetCenterlines"
    terrain.add_child(road)
    road.setup(project,terrain.ground_at,Terrain.STREET_ARCHIVE)
    var manhattan := project(40.71335,-74.00853)
    var brooklyn := project(40.68866,-73.97977)
    var queens := project(40.71021,-73.79896)
    var staten := project(40.52012,-74.23051)
    var points := [manhattan,brooklyn,queens,staten]

    if not terrain.has_method("show_walkable"):
        expect(false,"walk mode streams archive cells")
        terrain.free()
        finish()
        return
    for point: Vector3 in points:
        point.y = terrain.ground_at(point.x,point.z)
        expect(terrain.call("show_walkable",point),"new neighborhood streams in at real city coordinates")
        expect(terrain.position.is_zero_approx(),"walk mode does not shift city coordinates")
        var count: Vector2i = terrain.call("stream_counts")
        expect(count.x + count.y > 0 and count.x + count.y <= 60,"bounded initial ground meshes")
        for i in 12:
            terrain.call("stream_walkable_near",point,2)
            road.build_near(point,2)
        count = terrain.call("stream_counts")
        expect(count.x + count.y > 0 and count.x + count.y <= 60,"bounded walking ground cache")
        expect(road.get_child_count() < 55,"bounded walking street cache")
        var recent := point
        for walk in 62:
            var xz := Vector2(recent.x+.72,recent.z)
            var next: float = terrain.call("walk_height",recent,xz)
            if is_finite(next): recent = Vector3(xz.x,next,xz.y)
        expect(recent.distance_to(point) > 40.0,"continuous walk on a real neighborhood surface")

    var has_drivable_road := false
    var has_highway := false
    for key in road._strips.keys():
        for strip in road._strips[key]:
            var middle: Vector3 = (strip.start+strip.end)*.5
            if strip.style == 0 and not has_drivable_road:
                has_drivable_road = road.road_clearance(middle)<-.1
            if strip.style == 1 and not has_highway:
                has_highway = road.road_clearance(middle,true)<-.1
        if has_highway and has_drivable_road: break
    expect(has_drivable_road and has_highway,"startup can avoid drivable roads using actual city widths")

    var land := project(40.70203,-74.01434)
    var water := project(40.6979,-74.0218)
    var last_dry := land
    var first_wet := water
    for i in 16:
        var between := last_dry.lerp(first_wet,.5)
        if is_finite(terrain.ground_at(between.x,between.z)): last_dry = between
        else: first_wet = between
    last_dry.y = terrain.ground_at(last_dry.x,last_dry.z)
    expect(last_dry.is_finite() and first_wet.distance_to(Vector3(last_dry.x,0,last_dry.z)) < 1.0,
        "public shoreline sample has a sub-step wet/dry boundary")
    var bound: float = terrain.call("walk_height",last_dry,Vector2(first_wet.x,first_wet.z))
    expect(not is_finite(bound),"walking cannot cross into uncovered harbor water")

    terrain.call("set_street_holes",[[manhattan,Vector3.BACK,1.55,4.0]])
    expect(terrain.call("street_open_at",manhattan-Vector3.BACK*2.9),"aperture runs inward from the true pin")
    expect(not terrain.call("street_open_at",manhattan+Vector3.BACK*.25),"surface continues in front of the pin")
    expect(not terrain.call("street_open_at",manhattan+Vector3.BACK*.010),"no exposed strip between apron and sidewalk")
    expect(terrain.call("street_open_at",manhattan-Vector3.BACK*.010),"the opening still starts at the apron edge")
    var rotated := Vector3(.38,0,-.925).normalized()
    terrain.call("set_street_holes",[[manhattan,rotated,1.55,4.0]])
    expect(not terrain.call("street_open_at",manhattan+rotated*.010),"the same seam closes on diagonal stair mouths")
    expect(terrain.call("street_open_at",manhattan-rotated*.010),"diagonal mouths keep their full stair width")

    expect(not terrain.call("street_open_at",manhattan-Vector3.BACK*2.9+Vector3.RIGHT*2),"rest of sidewalk is retained")
    terrain.clear_surface()
    expect(not terrain.visible,"street visuals stay out of underground views")
    terrain.free()
    finish()


func project(lat: float, lon: float) -> Vector3:
    return Vector3((lon-CAPE.y)*111320.0*cos(deg_to_rad(CAPE.x)),0,(CAPE.x-lat)*111047.0)


func finish() -> void:
    print("City walk surface: %d checks, %d failures." % [checks,failures])
    quit(failures)
