extends RefCounted

const FIFTIETH := "126"
const COLUMBUS := "125"
const FIFTIETH_STEEL := Color("#36525f")
const COLUMBUS_STEEL := Color("#617550")
const IRON := "early_irt_iron"
const FRAME := "fiftieth_blue_trim"
const CARAVEL := "columbus_caravel"
const GLAZE := "varick_glaze"
const FRIEZE := "varick_frieze"
const COLUMBUS_PITCH := 4.572
const COLUMBUS_HISTORIC_HALF := 30.48

static var _serif: SystemFont


static func supports(id: String) -> bool:
    return id == FIFTIETH or id == COLUMBUS


static func column(kit: Node3D, id: String, side: int, at: Vector3, height: float,
        deck: float, lamp: float, index: int, steel: Color) -> void:
    kit._instance(IRON,at,Basis.IDENTITY.scaled_local(Vector3(.30,height,.263)),steel)
    for end: float in [deck+.053,lamp-.055]:
        kit._instance(IRON,Vector3(at.x,end,at.z),Basis.IDENTITY.scaled_local(Vector3(.352,.105,.321)),
            steel.lightened(.11),true)
        kit._instance(IRON,Vector3(at.x,end+(.070 if end<deck+.10 else -.070),at.z),
            Basis.IDENTITY.scaled_local(Vector3(.331,.048,.295)),steel.lightened(.06),true)
    if index%2!=0:
        return
    var plate := Vector3(at.x-side*.157,at.y+.224,at.z)
    var face := Basis(Vector3.UP,-side*PI*.5)
    kit._detail_box("wayfinding",plate,Vector3(.020,.290,.210),Color("#232a2c"))
    var title := "50\nStreet" if id == FIFTIETH else "59\nStreet"
    var label := kit._label(plate-Vector3.RIGHT*side*.014,face,title,.00242,
        Color("#f1f0e9"),34,"EarlyIrtColumnName") as Label3D
    label.outline_size = 0
    label.visibility_range_end = 29.0


static func wall_fiftieth(kit: Node3D, side: int, x: float, y: float, span: float,
        a: float, b: float, deck: float) -> void:
    var length := b-a
    var middle := (a+b)*.5
    var face := Basis(Vector3.UP,-side*PI*.5)
    var at := x-side*.071
    var blue := Color("#4b657e")
    var trim_y := span-.696
    var low := deck+.802
    var high := trim_y-.054
    kit._box("brick",Vector3(x-side*.046,y,middle),Vector3(.024,span-.024,length),Color("#e9e3ce"))
    kit._box("brick",Vector3(at,(low+deck)*.5,middle),Vector3(.021,low-deck,length),Color("#ac9270"))
    for mark: float in [low,high]:
        kit._box(FRAME,Vector3(at-side*.017,mark,middle),Vector3(.021,.071,length),blue)
    for i in range(ceili((a+2.10)/6.44),floori((b+2.10)/6.44)+1):
        var z := i*6.44-2.10
        if z<a+.092 or z>b-.092: continue
        kit._detail_box(FRAME,Vector3(at-side*.018,(low+high)*.5,z),
            Vector3(.026,high-low-.070,.095),blue.darkened(.06))
    for i in range(ceili((a+5.25)/20.60),floori((b+5.25)/20.60)+1):
        var z := i*20.60-5.25
        if z<a+1.24 or z>b-1.24: continue
        var mid := Vector3(at-side*.029,trim_y+.137,z)
        var width := 2.284
        var h := .584
        kit._detail_box("large_tile",mid,Vector3(.036,h,width),Color("#23533e"))
        kit._detail_box("large_tile",mid-Vector3.RIGHT*side*.021,Vector3(.028,.403,width-.260),Color("#365a79"))
        for v in [-1,1]:
            for u in [-1,1]:
                kit._detail_box(GLAZE,mid+Vector3(-side*.022,v*.249,u*1.078),
                    Vector3(.030,.085,.131),Color("#9d5037"))
        var front := mid-Vector3.RIGHT*side*.042
        var label := _letter(kit,front+face*Vector3(-.662,-.011,0),face,"50",.511,.302,Color("#ebd8a8"))
        label.set_meta("ceramic_title","50TH ST")
        _letter(kit,front+face*Vector3(-.211,.073,0),face,"TH",.250,.169,Color("#ebd8a8"))
        _letter(kit,front+face*Vector3(.565,-.013,0),face,"ST",.569,.302,Color("#ebd8a8"))


