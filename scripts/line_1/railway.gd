@tool
extends Node3D
## Static line 1 track. All profiles, fastenings, path curves and collision
## share one set of samples. Regenerate on scene load, including the editor.
const Alignment = preload("res://scripts/line_1/alignment.gd")
const Extrusion = preload("res://scripts/line_1/extrusion.gd")
const RAIL := (1.435 + 0.06985) / 2.0
const SPACING := 0.6096
const SIDES := [-1, 1]

var layout: Alignment
var palette := {}
var fastener: Mesh
var bracket: Mesh
var uptown: Curve3D
var downtown: Curve3D

func _ready() -> void:
    if layout != null: return
    var sf: Node3D = $"../SouthFerry"
    var rc: Node3D = $"../RectorSt"
    build(Alignment.new(sf.transform,rc.transform),sf.get_node("Model"),rc.get_node("Model"))

func build(alignment: Alignment, sf: Node, rc: Node) -> void:
    layout = alignment
    _load_parts(sf)
    _load_parts(rc)
    _slab()
    for side: int in SIDES:
        _main(side)
    _crossing()

func _load_parts(model: Node) -> void:
    var seen := {}
    for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
        var mesh := part.mesh
        if seen.has(mesh): continue
        seen[mesh] = true
        if part.name.begins_with("GEO-Direct fastening") and not fastener: fastener = mesh
        if part.name.begins_with("GEO-Insulator") and not bracket: bracket = mesh
        for i in mesh.get_surface_count():
            var mat := mesh.surface_get_material(i)
            palette[mat.resource_name.trim_prefix("CB_")] = mat

func _slab() -> void:
    var ext := Extrusion.new()
    var axis := layout.center
    var right := layout.normals
    # Taper the island throat before the points. The slab meets the station
    # foundations at -0.45 m and sits directly on the preview ground.
    var sides := [PackedVector3Array(), PackedVector3Array()]
    for i in axis.size():
        var taper := smoothstep(500.0,527.89916,layout.northing(i))
        var w := float(layout.offset[i]) + lerpf(2.18, 1.7287, taper)
        sides[0].append(axis[i]-right[i]*w)
        sides[1].append(axis[i]+right[i]*w)
    # Span both variable-width edge lines with a horizontal deck.
    var deck := Extrusion.Surface.new()
    for i in axis.size():
        var n := deck.positions.size()
        for edge in sides:
            var p: Vector3 = edge[i] - Vector3.UP*0.45
            deck.positions.append(p)
            deck.normals.append(Vector3.UP)
            deck.uv.append(Vector2(p.x,p.z)*0.46)
        if i > 0: deck.triangles.append_array(PackedInt32Array([n-1,n-2,n, n-1,n,n+1]))
    ext.batches["invert"] = deck
    for side: int in SIDES:
        var rim: PackedVector3Array = sides[0 if side < 0 else 1]
        ext.bar("invert",rim,right,-side*0.045,0.09,-0.69,-0.451,0,axis.size()-1)
    ext.finish(self, "Invert", palette)

func _main(side: int) -> void:
    var path := Path3D.new()
    path.name = "Uptown4A" if side > 0 else "Downtown1A"
    add_child(path)
    var axis := layout.road(side)
    var right := Alignment.rights(axis)
    right[0] = layout.normals[0]
    right[-1] = layout.normals[-1]
    path.curve = layout.route(axis, side)
    if side == 1: uptown = path.curve
    else: downtown = path.curve
    var last := axis.size()-1
    var change := last
    while (layout.northing(change) if layout.is_fitted() else -axis[change].z) > 415.0: change -= 1
    var ext := Extrusion.new()
    ext.bar("concrete",axis,right,0,2.88,-0.45,-0.324,0,change)
    ext.bar("invert",axis,right,0,2.88,-0.45,-0.324,change,last)
    for way: int in SIDES:
        ext.rail(axis,right,way*RAIL,0,last)
        ext.bar("dark",axis,right,way*1.25,0.155,-0.327,-0.315,0,last)
        for k in range(-1,2):
            ext.bar("railseat",axis,right,way*1.25+k*0.045,0.014,-0.319,-0.301,0,last)
    # Cable troughs and concrete walkways end before the narrower opening at Rector.
    var end_walk := last
    while (layout.northing(end_walk) if layout.is_fitted() else -axis[end_walk].z) > 506.0: end_walk -= 1
    ext.bar("invert",axis,right,side*1.86,0.586,-0.451,0.016,0,end_walk)
    ext.bar("concrete",axis,right,side*1.86,0.593,0.016,0.092,0,end_walk)
    for k in range(3):
        ext.bar("black",axis,right,side*2.081,0.082,0.095+k*0.066,0.15+k*0.066,0,end_walk)
    # The covered contact rail is outboard at the island, inboard at the side
    # platforms. Break and ramp the ends instead of cutting through the running rails.
    _contact(ext,axis,right,side,0,change)
    _contact(ext,axis,right,-side,change+6,last)
    ext.finish(path, "RailAndBed", palette)
    _supports(path,axis,right,side,change)

