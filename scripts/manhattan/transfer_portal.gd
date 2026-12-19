extends Node3D
## Short approach attached to the station landing. Local +X is into the passage.

const StationSigns := preload("res://scripts/manhattan/station_kit.gd")

const TRIGGER_X := 1.08
const SHELL_LENGTH := 3.84
const HEIGHT := 2.39
const GLIMPSE_LIMIT := 14.0
const SLAB := Color("#858178")
const TILE := Color("#c9c7be")
const SOCKET := Color("#747b75")
const TRIM := Color("#475850")
const SIGN := Color("#1b2326")
const STEEL := Color("#9ba29f")
const LIGHT := Color("#fff4d9")
const DARK_GLYPHS := ["N","Q","R","W","G","L"]

var _half_width := 1.16
var _shared := false
var _materials: Dictionary = {}
var _collision: StaticBody3D


func build(title: String, route_labels: String, compact := false, shared := false,
        glimpse_path := PackedVector3Array(), gallery_opening := Vector2.ZERO) -> void:
    _half_width = .79 if compact else 1.16
    _shared = shared
    if shared:
        _mouth(title,_routes(route_labels))
        return
    _collision = StaticBody3D.new()
    _collision.name = "ApproachFloorAndWalls"
    _collision.collision_layer = 1
    _collision.collision_mask = 0
    add_child(_collision)
    var glimpse := _glimpse_points(glimpse_path)
    _shell(compact,not glimpse.is_empty())
    if not glimpse.is_empty(): _glimpse_mesh(glimpse,gallery_opening)
    _mouth(title,_routes(route_labels))
    _lighting()


func trigger_point() -> Vector3:
    return to_global(Vector3(.24 if _shared else TRIGGER_X,0,0))


func trigger_half_width() -> float:
    return _half_width-.29


func approach_direction() -> Vector3:
    return global_basis.x.normalized()


func _shell(compact: bool, has_glimpse: bool) -> void:
    var width := _half_width*2.0
    var slab_mid := SHELL_LENGTH*.5-.017
    _box(Vector3(slab_mid,-.087,0),Vector3(SHELL_LENGTH+.042,.174,width+.029),SLAB,true)
    _box(Vector3(slab_mid,HEIGHT+.064,0),Vector3(SHELL_LENGTH+.042,.128,width+.212),TILE,true)
    for side: float in [-1,1]:
        var inner := side*_half_width
        var span := SHELL_LENGTH if side < 0 else SHELL_LENGTH-.65
        _box(Vector3(span*.5,HEIGHT*.5,inner+side*.07),Vector3(span,HEIGHT,.14),TILE,true)
        _box(Vector3(span*.5,.087,inner-side*.011),Vector3(span,.172,.030),SOCKET)
        _box(Vector3(span*.5,1.86,inner-side*.009),Vector3(span,.060,.026),TRIM)
        _box(Vector3(span*.5,.90,inner-side*.092),Vector3(span,.041,.046),STEEL)
        for x: float in [.51,1.62,2.77]:
            _box(Vector3(x,.898,inner-side*.046),Vector3(.048,.052,.109),STEEL)
    # A lit return around the bend keeps the sightline in the public corridor.
    # The walking handoff takes place before either branch of the turn.
    _box(Vector3(SHELL_LENGTH,HEIGHT*.5,0),Vector3(.16,HEIGHT,width+.24),TILE,true,false,not has_glimpse)
    var lip := .26 if compact else .49
    _box(Vector3(SHELL_LENGTH-.37,-.087,_half_width+lip*.48),Vector3(.84,.174,lip+.015),SLAB,true,false,not has_glimpse)
    _box(Vector3(SHELL_LENGTH-.37,HEIGHT+.064,_half_width+lip*.48),Vector3(.84,.128,lip+.015),TILE,true,false,not has_glimpse)
    _box(Vector3(SHELL_LENGTH-.37,.47,_half_width+lip),Vector3(.84,.94,.13),SOCKET,true,false,not has_glimpse)
    _box(Vector3(.10,.003,0),Vector3(.223,.008,width-.085),SOCKET)


