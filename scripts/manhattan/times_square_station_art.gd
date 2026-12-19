extends RefCounted

const SEVENTH := "127"
const BROADWAY := "R16"
const FLUSHING := "725"
const SHUTTLE := "902"
const PORT_AUTHORITY := "A27"
const PORT_AUTHORITY_PICKETS := "port_authority_stair_pickets"
const BRYANT := "D16"
const FIFTH := "724"

const FINISHES := {
    SEVENTH: {
        "art": "times_square_green_steel_and_faience",
        "stone": Color("#89877d"), "light": Color("#f6efd9"), "diffuser": Color("#f0e9d8"),
    },
    BROADWAY: {
        "art": "times_broadway_blue_and_cream",
        "girder": Color("#405e69"), "stone": Color("#6a6b60"), "finish": Color("#e0d9c7"),
        "light": Color("#faf1dd"), "diffuser": Color("#f4eedf"),
    },
    FLUSHING: {
        "art": "times_flushing_riveted_steel_and_ts",
        "girder": Color("#37654e"), "stone": Color("#676e64"), "finish": Color("#dddcd0"),
        "light": Color("#ecf5ed"), "diffuser": Color("#eaf3ea"),
    },
    SHUTTLE: {
        "art": "times_shuttle_slate_and_cool_fixtures",
        "girder": Color("#353d48"), "stone": Color("#68717c"), "finish": Color("#dcdfe3"),
        "light": Color("#e8f0ff"), "diffuser": Color("#ecf4ff"),
    },
    PORT_AUTHORITY: {
        "art": "port_authority_ind_purple_band",
        "girder": Color("#465870"), "stone": Color("#a6a18b"), "finish": Color("#e3ded0"),
        "light": Color("#fff1d9"), "diffuser": Color("#f4e9d3"),
    },
    BRYANT: {
        "art": "bryant_park_ind_orange_band",
        "girder": Color("#8d4636"), "stone": Color("#969184"), "finish": Color("#ded7c3"),
        "light": Color("#fef3df"), "diffuser": Color("#f8edda"),
    },
    FIFTH: {
        "art": "fifth_avenue_oxblood_and_gold",
        "girder": Color("#683633"), "stone": Color("#9c9991"), "finish": Color("#e0d9c8"),
        "light": Color("#f6f1e3"), "diffuser": Color("#f5f2e7"),
    },
}
const STEEL_BAY := 1.524
const MOSAIC_PITCH := STEEL_BAY * 3.0
const WALL_TILE := "tile"
const MOSAIC := "varick_frieze"
const WARNING := "times_track_warning"
const PLATE := "wayfinding"
const FLOOR := "times_square_floor"
const FLUSHING_FLOOR := "flushing_platform_floor"
const PLATFORM_STEEL := "times_platform_steel"
const COLUMN_SPLICE := "times_column_splice"
const BROADWAY_UPPER_PAINT := Color("#bcb39e")
const SHUTTLE_SOFFIT := "shuttle_platform_soffit"
const SHUTTLE_STEEL := "shuttle_roof_steel"
const SHUTTLE_SLAB_UNDERSIDE := 4.12
const SHUTTLE_COL_BEAM_UNDERSIDE := 3.84
const SHUTTLE_LAMP_BEAM_UNDERSIDE := 3.91

static var _serif: SystemFont


static func palette(stop_id: String) -> Dictionary:
    return FINISHES.get(stop_id, {})


static func floor_kind(stop_id: String, standard: String) -> String:
    if stop_id == FLUSHING:
        return FLUSHING_FLOOR
    return FLOOR if stop_id in [BROADWAY, SHUTTLE, PORT_AUTHORITY, BRYANT, FIFTH] else standard