func _contact(ext: Extrusion, axis: PackedVector3Array, right: PackedVector3Array,
        side: int, first: int, last: int) -> void:
    var ramp := axis.duplicate()
    for i in range(3):
        var depression := Vector3.DOWN * (3-i)*0.038
        if first > 0: ramp[first+i] += depression
        if last < axis.size()-1: ramp[last-i] += depression
    var x := 1.35 * side
    ext.bar("iron",ramp,right,x,0.074,-0.002,0.12,first,last)
    ext.bar("third",ramp,right,x,0.123,0.113,0.141,first,last)
    ext.bar("lined" if first == 0 else "railseat",ramp,right,x,0.24,0.34,0.38,first,last)

func _instances(parent: Node3D, label: String, mesh: Mesh, poses: Array[Transform3D]) -> void:
    if poses.is_empty(): return
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = poses.size()
    for i in poses.size(): batch.set_instance_transform(i, poses[i])
    var obj := MultiMeshInstance3D.new()
    obj.name = label
    obj.multimesh = batch
    if mesh == fastener or mesh == bracket:
        obj.visibility_range_end = 130.0
        obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(obj)
    poses.clear()

func _supports(parent: Node3D, axis: PackedVector3Array, right: PackedVector3Array, side: int, change: int) -> void:
    var ties: Array[Transform3D] = []
    var insulators: Array[Transform3D] = []
    var length := 0.0
    var next := 0.3632
    var order := 0
    for i in range(1,axis.size()):
        var step := axis[i-1].distance_to(axis[i])
        while next < length+step:
            var t := (next-length)/step
            var point := axis[i-1].lerp(axis[i],t)
            var r := right[i-1].lerp(right[i],t).normalized()
            var basis := Basis(r, Vector3.UP, r.cross(Vector3.UP))
            if i <= layout.diamond_begin or i > layout.diamond_end:
                if i < axis.size()-1 or (1-t)*step > 0.35:
                    ties.append(Transform3D(basis,point))
            if order%5 == 0 and (i < change-2 or i > change+9):
                var power_side := side if i < change else -side
                var b := basis if power_side > 0 else basis.rotated(Vector3.UP,PI)
                insulators.append(Transform3D(b,point + r*power_side*1.35))
            next += SPACING
            order += 1
        length += step
        if i%80 == 0 or i == axis.size()-1:
            _instances(parent, "Ties%d" % i, fastener,ties)
            _instances(parent, "Insulators%d" % i, bracket,insulators)

func _box(size: Vector3, key: String) -> BoxMesh:
    var box := BoxMesh.new()
    box.size = size
    box.material = palette[key]
    return box