func _glimpse_points(path: PackedVector3Array) -> PackedVector3Array:
    if path.size()<3 or to_local(path[0]).length()>.02: return PackedVector3Array()
    var bend := to_local(path[1])
    if bend.x<SHELL_LENGTH+.12 or bend.x>GLIMPSE_LIMIT-2.0 or absf(bend.y)>.02 or absf(bend.z)>.02:
        return PackedVector3Array()
    var next := to_local(path[2])
    var run := next-bend
    if absf(run.y)>.02 or run.length()<2.0 or run.normalized().x<.8: return PackedVector3Array()
    var reach := minf(GLIMPSE_LIMIT-bend.x,run.length())
    return PackedVector3Array([Vector3(SHELL_LENGTH,0,0),bend,bend+run.normalized()*reach])


# Preview only the known first bend. The original stub keeps every collision shape;
# its invisible cap is removed with the rest of the portal when the passage loads.
func _glimpse_mesh(points: PackedVector3Array, gallery_opening: Vector2) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    if gallery_opening.x>_half_width and gallery_opening.y>HEIGHT:
        _glimpse_jambs(surface,gallery_opening)
    var height := Vector3.UP*HEIGHT
    var edge := Vector3.BACK*_half_width
    var socket := Vector3(SHELL_LENGTH-.65,0,0)+edge
    _glimpse_quad(surface,socket,points[0]+edge,points[0]+edge+height,socket+height,TILE)
    var far := (points[2]-points[1]).normalized().cross(Vector3.UP)
    var across := Vector3.BACK+far
    across *= _half_width/across.z
    var rings := PackedVector3Array([edge,across,far*_half_width])
    for i in range(2):
        var a := points[i]-rings[i]
        var b := points[i]+rings[i]
        var c := points[i+1]+rings[i+1]
        var d := points[i+1]-rings[i+1]
        _glimpse_quad(surface,a,d,c,b,SLAB.lerp(Color("#292f34"),.55*float(i)))
        _glimpse_quad(surface,a+height,b+height,c+height,d+height,TILE.darkened(.16+.27*float(i)))
        _glimpse_quad(surface,a,a+height,d+height,d,TILE.darkened(.28*float(i)))
        _glimpse_quad(surface,b,c,c+height,b+height,TILE.darkened(.28*float(i)))
    var end := points[2]
    var end_side := rings[2]
    _glimpse_quad(surface,end-end_side,end-end_side+height,end+end_side+height,end+end_side,Color("#2d3237"))
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.roughness = .86
    surface.set_material(material)
    var glimpse := MeshInstance3D.new()
    glimpse.name = "RouteGlimpse"
    glimpse.mesh = surface.commit()
    glimpse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    glimpse.set_meta("centerline",points)
    add_child(glimpse)


func _glimpse_jambs(surface: SurfaceTool, opening: Vector2) -> void:
    # The upper gallery is wider than the existing stub. Close the exposed seam
    # behind its frame without adding a wall to the walking collision.
    const FACE := .014
    for side: float in [-1,1]:
        var inner := Vector3(FACE,0,side*_half_width)
        var outer := Vector3(FACE,0,side*opening.x)
        var height := Vector3.UP*opening.y
        _glimpse_quad(surface,inner,outer,outer+height,inner+height,TILE)
    var left := Vector3(FACE,HEIGHT,-_half_width)
    var right := Vector3(FACE,HEIGHT,_half_width)
    var lip := Vector3.UP*(opening.y-HEIGHT)
    _glimpse_quad(surface,left,right,right+lip,left+lip,TILE)


static func _glimpse_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
    var normal := (c-a).cross(b-a).normalized()
    for vertex: Vector3 in [a,b,c,a,c,d]:
        surface.set_color(tint)
        surface.set_normal(normal)
        surface.add_vertex(vertex)


