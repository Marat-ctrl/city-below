extends RefCounted

const TWENTY_THIRD := "130"
const TWENTY_EIGHTH := "129"
const TWENTY_EIGHTH_STEEL := Color("#42535b")
const GLAZE := "varick_glaze"
const FRIEZE := "varick_frieze"
const CROSSING := "twenty_third_tile_crossing"
const HEX := "twenty_eighth_hex"
const NUMERAL_28_SPACING := 4.572
const TABLET_28_SPACING := 13.716

static var _serif: SystemFont


static func supports(id: String) -> bool:
    return id == TWENTY_THIRD or id == TWENTY_EIGHTH


static func wall(kit: Node3D, id: String, side: int, x: float, y: float, height: float,
        a: float, b: float, deck: float, length: float) -> void:
    var eighth := id == TWENTY_EIGHTH
    var shell := Vector2(a,b)
    var historic := historic_zone(id,shell,length,kit.global_basis.z.z>=0.0)
    var white := Color("#e6e2d9")
    _facing(kit,side,x,y,height,Vector2(a,historic.x),Color("#a6aaa6") if eighth else white)
    _facing(kit,side,x,y,height,historic,white)
    _facing(kit,side,x,y,height,Vector2(historic.y,b),Color("#a6aaa6") if eighth else white)
    var front := x-side*.076
    kit._box(GLAZE,Vector3(front,deck+.098,(a+b)*.5),Vector3(.022,.196,b-a),Color("#55564b"))
    if historic.y-historic.x<.34:
        return
    if eighth: _eighth(kit,side,front,height,historic)
    else: _third(kit,side,front,height,historic)


static func historic_zone(id: String, wall_span: Vector2, length: float, south_positive: bool) -> Vector2:
    var start := -length*.367
    var end := length*.367
    if id == TWENTY_EIGHTH:
        start = -length*.337 if south_positive else -length*.5
        end = length*.5 if south_positive else length*.337
    return Vector2(clampf(start,wall_span.x,wall_span.y),clampf(end,wall_span.x,wall_span.y))


static func _facing(kit: Node3D, side: int, x: float, y: float, height: float,
        span: Vector2, tint: Color) -> void:
    if span.y-span.x>.001:
        kit._box("tile",Vector3(x-side*.047,y,(span.x+span.y)*.5),
            Vector3(.026,height-.024,span.y-span.x),tint)


static func _third(kit: Node3D, side: int, x: float, height: float, span: Vector2) -> void:
    var center := (span.x+span.y)*.5
    var length := span.y-span.x
    var top := height-.553
    _strip(kit,FRIEZE,Vector3(x,top,center),length,.243,Color("#9b9564"))
    _strip(kit,GLAZE,Vector3(x-side*.013,top+.137,center),length,.028,Color("#6f775d"))
    _strip(kit,GLAZE,Vector3(x-side*.013,top-.136,center),length,.027,Color("#626344"))
    _strip(kit,FRIEZE,Vector3(x-side*.018,top+.174,center),length,.045,Color("#7e4f36"))
    _strip(kit,GLAZE,Vector3(x-side*.026,top+.207,center),length,.019,Color("#ba9d67"))
    for n in range(ceili(span.x/1.76),floori(span.y/1.76)+1):
        var z := n*1.76
        if z<span.x+.15 or z>span.y-.15: continue
        for sign: float in [-1,1]:
            var tilt := Basis(Vector3.RIGHT,sign*.59).scaled_local(Vector3(.015,.228,.029))
            kit._instance(CROSSING,Vector3(x-side*.027,top,z),tilt,Color("#575749"),true)
    var face := Basis(Vector3.UP,-side*PI*.5)
    for n in range(ceili((span.x+1.5)/9.6),floori((span.y+1.5)/9.6)+1):
        var z := n*9.6-1.5
        if z<span.x+.25 or z>span.y-.25: continue
        _third_number(kit,side,x,top,z,face)
    for n in range(ceili((span.x+3.1)/16.7),floori((span.y+3.1)/16.7)+1):
        var z := n*16.7-3.1
        if z<span.x+1.22 or z>span.y-1.22: continue
        var center_plate := Vector3(x-side*.025,2.52,z)
        var front := _tablet(kit,side,center_plate,Vector2(2.396,.442),Color("#783e2d"),Color("#7e7852"))
        var label := _text(kit,front + face*Vector3(-.875,-.002,0),face,"23",.574,.286,"PennCeramicName")
        label.set_meta("ceramic_title","23RD STREET")
        _text(kit,front + face*Vector3(-.531,.052,0),face,"RD",.193,.153,"PennCeramicSuffix")
        _text(kit,front + face*Vector3(.398,-.004,0),face,"STREET",1.321,.283,"PennCeramicName")