func _crossing() -> void:
    var crossing := Node3D.new()
    crossing.name = "SouthFerryScissors"
    add_child(crossing)
    var start := layout.center[layout.diamond_begin]
    var finish := layout.center[layout.diamond_end]
    var forward := (finish-start).normalized()
    var right := forward.cross(Vector3.UP)
    var frame := Basis(right,Vector3.UP,-forward)
    var ext := Extrusion.new()
    var steps := 440
    # Both diagonals join tangentially. Keep the two through roads continuous.
    var axis := PackedVector3Array()
    for i in range(steps+1):
        var along := float(i)/steps
        var sample := lerpf(layout.diamond_begin,layout.diamond_end,along)
        var first := floori(sample)
        axis.append(layout.center[first].lerp(layout.center[mini(first+1,layout.diamond_end)],sample-first)
            if layout.is_fitted() else start.lerp(finish,along))
    var r := Alignment.rights(axis)
    ext.bar("invert",axis,r,0,1.02,-0.45,-0.324,0,steps)
    var ties: Array[Transform3D] = []
    var plates: Array[Transform3D] = []
    for i in range(72):
        var at := start.lerp(finish,(i+0.5)/72.0)
        ties.append(Transform3D(frame,at-Vector3.UP*0.249))
        for side: int in SIDES:
            for hand: int in SIDES:
                var x := (Alignment.HALF_RECT*side+RAIL*hand)
                plates.append(Transform3D(frame,at+right*x-Vector3.UP*0.165))
    _instances(crossing, "SwitchTimbers", _box(Vector3(6.11,0.15,0.249),"iron"),ties)
    _instances(crossing, "Soleplates", _box(Vector3(0.332,0.018,0.215),"railseat"),plates)
    for side: int in SIDES:
        var diagonal := PackedVector3Array()
        for i in axis.size():
            var t := float(i)/steps
            var x := side * Alignment.HALF_RECT * (1-2*t*t*(3-2*t))
            diagonal.append(axis[i]+right*x)
        var local_r := Alignment.rights(diagonal)
        for hand: int in SIDES:
            # Plates below the diverging rails meet the same timber grid.
            for k in range(72):
                var idx := roundi((k+0.5)*steps/72.0)
                var seat := diagonal[idx] + local_r[idx]*hand*RAIL
                var lateral := absf((seat-axis[idx]).dot(right))
                if absf(absf(lateral - Alignment.HALF_RECT) - RAIL) > 0.30:
                    plates.append(Transform3D(frame,seat-Vector3.UP*0.165))
            var begin := -1
            for i in diagonal.size():
                var lateral := (diagonal[i]-axis[i]).dot(right)
                var rail_x := lateral+hand*RAIL*local_r[i].dot(right)
                # Clip the turnout rails against the running heads and the other
                # diagonal. Leave flangeways at all four frogs and the centre diamond.
                var gap := minf(absf(absf(rail_x)-(Alignment.HALF_RECT-RAIL)),absf(absf(rail_x)-(Alignment.HALF_RECT+RAIL)))
                if side == -1:
                    gap = minf(gap,absf(absf(rail_x+lateral)-RAIL*local_r[i].dot(right)))
                if gap > 0.108:
                    if begin < 0: begin = i
                elif begin >= 0:
                    if i-begin > 1: ext.rail(diagonal,local_r,hand*RAIL,begin,i-1)
                    begin = -1
        var check_x := side*(Alignment.HALF_RECT+RAIL-0.125)
        for j in [0,1]:
            var n: int = 189 if j == 0 else steps-189
            ext.bar("iron",axis,r,check_x,0.063,-0.156,-0.008,n-19,n+19)
            var machine := start.lerp(finish,0.076 if j == 0 else 0.924)
            var motor := machine+right*side*3.73
            var poses: Array[Transform3D] = [Transform3D(frame,motor+Vector3.UP*0.204)]
            _instances(crossing, "PointMotor", _box(Vector3(0.409,0.23,0.78),"blackgreen"),poses)
            poses.append(Transform3D(frame,motor+Vector3.UP*0.338))
            _instances(crossing, "MotorLid", _box(Vector3(0.43,0.046,0.813),"nickel"),poses)
            for d: int in SIDES:
                poses.append(Transform3D(frame,machine+right*side*2.347+forward*d*0.276-Vector3.UP*0.221))
            _instances(crossing, "ThrowBars", _box(Vector3(2.612,0.065,0.072),"steel"),poses)
    _instances(crossing, "SlidePlates", _box(Vector3(0.31,0.018,0.215),"railseat"),plates)
    ext.finish(crossing,"TurnoutRails",palette)
