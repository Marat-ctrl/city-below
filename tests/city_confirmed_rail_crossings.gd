extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()


func check(label: String, condition: bool) -> void:
    print("Crossing: ", label, " ", "PASS" if condition else "FAIL")
    if not condition: failures += 1


func sample(city: Node3D, at: Vector2, tags: Array) -> Dictionary:
    var nearest := INF
    var direction := Vector2.ZERO
    var height := NAN
    var seen := {}
    for runner in city.traffic._runs:
        var route = runner.corridor
        if route.route not in tags: continue
        var key := "%s:%d" % [route.route,route.index]
        if seen.has(key): continue
        seen[key] = true
        var points: PackedVector3Array = route.points
        for i in range(1,points.size()):
            var a := Vector2(points[i-1].x,points[i-1].z)
            var b := Vector2(points[i].x,points[i].z)
            if a.distance_squared_to(at)>1600 and b.distance_squared_to(at)>1600: continue
            var delta := b-a
            if delta.length_squared()<.0001: continue
            var t := clampf((at-a).dot(delta)/delta.length_squared(),0,1)
            var d := at.distance_squared_to(a.lerp(b,t))
            if d>=nearest: continue
            nearest = d
            height = lerpf(points[i-1].y,points[i].y,t)
            direction = delta.normalized()
    return {"distance":sqrt(nearest),"height":height,"direction":direction}


func ordered(city: Node3D, label: String, at: Vector2, upper: Array, lower: Array, min_clear: float) -> void:
    var above := sample(city,at,upper)
    var below := sample(city,at,lower)
    var cross: float = absf(above.direction.cross(below.direction))
    var gap := float(above.height)-float(below.height)
    check(label+" retains both crossing corridors",above.distance<32.0 and below.distance<32.0 and cross>.50)
    check(label+" upper tracks clear lower (%.2f m in game)" % gap,gap>min_clear)


func run() -> void:
    var city = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    ordered(city,"Jay St",Vector2(2263.309,950.6714),["A","C"],["R"],4.8)
    ordered(city,"51 St",Vector2(3642.847,-6395.082),["6"],["E","F"],4.8)
    ordered(city,"Livonia",Vector2(9596.247,4107.659),["3","4"],["L"],4.8)
    ordered(city,"Fulton St",Vector2(432.70,-1120.0),["4","5"],["A","C"],4.8)
    ordered(city,"Delancey / Essex",Vector2(2195.31,-1971.525),["J","Z"],["F","FX"],4.8)
    ordered(city,"14 St / Sixth Av",Vector2(1464.344,-4066.227),["F","M"],["L"],4.8)
    ordered(city,"Botanic Garden / Franklin Av",Vector2(4654.805,3323.163),["FS"],["2","3","4","5"],4.0)
    ordered(city,"Bowling Green",Vector2(47.51,-514.49),["4","5"],["R"],4.8)
    ordered(city,"Lorimer / Metropolitan",Vector2(5279.90,-1482.02),["L"],["G"],4.8)
    ordered(city,"Vernon / Crosstown",Vector2(5183.28,-4627.07),["7","7X"],["G"],4.8)
    var local := sample(city,Vector2(1464.344,-4066.227),["F","M"])
    var express := sample(city,Vector2(1464.344,-4066.227),["B","D"])
    var canarsie := sample(city,Vector2(1464.344,-4066.227),["L"])
    check("14 St distinct Sixth Avenue deep express pair",local.height-express.height>4.8)
    check("14 St Canarsie running tracks clear the express tunnel",absf(canarsie.height-express.height)>4.8)
    ordered(city,"Atlantic Av IRT / Fourth Avenue",Vector2(3051.0,1766.0),["2","3","4","5"],["D","N","R"],4.8)
    ordered(city,"Canal St bridge / Nassau",Vector2(1200.089,-1918.765),["J","Z"],["Q"],4.8)
    var day: float = city._rail_level(40.71815,-74.00010,"N","representative_weekday")
    var night: float = city._rail_level(40.71815,-74.00010,"N","late_night_whitehall")
    check("N bridge deck lowered without moving the separate night local",night-day>2.8)
    quit(failures)