func _mouth(title: String, routes: Array[String]) -> void:
    for side: float in [-1,1]:
        var z := side*(_half_width-.016)
        _box(Vector3(.006,1.105,z),Vector3(.196,2.21,.102),SOCKET)
        _box(Vector3(-.052,1.107,z-side*.046),Vector3(.083,2.214,.023),STEEL)
    var rows := 2 if routes.size() > 8 else 1
    var lanes := ceili(float(routes.size())/float(rows))
    var header_height := .42 if rows > 1 else .29
    var sign_y := 2.101
    var sign_x := .207
    _box(Vector3(sign_x,sign_y,0),Vector3(.184,header_height,_half_width*2.0+.070),SIGN)
    if not _shared:
        var mount_start := sign_y+header_height*.5-.014
        var mount_end := HEIGHT+.013
        for side: float in [-1,1]:
            _box(Vector3(sign_x,(mount_start+mount_end)*.5,side*(_half_width-.185)),
                Vector3(.047,mount_end-mount_start,.041),SOCKET)
    else:
        for side: float in [-1,1]:
            _box(Vector3(sign_x*.5,sign_y,side*(_half_width-.034)),
                Vector3(sign_x+.045,.074,.072),SOCKET)
    var title_y := 2.236 if rows > 1 else 2.157 if not routes.is_empty() else sign_y
    _label(title,Vector3(sign_x-.096,title_y,0),.132,_half_width*1.83)
    for i in routes.size():
        var route := routes[i]
        var row := floori(float(i)/maxi(lanes,1))
        var count := mini(lanes,routes.size()-row*lanes)
        var column := i-row*lanes
        var pitch := minf(.229,_half_width*1.77/maxi(count,1))
        var z := (column-(count-1)*.5)*pitch
        var y := (2.116 if rows > 1 else 2.033)-float(row)*.137
        var radius := minf(.073,pitch*.44)
        var at := Vector3(sign_x-.100,y,z)
        var badge := CylinderMesh.new()
        badge.radial_segments = 4 if route in ["6X","7X","FX"] else 16
        badge.rings = 1
        badge.top_radius = radius
        badge.bottom_radius = radius
        badge.height = .014
        badge.material = _material(StationSigns.ROUTE_COLORS[route])
        var marker := MeshInstance3D.new()
        marker.mesh = badge
        marker.position = at
        marker.rotation.z = PI*.5
        marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(marker)
        var glyph := route.left(1) if route in ["6X","7X","FX"] else route
        var ink := Color("#161c1a") if route in DARK_GLYPHS else Color("#fffcf6")
        _label(glyph,at-Vector3.RIGHT*.010,radius*1.38,radius*1.72,ink).set_meta("route_code",route)


func _lighting() -> void:
    for x: float in [.79,2.67]:
        _box(Vector3(x,HEIGHT-.035,0),Vector3(.91,.077,.235),SOCKET)
        _box(Vector3(x,HEIGHT-.078,0),Vector3(.824,.020,.185),LIGHT,false,true)
    var light := OmniLight3D.new()
    light.position = Vector3(1.63,2.11,0)
    light.light_color = LIGHT
    light.light_energy = .56
    light.light_specular = .11
    light.omni_range = 5.2
    light.shadow_enabled = false
    light.distance_fade_enabled = true
    light.distance_fade_begin = 20
    light.distance_fade_length = 9
    add_child(light)


func _routes(value: String) -> Array[String]:
    var routes: Array[String] = []
    for token: String in value.replace("/"," ").replace(","," ").split(" ",false):
        var route := token.strip_edges().to_upper()
        if route in ["GS","FS","H"]: route = "S"
        if route in StationSigns.ROUTE_COLORS and route not in routes:
            routes.append(route)
    return routes


func _label(words: String, at: Vector3, height: float, width: float,
        tint := Color("#faf5eb")) -> Label3D:
    var label := Label3D.new()
    label.text = words
    label.position = at
    label.rotation.y = -PI*.5
    label.outline_size = 0
    label.font_size = 48
    label.font = ThemeDB.get_fallback_font()
    var pixels := label.font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1.0,label.font_size).x
    label.pixel_size = minf(height/label.font_size,width/maxf(pixels,1.0))
    label.modulate = tint
    label.double_sided = false
    label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    label.visibility_range_end = 48.0
    label.visibility_range_end_margin = 3.0
    add_child(label)
    return label


func _box(at: Vector3, size: Vector3, tint: Color, solid := false, glow := false, render := true) -> void:
    if render:
        var mesh := BoxMesh.new()
        mesh.size = size
        mesh.material = _material(tint,glow)
        var visual := MeshInstance3D.new()
        visual.position = at
        visual.mesh = mesh
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)
    if not solid: return
    var collision := CollisionShape3D.new()
    collision.position = at
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    _collision.add_child(collision)


func _material(tint: Color, glow := false) -> StandardMaterial3D:
    var key := Vector2i(tint.to_rgba32(),int(glow))
    if not _materials.has(key):
        var finish := StandardMaterial3D.new()
        finish.albedo_color = tint
        finish.roughness = .86
        if glow: finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        _materials[key] = finish
    return _materials[key]