# wall_x is the inside face of the existing trackside shell, not its center.
static func wall(kit: Node3D, stop_id: String, side: int, wall_x: float, z_span: Vector2, height: float) -> bool:
    if stop_id not in [BROADWAY, FLUSHING, SHUTTLE, PORT_AUTHORITY, BRYANT, FIFTH]:
        return false
    var lining := z_span
    if stop_id == BROADWAY:
        # Broadly locate the plain south extension; the exact masonry seam is not surveyed.
        var tiled_length := z_span.y - z_span.x
        var south_is_positive := kit.global_basis.z.z > 0.0
        if south_is_positive:
            lining.y -= tiled_length * .14
        else:
            lining.x += tiled_length * .14
        var extension := Vector2(lining.y,z_span.y) if south_is_positive else Vector2(z_span.x,lining.x)
        _strip(kit,"structure",side,wall_x,extension,height * .5,height - .015,Color("#5e5e56"))
    var full_liner := height - .258
    _strip(kit,WALL_TILE,side,wall_x,lining,full_liner * .5 + .18,full_liner,FINISHES[stop_id].finish)
    var mantle := height - .58
    if stop_id in [PORT_AUTHORITY, BRYANT]:
        _strip(kit,"structure",side,wall_x,lining,.36,.72,Color("#323537"),.029)
        var is_bryant := stop_id == BRYANT
        _strip(kit,"structure" if is_bryant else MOSAIC,side,wall_x,lining,mantle,.284,Color("#22211f"),.029)
        var band := Color("#a8623f") if is_bryant else Color("#574168")
        _strip(kit,WALL_TILE if is_bryant else MOSAIC,side,wall_x,lining,mantle,.198,band,.043)
        return true
    if stop_id == FIFTH:
        _strip(kit,"structure",side,wall_x,lining,.40,.80,Color("#5a5348"),.025)
    else:
        _strip(kit,"structure",side,wall_x,lining,.37,.74,Color("#2b2c2e"),.025)
        _strip(kit,WARNING,side,wall_x,lining,.825,.166,Color("#9a413c"),.025)
        _strip(kit,"structure",side,wall_x,lining,.925,.039,Color("#363b36"),.025)
    var steel := Color("#3d4338") if stop_id != SHUTTLE else Color("#303742")
    for bay in range(ceili(lining.x / STEEL_BAY), floori(lining.y / STEEL_BAY) + 1):
        var z := float(bay) * STEEL_BAY
        if z < lining.x + .05 or z > lining.y - .05:
            continue
        kit._detail_box("metal",Vector3(wall_x - side * .056,height * .5,z),
            Vector3(.031,height - .045,.062),steel)
        if stop_id == FIFTH:
            _brace(kit,"metal",Vector3(wall_x-side*.07,height-.79,z),
                Vector3(wall_x-side*.69,height-.20,z),.075,steel)
    if stop_id in [BROADWAY, FLUSHING, FIFTH]:
        _heritage(kit,stop_id,side,wall_x,lining,mantle)
    return true


static func _strip(kit: Node3D, kind: String, side: int, wall_x: float, z_span: Vector2, y: float,
        height: float, tint: Color, lip := .011) -> void:
    kit._box(kind,Vector3(wall_x - side * lip,y,(z_span.x+z_span.y)*.5),
        Vector3(.018,height,z_span.y-z_span.x),tint)


static func _heritage(kit: Node3D, stop_id: String, side: int, wall_x: float, z_span: Vector2, y: float) -> void:
    var trim := Color("#8e8564")
    var plaque_fill := Color("#536953")
    var label := "TS"
    match stop_id:
        BROADWAY:
            trim = Color("#74816a")
            plaque_fill = Color("#344561")
            label = "42"
        FIFTH:
            trim = Color("#a88050")
            plaque_fill = Color("#373d4f")
            label = "5"
    _strip(kit,MOSAIC,side,wall_x,z_span,y,.242,trim,.027)
    for dy: float in [-.125,.125]:
        _strip(kit,MOSAIC,side,wall_x,z_span,y+dy,.035,trim.darkened(.21),.039)
    var rotation := Basis(Vector3.UP,-side*PI*.5)
    var pitch := STEEL_BAY * 4.0 if stop_id == FIFTH else MOSAIC_PITCH
    for row in range(ceili(z_span.x / pitch),floori(z_span.y / pitch)+1):
        var z := float(row) * pitch + STEEL_BAY*.5
        if z < z_span.x + .34 or z > z_span.y - .34:
            continue
        var plaque := Vector3(wall_x-side*.045,y-.015,z)
        kit._detail_box(MOSAIC,plaque,Vector3(.020,.337,.585),Color("#8c805c"))
        kit._detail_box(MOSAIC,plaque-Vector3.RIGHT*side*.013,Vector3(.015,.276,.513),plaque_fill)
        var letters := kit._label(plaque-Vector3.RIGHT*side*.029,rotation,label,
            .0053,Color("#eee4ca"),46,"TimesTerraCotta") as Label3D
        if _serif == null:
            _serif = SystemFont.new()
            _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        letters.font = _serif
        letters.outline_size = 0
        letters.visibility_range_end = 42.0


