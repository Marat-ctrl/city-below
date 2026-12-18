extends RefCounted

const HOUSTON := "134"
const STONEWALL := "133"
const HOUSTON_STEEL := Color("#b29454")
const STONEWALL_STEEL := Color("#435c4b")
const NAME_TILES := "varick_glaze"
const FRIEZE := "varick_frieze"

static var _serif: SystemFont


static func supports(id: String) -> bool:
    return id == HOUSTON or id == STONEWALL


static func wall(kit: Node3D, id: String, side: int, x: float, y: float, height: float,
        a: float, b: float, floor_y: float) -> void:
    var houston := id == HOUSTON
    var white_tile := Color("#e9e5d7") if houston else Color("#ece3d9")
    var z := (a+b)*.5
    var width := b-a
    kit._box("tile",Vector3(x-side*.047,y,z),Vector3(.026,height-.024,width),white_tile)

    var trim := x-side*.078
    var band_y := height-.584
    var field := Color("#b7a16b") if houston else Color("#a48a61")
    kit._box(FRIEZE,Vector3(trim,band_y,z),Vector3(.025,.206,width),field)
    var ink := Color("#485c61") if houston else Color("#47574a")
    kit._box(NAME_TILES,Vector3(trim-side*.017,band_y+.116,z),Vector3(.023,.039,width),ink)
    var lower := Color("#6a7459") if houston else Color("#88664f")
    kit._box(NAME_TILES,Vector3(trim-side*.017,band_y-.113,z),Vector3(.023,.035,width),lower)
    kit._box(NAME_TILES,Vector3(trim-side*.007,floor_y+.117,z),Vector3(.021,.226,width),
        Color("#4c6676") if houston else Color("#806f5f"))

    var front := trim-side*.038
    var face := Basis(Vector3.UP,-side*PI*.5)
    for i in range(ceili((a+2.7)/17.7),floori((b+2.7)/17.7)+1):
        var plate_z := i*17.7-2.7
        if plate_z<a+1.33 or plate_z>b-1.33: continue
        if houston:
            _tablet(kit,side,front,2.532,plate_z,Vector2(1.89,.36),"HOUSTON ST.",face,
                Color("#364c61"),Color("#caae77"))
        else:
            _tablet(kit,side,front,2.532,plate_z,Vector2(2.45,.54),"CHRISTOPHER ST.\nSHERIDAN SQ.",face,
                Color("#384f45"),Color("#bb9e68"))
    for i in range(ceili((a-1.3)/10.7),floori((b-1.3)/10.7)+1):
        var next_z := i*10.7+1.3
        if next_z<a+.49 or next_z>b-.49: continue
        if houston:
            _tablet(kit,side,front,band_y,next_z,Vector2(.282,.223),"H",face,
                Color("#809fa7"),Color("#c2af7d"))
        elif i%2 == 0:
            _newgate(kit,side,front,band_y,next_z)

    if not houston:
        for i in range(ceili(a/29.0),floori(b/29.0)+1):
            var fan_z := i*29.0
            if fan_z<a+.85 or fan_z>b-.85: continue
            _fan(kit,side,trim,3.54,fan_z)


static func column_face(kit: Node3D, id: String, side: int, x: float, y: float, z: float, index: int) -> void:
    if id != HOUSTON or index%2!=0:
        return
    var at := Vector3(x-side*.156,y+.28,z)
    kit._detail_box("houston_column_plate",at,Vector3(.025,.288,.188),Color("#283236"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    var label := kit._label(at-Vector3.RIGHT*side*.021,face,"Houston\nSt",.00192,
        Color("#f6f2e7"),35,"HoustonColumnName") as Label3D
    label.outline_size = 0
    label.visibility_range_end = 22.0


static func _tablet(kit: Node3D, side: int, x: float, y: float, z: float, size: Vector2,
        title: String, face: Basis, ink: Color, rim: Color) -> void:
    kit._detail_box(NAME_TILES,Vector3(x,y,z),Vector3(.041,size.y+.066,size.x+.063),rim.darkened(.32))
    kit._detail_box(NAME_TILES,Vector3(x-side*.019,y,z),Vector3(.030,size.y+.029,size.x+.028),rim)
    kit._detail_box(NAME_TILES,Vector3(x-side*.034,y,z),Vector3(.029,size.y,size.x),ink)
    var glyph_scale := .00418 if title.length()>1 else .00371
    var color := Color("#e5d3ab") if title.length()>1 else Color("#2d4548")
    var label := kit._label(Vector3(x-side*.057,y,z),face,title,glyph_scale,color,44,"VillageCeramic") as Label3D
    if _serif == null:
        _serif = SystemFont.new()
        _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        _serif.font_weight = 500
    label.font = _serif
    label.outline_size = 0
    label.visibility_range_end = 43.0


static func _newgate(kit: Node3D, side: int, x: float, y: float, z: float) -> void:
    var terra := Color("#a88259")
    var slate := Color("#58463a")
    for row in range(5):
        kit._detail_box("stonewall_newgate_relief",Vector3(x,y-.148+row*.061,z),
            Vector3(.031,.062,.357+row*.032),Color("#657658"))
    var front := x-side*.033
    kit._detail_box("stonewall_newgate_relief",Vector3(front,y-.028,z),Vector3(.025,.122,.346),terra)
    for dz: float in [-.136,.0,.136]:
        kit._detail_box("stonewall_newgate_relief",Vector3(front-side*.019,y+.025,z+dz),
            Vector3(.029,.119,.078),terra.lightened(.084))
        kit._detail_box("stonewall_newgate_relief",Vector3(front-side*.025,y+.082,z+dz),
            Vector3(.024,.037,.089),slate)
    for dz: float in [-.097,-.062,.062,.097]:
        kit._detail_box("stonewall_newgate_relief",Vector3(front-side*.019,y-.004,z+dz),
            Vector3(.019,.032,.018),slate)
    kit._detail_box("stonewall_newgate_relief",Vector3(front-side*.027,y-.060,z),
        Vector3(.018,.074,.047),slate)
    kit._detail_box("stonewall_newgate_relief",Vector3(front-side*.020,y-.102,z),
        Vector3(.020,.022,.376),terra.darkened(.17))


static func _fan(kit: Node3D, side: int, x: float, y: float, z: float) -> void:
    var across := Basis(Vector3.BACK,side*PI*.5)
    var center := Vector3(x-side*.081,y,z)
    kit._detail_box("metal",center+Vector3.RIGHT*side*.037,Vector3(.146,.236,.253),Color("#545652"))
    kit._instance("chambers_pipe",center,across.scaled_local(Vector3(.532,.116,.532)),Color("#7d817d"),true)
    kit._instance("chambers_pipe",center-Vector3.RIGHT*side*.069,across.scaled_local(Vector3(.461,.036,.461)),
        Color("#3d4544"),true)
    for i in range(-4,5):
        var dy := i*.047
        var span := 2.0*sqrt(.206*.206-dy*dy)
        kit._detail_box("metal",center+Vector3(-side*.093,dy,0),Vector3(.019,.014,span),Color("#777d79"))
