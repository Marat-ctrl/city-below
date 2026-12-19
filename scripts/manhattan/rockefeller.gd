extends RefCounted

const MeshBuilder = preload("res://scripts/manhattan/times_square_landmark_east.gd").FacadeMesh
# NYC Building Footprint, BIN, exterior rings and roof heights in feet.
# https://services2.arcgis.com/IsDCghZ73NgoYoz5/arcgis/rest/services/NYC_Building_Footprint/FeatureServer/0
# Local metres rotated 29 degrees from north. Tower rectangles and setbacks are interpretive.
# Architectural heights from https://www.skyscrapercenter.com/complex/220
const HEIGHTS := {1076262:259.1,1022706:229.,1022693:205.,1022678:180.,
    1083860:156.,1077286:149.,1034512:129.,1083861:125.,1034506:122.,
    1077287:85.,1077284:70.}
const BLOCKS = preload("res://data/rockefeller.json")

static func build(root: Node3D, project: Callable, ground: Callable) -> void:
    var origin: Vector3 = project.call(40.75875,-73.97874)
    var axes := Basis(Vector3.UP,deg_to_rad(-29))
    for row: Dictionary in BLOCKS.data:
        var site := Node3D.new()
        site.name = row.name
        root.add_child(site)
        var plan := []
        var outline := PackedVector2Array()
        var grade := 0.
        for pair: Array in row.plan:
            var p := Vector2(pair[0],pair[1])
            plan.append(p)
            var point := origin+axes*Vector3(p.x,0,p.y)
            outline.append(Vector2(point.x,point.z))
            grade += ground.call(point.x,point.z)
        site.global_transform = Transform3D(axes,origin+Vector3.UP*grade/plan.size())
        site.set_meta("footprint_xz",outline)
        site.set_meta("nyc_bin",str(int(row.bin)))
        var h: float = row.height_ft*.3048
        site.set_meta("roof_height_m",h)
        h = HEIGHTS.get(int(row.bin),h)
        site.set_meta("architectural_height_m",h)
        var m := MeshBuilder.new()
        var modern := int(row.bin) in [1022709,1022706,1022693,1022678]
        var c := Color("#a5adb3") if modern else Color("#d6c9af")
        var base := h if row.tower == null else minf(h*.4,9. if modern else 25.)
        m.band(plan,-5.,base,c)
        m.roof(plan,base,c.darkened(.22))
        for i in plan.size():
            var a: Vector2 = plan[i]
            var d: Vector2 = plan[(i+1)%plan.size()]-a
            var w := d.length()-.6
            if w < 1.: continue
            var axis := d.normalized()
            var n := Vector2(axis.y,-axis.x)
            if Geometry2D.is_polygon_clockwise(plan): n = -n
            var face := a+d*.5
            m.panel(face+n*.06,n,.2,5.9,w,Color("#263440"))
            m.panel(face+n*.08,n,6.1,.42,w,Color("#ae854c"))
            for k in range(1,int(w/4)):
                m.panel(face+n*.14+axis*(k*4-w/2),n,0,6.2,.92,c)
            if row.name == "Radio City": continue
            for k in int(w/2.5):
                m.panel(face+n*.08+axis*(k*2.5+1.25-w/2),n,7.,base-7.6,1.42,Color("#394651"))
            for k in range(10,int(base),4):
                m.panel(face+n*.12,n,k,.77,w,c.darkened(.18))
        if row.name == "30 Rockefeller Plaza":
            section(m,Vector2(-150,0),Vector2(39,49),base,69.,c,0)
        if row.name == "Radio City":
            for x in [-117,-96,-75]:
                m.box(Vector3(x,18,-51.8),Vector3(2,27,2),Color("#af3026"))
        if row.tower != null:
            var r: Array = row.tower
            var lo := Vector2(r[0],r[1])
            var hi := Vector2(r[2],r[3])
            var tiers := [[1.,.86],[.87,1.]]
            if modern: tiers = [[1.,1.]]
            if row.name == "30 Rockefeller Plaza": tiers = [[1.,.32],[.94,.76],[.88,.91],[.81,.97],[.69,1.]]
            for tier: Array in tiers:
                section(m,(lo+hi)*.5,(hi-lo)*tier[0],base,h*tier[1],c,4 if modern else 0)
                base = h*tier[1]
        m.install(site,"Facade",1300)


static func section(m: MeshBuilder,center: Vector2,s: Vector2,b: float,t: float,c: Color,style: int) -> void:
    var start := b
    m.box(Vector3(center.x,(start+t)/2,center.y),Vector3(s.x,t-start,s.y),c)
    m.box(Vector3(center.x,t-.3,center.y),Vector3(s.x+.42,.6,s.y+.42),c.lightened(.14))
    for n: Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
        var axis := Vector2(-n.y,n.x)
        var width := absf(axis.dot(s))-2.
        var face := center+n*s*.5
        var glass := Color("#34485a") if style != 4 else Color("#233849")
        var y := b+.5
        var floors := maxi(1,roundi((t-y)/3.85))
        var pitch := (t-y-.8)/floors
        m.panel(face+n*.04,n,y,t-y-.8,width,glass)
        for i in floors:
            m.panel(face+n*.09,n,y+i*pitch,pitch*.32,width,Color("#202e38"))
        var count := int(width/(2.4 if style != 4 else 1.65))
        for i in count+1:
            var pos := face+n*.16+axis*width*(float(i)/count-.5)
            var rib := .26 if style == 4 else (.96 if i%3==0 else .54)
            m.panel(pos,n,y,t-y-.65,rib,c)
            m.panel(pos+n*.02+axis*rib*.42,n,y,t-y-.65,rib*.2,c.darkened(.29))