static func uses_flanged_columns(stop_id: String) -> bool:
    return stop_id in [SEVENTH, BROADWAY]


static func platform_column(kit: Node3D, stop_id: String, at: Vector3, size: Vector3,
        seq: int, deck: float, lower_paint: Color) -> void:
    var bottom := at.y-size.y*.5
    var top := at.y+size.y*.5
    if stop_id == BROADWAY:
        var split := minf(deck+1.66,top-.10)
        _steel_segment(kit,at,size,bottom,split,lower_paint)
        _steel_segment(kit,at,size,split,top,BROADWAY_UPPER_PAINT)
    else:
        _steel_segment(kit,at,size,bottom,top,lower_paint)
        for end: float in [-1,1]:
            var face := Basis(Vector3.UP,0.0 if end>0.0 else PI)
            var plate := Vector3(at.x,top-.183,at.z+end*(size.z*.5+.002))
            kit._instance(COLUMN_SPLICE,plate,face.scaled_local(Vector3(size.x-.042,.245,.023)),
                lower_paint.lightened(.07),true)
    kit._detail_box("metal",Vector3(at.x,deck+.022,at.z),Vector3(size.x,.044,size.z),
        lower_paint.darkened(.10))
    if posmod(seq,2 if stop_id==SEVENTH else 3)!=0:
        return
    var is_irt := stop_id == SEVENTH
    var use_station_name := is_irt and posmod(seq,4)==2
    for end: float in [-1,1]:
        var plate := Vector3(at.x,deck+(1.57 if is_irt else 1.65),at.z+end*(size.z*.5+.009))
        kit._detail_box(PLATE,plate,Vector3(.247,.242,.016),Color("#212427"))
        var face := Basis(Vector3.UP,0.0 if end>0.0 else PI)
        var legend := kit._label(plate+Vector3.BACK*end*.011,face,
            "Times\nSquare" if use_station_name else "42\nStreet",.00205,Color("#fbf9f2"),
            31,"MidtownColumnFace" if is_irt else "TimesColumnPlate") as Label3D
        legend.outline_size = 0
        legend.visibility_range_end = 27.0


static func _steel_segment(kit: Node3D, at: Vector3, size: Vector3, bottom: float, top: float, paint: Color) -> void:
    kit._box(PLATFORM_STEEL,Vector3(at.x,(bottom+top)*.5,at.z),Vector3(size.x,top-bottom,size.z),paint)


static func column_mesh(kind: String) -> ArrayMesh:
    if kind not in [PLATFORM_STEEL, COLUMN_SPLICE]:
        return null
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var box := BoxMesh.new()
    if kind == PLATFORM_STEEL:
        # Flanges face along the platform; the inset web faces the tracks.
        _mesh_box(surface,box,Vector3.ZERO,Vector3(.22,1.0,.78))
        for end: float in [-1,1]:
            _mesh_box(surface,box,Vector3(0,0,end*.43),Vector3(1,1,.14))
    else:
        _mesh_box(surface,box,Vector3(0,0,.146),Vector3(1,1,.292))
        var rivet := CylinderMesh.new()
        rivet.radial_segments = 8
        rivet.rings = 0
        rivet.cap_bottom = false
        rivet.height = 1.0
        rivet.top_radius = .44
        rivet.bottom_radius = .50
        var head := Basis(Vector3.RIGHT,PI*.5).scaled_local(Vector3(.068,.43,.075))
        for x: float in [-.279,.279]:
            for y: float in [-.337,-.112,.112,.337]:
                surface.append_from(rivet,0,Transform3D(head,Vector3(x,y,.435)))
    var mesh := surface.commit()
    var paint := StandardMaterial3D.new()
    paint.vertex_color_use_as_albedo = true
    paint.roughness = .62
    paint.metallic = .10
    mesh.surface_set_material(0,paint)
    return mesh