static func wall_columbus(kit: Node3D, side: int, x: float, y: float, span: float,
        a: float, b: float, deck: float) -> void:
    var length := b-a
    var middle := (a+b)*.5
    var face := Basis(Vector3.UP,-side*PI*.5)
    var at := x-side*.072
    var bricked := Color("#a18155")
    var white_tile := Color("#ebe8dc")
    var marble := Color("#a09e8e")
    var green := Color("#4e6350")
    kit._box("brick",Vector3(x-side*.047,y,middle),Vector3(.026,span-.024,length),white_tile)
    var historic := Vector2(clampf(-COLUMBUS_HISTORIC_HALF,a,b),clampf(COLUMBUS_HISTORIC_HALF,a,b))
    var historic_width := historic.y-historic.x
    var rail := deck+.819
    var frieze_y := span-.513
    for later: Vector2 in [Vector2(a,historic.x),Vector2(historic.y,b)]:
        if later.y-later.x<.006: continue
        kit._box("brick",Vector3(at,deck+.102,(later.x+later.y)*.5),Vector3(.022,.204,later.y-later.x),
            Color("#7d7160"))
    if historic_width<.20: return
    var hz := (historic.x+historic.y)*.5
    kit._box("brick",Vector3(at,(deck+rail)*.5,hz),Vector3(.028,rail-deck,historic_width),bricked)
    kit._box("wtc_marble",Vector3(at-side*.015,rail+.050,hz),Vector3(.042,.109,historic_width),marble)
    kit._box(GLAZE,Vector3(at,frieze_y,hz),Vector3(.029,.309,historic_width),green)
    for rim: float in [-.151,.159]:
        kit._box(FRIEZE,Vector3(at-side*.018,frieze_y+rim,hz),
            Vector3(.020,.029,historic_width),Color("#858268"))
    for i in range(ceili(historic.x/COLUMBUS_PITCH),floori(historic.y/COLUMBUS_PITCH)+1):
        var z := i*COLUMBUS_PITCH
        if z<historic.x+.34 or z>historic.y-.34: continue
        kit._detail_box("brick",Vector3(at,(rail+frieze_y)*.5,z),
            Vector3(.024,frieze_y-rail-.237,.174),bricked.lightened(.09))
        _ship(kit,side,Vector3(at-side*.022,frieze_y-.032,z))
    for n in range(ceili((historic.x+2.29)/13.716),floori((historic.y+2.29)/13.716)+1):
        var z := n*13.716-2.29
        if z<historic.x+1.68 or z>historic.y-1.68: continue
        var mid := Vector3(at-side*.023,2.799,z)
        kit._detail_box(GLAZE,mid,Vector3(.034,.526,3.376),Color("#687369"))
        kit._detail_box(FRIEZE,mid-Vector3.RIGHT*side*.017,Vector3(.031,.455,3.282),Color("#b7ad88"))
        kit._detail_box(GLAZE,mid-Vector3.RIGHT*side*.035,Vector3(.028,.321,3.070),Color("#34483e"))
        var label := _letter(kit,mid-Vector3.RIGHT*side*.054,face,"COLUMBUS CIRCLE",2.86,.236,Color("#eee7cd"))
        label.set_meta("ceramic_title","COLUMBUS CIRCLE")


static func _ship(kit: Node3D, side: int, mid: Vector3) -> void:
    var timber := Color("#926855")
    var sail := Color("#d8c99e")
    var sea := Color("#597965")
    kit._detail_box(CARAVEL,mid,Vector3(.034,.372,.398),Color("#716b55"))
    var inner := mid-Vector3.RIGHT*side*.025
    kit._detail_box(CARAVEL,inner,Vector3(.027,.310,.335),Color("#354a4c"))
    var front := inner-Vector3.RIGHT*side*.021
    kit._detail_box(CARAVEL,front+Vector3(0,-.076,0),Vector3(.022,.052,.317),sea)
    kit._detail_box(CARAVEL,front+Vector3(0,-.039,.016),Vector3(.024,.043,.194),timber)
    for j: float in [-1,0,1]:
        var z := j*.057
        var mast := front+Vector3(-side*.011,.035,z)
        var tall := .128 if j==0 else .109
        kit._detail_box(CARAVEL,mast,Vector3(.016,tall,.009),timber.lightened(.21))
        var foot := mast+Vector3(-side*.009,.020,z*.06+.012*side)
        kit._instance(CARAVEL,foot,Basis(Vector3.RIGHT,side*.212).scaled_local(Vector3(.018,tall*.629,.038)),
            sail.darkened(absf(j)*.09),true)


static func _letter(kit: Node3D, at: Vector3, face: Basis, title: String, width: float, height: float,
        ink: Color) -> Label3D:
    if _serif == null:
        _serif = SystemFont.new()
        _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        _serif.font_weight = 500
    var px := _serif.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1.0,45)
    var scale := minf(width/maxf(px.x,1.0),height/maxf(px.y*.69,1.0))
    var label := kit._label(at,face,title,scale,ink,45,"EarlyIrtCeramic") as Label3D
    label.font = _serif
    label.outline_size = 0
    label.visibility_range_end = 53.0
    return label
