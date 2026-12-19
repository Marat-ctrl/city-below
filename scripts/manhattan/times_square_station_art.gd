extends RefCounted

const SEVENTH := "127"
const BROADWAY := "R16"
const FLUSHING := "725"
const SHUTTLE := "902"
const PORT_AUTHORITY := "A27"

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
}
const STEEL_BAY := 1.524
const MOSAIC_PITCH := STEEL_BAY * 3.0
const WALL_TILE := "tile"
const MOSAIC := "varick_frieze"
const WARNING := "times_track_warning"
const PLATE := "wayfinding"
const FLOOR := "times_square_floor"

static var _serif: SystemFont


static func palette(stop_id: String) -> Dictionary:
    return FINISHES.get(stop_id, {})


static func floor_kind(stop_id: String, standard: String) -> String:
    return FLOOR if stop_id in [BROADWAY, FLUSHING, SHUTTLE, PORT_AUTHORITY] else standard


# wall_x is the inside face of the existing trackside shell, not its center.
static func wall(kit: Node3D, stop_id: String, side: int, wall_x: float, z_span: Vector2, height: float) -> bool:
    if stop_id not in [BROADWAY, FLUSHING, SHUTTLE, PORT_AUTHORITY]:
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
    if stop_id == PORT_AUTHORITY:
        _strip(kit,"structure",side,wall_x,lining,.36,.72,Color("#323537"),.029)
        _strip(kit,MOSAIC,side,wall_x,lining,mantle,.284,Color("#22211f"),.029)
        _strip(kit,MOSAIC,side,wall_x,lining,mantle,.198,Color("#574168"),.043)
        return true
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
    if stop_id in [BROADWAY, FLUSHING]:
        _heritage(kit,stop_id,side,wall_x,lining,mantle)
    return true


static func _strip(kit: Node3D, kind: String, side: int, wall_x: float, z_span: Vector2, y: float,
        height: float, tint: Color, lip := .011) -> void:
    kit._box(kind,Vector3(wall_x - side * lip,y,(z_span.x+z_span.y)*.5),
        Vector3(.018,height,z_span.y-z_span.x),tint)


static func _heritage(kit: Node3D, stop_id: String, side: int, wall_x: float, z_span: Vector2, y: float) -> void:
    var is_broadway := stop_id == BROADWAY
    var trim := Color("#74816a") if is_broadway else Color("#8e8564")
    var label := "42" if is_broadway else "TS"
    _strip(kit,MOSAIC,side,wall_x,z_span,y,.242,trim,.027)
    for dy: float in [-.125,.125]:
        _strip(kit,MOSAIC,side,wall_x,z_span,y+dy,.035,trim.darkened(.21),.039)
    var rotation := Basis(Vector3.UP,-side*PI*.5)
    for row in range(ceili(z_span.x / MOSAIC_PITCH),floori(z_span.y / MOSAIC_PITCH)+1):
        var z := float(row) * MOSAIC_PITCH + STEEL_BAY*.5
        if z < z_span.x + .34 or z > z_span.y - .34:
            continue
        var plaque := Vector3(wall_x-side*.045,y-.015,z)
        kit._detail_box(MOSAIC,plaque,Vector3(.020,.337,.585),Color("#8c805c"))
        kit._detail_box(MOSAIC,plaque-Vector3.RIGHT*side*.013,Vector3(.015,.276,.513),
            Color("#344561") if is_broadway else Color("#536953"))
        var letters := kit._label(plaque-Vector3.RIGHT*side*.029,rotation,label,
            .0053,Color("#eee4ca"),46,"TimesTerraCotta") as Label3D
        if _serif == null:
            _serif = SystemFont.new()
            _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        letters.font = _serif
        letters.outline_size = 0
        letters.visibility_range_end = 42.0


static func column(kit: Node3D, stop_id: String, at: Vector3, size: Vector3, seq: int, deck: float) -> void:
    if stop_id not in [BROADWAY, FLUSHING, PORT_AUTHORITY]:
        return
    var top := at.y + size.y*.5
    if stop_id == BROADWAY:
        var split := minf(deck + 1.66,top-.10)
        kit._detail_box("metal",Vector3(at.x,(split+top)*.5,at.z),
            Vector3(size.x+.014,top-split,size.z+.018),Color("#bcb39e"))
    if stop_id == FLUSHING:
        _rivet_column(kit,at,size,deck)
    if posmod(seq,3) != 0:
        return
    var copy := "42 St" if stop_id == PORT_AUTHORITY else "42\nStreet"
    for side: int in [-1,1]:
        var plate := Vector3(at.x + side*(size.x*.5+.013),deck+1.56,at.z)
        kit._detail_box(PLATE,plate,Vector3(.019,.280,.236),Color("#212427"))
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
