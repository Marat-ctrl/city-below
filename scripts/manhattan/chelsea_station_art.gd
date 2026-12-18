extends RefCounted

const FOURTEENTH := "132"
const EIGHTEENTH := "131"
const FOURTEENTH_STEEL := Color("#3d536c")
const EIGHTEENTH_STEEL := Color("#b5aa92")
const GLAZE := "varick_glaze"
const FRIEZE := "varick_frieze"

static var _serif: SystemFont


static func fourteenth_wall(kit: Node3D, side: int, outer: float, length: float) -> void:
    var wall := outer-side*.105
    var y := 3.34
    kit._box(FRIEZE,Vector3(wall,y,0),Vector3(.026,.243,length-.22),Color("#977b53"))
    for dy: float in [-.144,.141]:
        kit._box(GLAZE,Vector3(wall-side*.016,y+dy,0),Vector3(.020,.037,length-.22),Color("#715e49"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    for i in range(-floori(length/24.4),floori(length/24.4)+1):
        var z := i*12.2
        _tablet(kit,side,wall-side*.032,y+.012,z,Vector2(.360,.304),"14",face,
            Color("#43565b"),Color("#c5a677"),.0051)


static func eighteenth_facing(kit: Node3D, side: int, x: float, y: float, height: float,
        a: float, b: float, deck: float, length: float) -> void:
    var width := b-a
    kit._box("tile",Vector3(x-side*.047,y,(a+b)*.5),Vector3(.026,height-.024,width),Color("#e9e4d8"))
    var wall := x-side*.078
    kit._box(GLAZE,Vector3(wall,deck+.102,(a+b)*.5),Vector3(.023,.203,width),Color("#777464"))
    var zones := eighteenth_zones(Vector2(a,b),length,kit.global_basis.z.z>=0.0)
    var north := zones[0].x
    var south := zones[0].y
    var newer_start := zones[1].x
    var newer_end := zones[1].y
    if newer_end-newer_start>.14:
        kit._box("eighteenth_extension_band",Vector3(wall,height-.563,(newer_start+newer_end)*.5),
            Vector3(.026,.093,newer_end-newer_start),Color("#849394"))
    if south-north<.245: return
    var top := height-.584
    var old_length := south-north
    var middle := (south+north)*.5
    kit._box(FRIEZE,Vector3(wall,top,middle),Vector3(.027,.237,old_length),Color("#a18155"))
    for dy: float in [-.131,.134]:
        kit._box(GLAZE,Vector3(wall-side*.013,top+dy,middle),
            Vector3(.020,.031,old_length),Color("#645a59"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    for i in range(ceili((north+1.8)/10.7),floori((south+1.8)/10.7)+1):
        var z := i*10.7-1.8
        if z<north+.38 or z>south-.38: continue
        _tablet(kit,side,wall-side*.038,top,z,Vector2(.286,.251),"18",face,
            Color("#7d6250"),Color("#c3a074"),.0038)
    for i in range(ceili((north+5.3)/17.7),floori((south+5.3)/17.7)+1):
        var z := i*17.7-5.3
        if z<north+1.19 or z>south-1.19: continue
        _tablet(kit,side,wall-side*.038,2.52,z,Vector2(2.218,.401),"18TH STREET",face,
            Color("#4c504d"),Color("#c9aa77"),.0043)


static func eighteenth_zones(wall: Vector2, length: float, south_positive: bool) -> Array[Vector2]:
    var split := length*.278
    var at := clampf(split if south_positive else -split,wall.x,wall.y)
    if south_positive:
        return [Vector2(wall.x,at),Vector2(at,wall.y)]
    return [Vector2(at,wall.y),Vector2(wall.x,at)]


static func column_plate(kit: Node3D, id: String, side: int, x: float, y: float, z: float, index: int) -> void:
    var express := id == FOURTEENTH
    if (not express and id!=EIGHTEENTH) or index%2!=0:
        return
    var point := Vector3(x-side*.160,y+.27,z)
    var kind := "fourteenth_column_plate" if express else "eighteenth_column_plate"
    kit._detail_box(kind,point,Vector3(.029,.278,.219),Color("#292e33"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    var label := kit._label(point-Vector3.RIGHT*side*.021,face,"14 St" if express else "18 St",.0022,
        Color("#f6f1e7"),35,"ChelseaColumnName") as Label3D
    label.outline_size = 0
    label.visibility_range_end = 24.0
    if express:
        var brace := Basis(Vector3.BACK,-side*.63).scaled_local(Vector3(.091,.219,.225))
        kit._instance("metal",Vector3(x-side*.121,3.722,z),brace,FOURTEENTH_STEEL,true)


static func _tablet(kit: Node3D, side: int, x: float, y: float, z: float, size: Vector2, title: String,
        face: Basis, ink: Color, rim: Color, scale: float) -> void:
    kit._detail_box(GLAZE,Vector3(x,y,z),Vector3(.039,size.y+.047,size.x+.063),rim.darkened(.29))
    kit._detail_box(GLAZE,Vector3(x-side*.018,y,z),Vector3(.030,size.y+.021,size.x+.031),rim)
    kit._detail_box(GLAZE,Vector3(x-side*.034,y,z),Vector3(.029,size.y,size.x),ink)
    var label := kit._label(Vector3(x-side*.058,y,z),face,title,scale,Color("#ebd7b0"),45,"ChelseaCeramic") as Label3D
    if _serif == null:
        _serif = SystemFont.new()
        _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        _serif.font_weight = 500
    label.font = _serif
    label.outline_size = 0
    label.visibility_range_end = 48.0