static func _third_number(kit: Node3D, side: int, x: float, y: float, z: float, face: Basis) -> void:
    var at := Vector3(x-side*.024,y,z)
    kit._detail_box(GLAZE,at,Vector3(.027,.251,.301),Color("#675f46"))
    kit._detail_box(GLAZE,at-Vector3.RIGHT*side*.018,Vector3(.020,.212,.250),Color("#754e39"))
    _text(kit,at-Vector3.RIGHT*side*.034,face,"23",.183,.146,"PennCeramicNumber")


static func _eighth(kit: Node3D, side: int, x: float, height: float, span: Vector2) -> void:
    var center := (span.x+span.y)*.5
    var length := span.y-span.x
    var top := height-.588
    _strip(kit,FRIEZE,Vector3(x,top,center),length,.4572,Color("#536264"))
    for dy: float in [-.166,.164]:
        _strip(kit,GLAZE,Vector3(x-side*.014,top+dy,center),length,.031,Color("#765f4a"))
    for dy: float in [-.217,.218]:
        _strip(kit,GLAZE,Vector3(x-side*.015,top+dy,center),length,.022,Color("#a18a62"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    for n in range(ceili(span.x/NUMERAL_28_SPACING),floori(span.y/NUMERAL_28_SPACING)+1):
        var z := n*NUMERAL_28_SPACING
        if z<span.x+.37 or z>span.y-.37: continue
        var frame := Basis(Vector3.BACK,side*PI*.5)
        var at := Vector3(x-side*.028,top,z)
        kit._instance(HEX,at,frame.scaled_local(Vector3(.334,.036,.389)),Color("#ad8d60"),true)
        kit._instance(HEX,at-Vector3.RIGHT*side*.019,frame.scaled_local(Vector3(.276,.029,.324)),
            Color("#344958"),true)
        _text(kit,at-Vector3.RIGHT*side*.040,face,"28",.210,.173,"PennCeramicNumber")
    for n in range(ceili((span.x+5.0)/TABLET_28_SPACING),floori((span.y+5.0)/TABLET_28_SPACING)+1):
        var z := n*TABLET_28_SPACING-5.0
        if z<span.x+1.25 or z>span.y-1.25: continue
        var at := Vector3(x-side*.025,2.54,z)
        var front := _tablet(kit,side,at,Vector2(2.4384,.408),Color("#344654"),Color("#af9468"))
        var label := _text(kit,front,face,"28TH STREET",2.087,.272,"PennCeramicName")
        label.set_meta("ceramic_title","28TH STREET")


static func column_number(kit: Node3D, id: String, side: int, x: float, y: float, z: float,
        index: int) -> void:
    if not supports(id) or index%2!=0:
        return
    var at := Vector3(x-side*.173,y+.201,z)
    kit._detail_box("wayfinding",at,Vector3(.027,.220,.213),Color("#22272c"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    var label := kit._label(at-Vector3.RIGHT*side*.017,face,"28" if id==TWENTY_EIGHTH else "23",
        .0043,Color("#f1f0eb"),34,"PennColumnNumber") as Label3D
    label.outline_size = 0
    label.visibility_range_end = 25.0


static func _strip(kit: Node3D, kind: String, at: Vector3, length: float, height: float, tint: Color) -> void:
    kit._box(kind,at,Vector3(.023,height,length),tint)


static func _tablet(kit: Node3D, side: int, at: Vector3, size: Vector2, ink: Color, rim: Color) -> Vector3:
    kit._detail_box(GLAZE,at,Vector3(.031,size.y,size.x),rim)
    kit._detail_box(GLAZE,at-Vector3.RIGHT*side*.014,Vector3(.025,size.y-.061,size.x-.084),rim.darkened(.28))
    kit._detail_box(GLAZE,at-Vector3.RIGHT*side*.030,Vector3(.027,size.y-.098,size.x-.138),ink)
    return at-Vector3.RIGHT*side*.050


static func _text(kit: Node3D, at: Vector3, face: Basis, title: String, width: float, height: float,
        label_name: String) -> Label3D:
    if _serif == null:
        _serif = SystemFont.new()
        _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        _serif.font_weight = 500
    var pixels := _serif.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1.0,45)
    var scale := minf(width/maxf(pixels.x,1.0),height/maxf(pixels.y*.69,1.0))
    var label := kit._label(at,face,title,scale,Color("#eee0be"),45,label_name) as Label3D
    label.font = _serif
    label.outline_size = 0
    label.visibility_range_end = 44.0
    return label