static func _mesh_box(surface: SurfaceTool, box: BoxMesh, at: Vector3, size: Vector3) -> void:
    surface.append_from(box,0,Transform3D(Basis.IDENTITY.scaled_local(size),at))


static func column(kit: Node3D, stop_id: String, at: Vector3, size: Vector3, seq: int, deck: float) -> void:
    if stop_id == SHUTTLE:
        _shuttle_column_head(kit,at,size,at.y+size.y*.5)
        return
    if stop_id not in [FLUSHING, PORT_AUTHORITY, BRYANT, FIFTH]:
        return
    if stop_id == FLUSHING:
        _rivet_column(kit,at,size,deck)
    if posmod(seq,3) != 0:
        return
    var copy := "42\nStreet"
    var plate_size := Vector2(.236,.280)
    match stop_id:
        PORT_AUTHORITY:
            copy = "42 St"
        BRYANT:
            copy = "42 St\nBryant\nPark"
            plate_size = Vector2(.274,.325)
        FIFTH:
            copy = "5 Av\nBryant Pk"
            plate_size = Vector2(.361,.280)
    for side: int in [-1,1]:
        var plate := Vector3(at.x + side*(size.x*.5+.013),deck+1.56,at.z)
        kit._detail_box(PLATE,plate,Vector3(.019,plate_size.y,plate_size.x),Color("#212427"))
        var face := Basis(Vector3.UP,side*PI*.5)
        var legend := kit._label(plate+Vector3.RIGHT*side*.014,face,copy,
            .00205,Color("#fbf9f2"),31,"TimesColumnPlate") as Label3D
        legend.outline_size = 0
        legend.visibility_range_end = 27.0


static func _rivet_column(kit: Node3D, at: Vector3, size: Vector3, deck: float) -> void:
    var girder: Color = FINISHES[FLUSHING].girder
    var foot := Vector3(at.x,deck+.11,at.z)
    kit._detail_box("metal",foot,Vector3(size.x+.038,.22,size.z+.049),girder.darkened(.12))
    for side: int in [-1,1]:
        var flange := Vector3(at.x+side*(size.x*.5+.010),at.y,at.z)
        for end: int in [-1,1]:
            var line := flange+Vector3.BACK*end*(size.z*.5-.045)
            kit._detail_box("metal",line,Vector3(.021,size.y-.038,.022),girder.lightened(.12))
            for rivet in range(1,6):
                var y := (at.y-size.y*.5)+size.y*(float(rivet)/6.0)
                kit._detail_box("metal",Vector3(line.x+side*.013,y,line.z),
                    Vector3(.014,.032,.030),girder.darkened(.18))


static func port_authority_downtown_sign(kit: Node3D, stair_head: Vector3, soffit: float, left_wall: float) -> void:
    var board := Vector2(2.12,.382)
    var sign_x := maxf(stair_head.x,left_wall+board.x*.5+.025)
    var at := Vector3(sign_x,soffit-.31,stair_head.z-.25)
    var face := Basis(Vector3.UP,PI)
    kit._place_board(at,face,board,false)
    var ink := Color("#fffdf8")
    var title := kit._label(at+face*Vector3(-.686,.005,.043),face,"Downtown &\nBrooklyn",
        .00315,ink,48,"PortAuthorityStair") as Label3D
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    var width := 1.0
    for line in title.text.split("\n"):
        width = maxf(width,title.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1.0,title.font_size).x)
    title.pixel_size = minf(title.pixel_size,.795/width)
    kit._label(at+face*Vector3(-.866,-.006,.043),face,"↓",.0058,ink,48,"PortAuthorityDown")
    var routes := ["A","C","E"]
    for i in routes.size():
        kit._route_badge(at+face*Vector3(.302+.263*i,0,.047),face,routes[i],.225)
    var hanger := soffit-(at.y+board.y*.5)
    for x: float in [-.60,.60]:
        kit._box("metal",Vector3(at.x+x,soffit-hanger*.50,at.z),Vector3(.043,hanger,.051),Color("#343638"))


static func port_authority_stair_rail(kit: Node3D, foot: Vector3, head: Vector3, incline: Basis) -> void:
    var center := (foot+head)*.50
    var length := foot.distance_to(head)
    var dark := Color("#494b46")
    kit._instance("metal",center+Vector3.UP*.963, incline.scaled_local(Vector3(.063,.048,length)),Color("#aaa9a1"))
    kit._instance("metal",center+Vector3.UP*.19, incline.scaled_local(Vector3(.064,.071,length)),dark)
    var posts := floori(length/.19)
    for i in posts:
        var at := foot.lerp(head,(i+.50)/posts)
        var width := .06 if posmod(i,9)==0 else .024
        kit._box(PORT_AUTHORITY_PICKETS,at+Vector3.UP*.58,Vector3(width,.758,width),dark)


static func island_floor_marking(kit: Node3D, stop_id: String, deck: float, length: float) -> void:
    if stop_id == FIFTH:
        # Match the transverse phase of the adjacent .305 m floor tile.
        kit._deck(FLOOR,Vector3(-.610,deck+.006,0),Vector3(.304,.004,length-.023),Color("#686e72"))


static func shuttle_roof(kit: Node3D, wall_x: float, edge: float, length: float) -> void:
    var steel: Color = FINISHES[SHUTTLE].girder
    var cap_y := SHUTTLE_SLAB_UNDERSIDE+.105
    kit._box(SHUTTLE_SOFFIT,Vector3(0,cap_y,0),Vector3(edge*2.0,.210,length),Color("#938e83"))
    for side: int in [-1,1]:
        var x := side*(wall_x+edge)*.5
        kit._box(SHUTTLE_SOFFIT,Vector3(x,cap_y,0),Vector3(wall_x-edge,.210,length),Color("#333539"))
        kit._box(SHUTTLE_STEEL,Vector3(side*1.275,(SHUTTLE_LAMP_BEAM_UNDERSIDE+SHUTTLE_SLAB_UNDERSIDE)*.5,0),
            Vector3(.265,SHUTTLE_SLAB_UNDERSIDE-SHUTTLE_LAMP_BEAM_UNDERSIDE,length),steel)
    kit._box(SHUTTLE_STEEL,Vector3(.04,(SHUTTLE_COL_BEAM_UNDERSIDE+SHUTTLE_SLAB_UNDERSIDE)*.5,0),
        Vector3(.310,SHUTTLE_SLAB_UNDERSIDE-SHUTTLE_COL_BEAM_UNDERSIDE,length),steel)
    for bay in range(ceili(-length/12.20),floori(length/12.20)+1):
        var z := float(bay)*6.10+2.92
        if absf(z) > length*.5-.18:
            continue
        kit._detail_box(SHUTTLE_STEEL,Vector3(0,SHUTTLE_SLAB_UNDERSIDE-.112,z),
            Vector3(wall_x*2.0,.224,.165),steel)
        kit._detail_box(SHUTTLE_STEEL,Vector3(0,SHUTTLE_SLAB_UNDERSIDE-.229,z),
            Vector3(wall_x*2.0,.044,.226),steel)


static func shuttle_hanger_top(x: float) -> float:
    return SHUTTLE_LAMP_BEAM_UNDERSIDE+.018 if absf(absf(x)-1.275)<.14 else SHUTTLE_SLAB_UNDERSIDE+.01


static func _shuttle_column_head(kit: Node3D, at: Vector3, size: Vector3, top: float) -> void:
    var steel: Color = FINISHES[SHUTTLE].girder
    kit._detail_box(SHUTTLE_STEEL,Vector3(at.x,(SHUTTLE_COL_BEAM_UNDERSIDE+top)*.5,at.z),
        Vector3(size.x,SHUTTLE_COL_BEAM_UNDERSIDE-top+.024,size.z),steel)
    for side: int in [-1,1]:
        _brace(kit,SHUTTLE_STEEL,Vector3(at.x+side*.105,top-.24,at.z),
            Vector3(at.x+side*.64,SHUTTLE_SLAB_UNDERSIDE-.214,at.z),.082,steel)


static func _brace(kit: Node3D, kind: String, foot: Vector3, head: Vector3, thick: float, tint: Color) -> void:
    var rise := head-foot
    kit._instance(kind,(head+foot)*.5,
        Basis(Vector3.BACK,atan2(-rise.x,rise.y)).scaled_local(Vector3(thick,rise.length(),thick)),tint,true)
