@tool
extends Node3D
## The same transverse frames drive the walls, rail bed, crossover and fixtures.
const Alignment := preload("res://scripts/line_1/alignment.gd")
const Extrusion := preload("res://scripts/line_1/extrusion.gd")
const SIDES := [-1, 1]
const UP := Vector3.UP
const Car := preload("res://scripts/trains/r62a_car.gd")
const PARTITION_LAYER := 1 << 2
var line: Alignment
var materials := {}
var boxes := {}
var shell := Extrusion.new()

func _ready() -> void:
    if line != null: return
    build($"../Railway")

func build(railway: Node3D) -> void:
    line = railway.layout
    materials = railway.palette.duplicate()
    var cement := StandardMaterial3D.new()
    cement.albedo_texture = preload("res://materials/lining.jpg")
    cement.uv1_scale = Vector3(1.0/4.86, 1.0/12.192, 1)
    cement.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    cement.roughness = 0.87
    materials.lining = cement
    var grime := cement.duplicate() as StandardMaterial3D
    grime.albedo_color = Color("aaa7a0")
    materials.soot = grime
    var green := StandardMaterial3D.new()
    green.albedo_color = Color("3df993")
    green.emission_enabled = true
    green.emission = green.albedo_color
    green.emission_energy_multiplier = 6
    materials.clear = green
    _enclose()
    _equipment()

func _enclose() -> void:
    var right := line.normals
    var last := line.center.size()-1
    var edges := [PackedVector3Array(), PackedVector3Array()]
    var roof := Extrusion.Surface.new()
    var chain := 0.0
    var divider := line.diamond_end+10
    var posts := divider
    for i in line.center.size():
        var p := line.center[i]
        if i: chain += p.distance_to(line.center[i-1])
        if line.northing(i)<380: posts = i
        var n := roof.positions.size()
        var width := _width(i)
        for side: int in SIDES:
            var foot := p+right[i]*width*side
            edges[0 if side<0 else 1].append(foot)
            roof.positions.append(foot+UP*4.32)
            roof.normals.append(-UP)
            roof.uv.append(Vector2(width*side,chain))
        if i: roof.triangles.append_array(PackedInt32Array([n-2,n-1,n,n,n-1,n+1]))
    shell.batches.soot = roof
    for side: int in SIDES:
        var edge: PackedVector3Array = edges[0 if side<0 else 1]
        shell.bar("lining",edge,right,.11*side,.22,-.54,4.38,0,last)
        shell.bar("iron",edge,right,-.058*side,.12,3.98,4.32,0,last)
        # Angled haunch, cable rack, water main and emergency handrail.
        shell.sweep("soot",edge,right,[Vector2(-.37,4.32), Vector2(0,3.945), Vector2(.37,4.32)],0,last)
        for j in 6:
            shell.bar("black",edge,right,-.079*side,.081,.57+j*.091,.64+j*.091,0,last)
        for j in 3:
            _pipe(edge,-.109*side,2.96+j*.143,.055,"iron" if j else "burgundy")
        _pipe(edge,-.133*side,1.34,.028,"nickel")
    # Open switch chamber, then a dividing wall, then I-beams at Greenwich St.
    var partition := Extrusion.new()
    partition.bar("soot",line.center,right,0,.26,-.46,4.32,divider,posts)
    partition.finish(self,"BorePartition",materials)
    $BorePartition.layers |= PARTITION_LAYER
    shell.bar("iron",line.center,right,0,.34,3.86,4.32,posts,last)
    shell.bar("invert",line.center,right,0,.33,-.46,.11,posts,last)
    shell.finish(self,"TunnelShell",materials)
    # End lintels close the small height change at the station portals.
    for i in [0,last]:
        var frame := Basis(right[i],UP,right[i].cross(UP))
        _box(frame,line.center[i]+UP*4.369,Vector3(_width(i)*2+.14,.49,.32),"iron")
        if i==0:
            for side: int in SIDES:
                _box(frame,line.center[i]+right[i]*7.27*side+UP*2,Vector3(.34,4.77,.25),"concrete")

func _width(i: int) -> float:
    return line.offset[i]+lerpf(2.18,1.7287,smoothstep(500.0,527.89916,line.northing(i)))

func _pipe(edge: PackedVector3Array, x: float, y: float, radius: float, key: String) -> void:
    var section := PackedVector2Array()
    for i in 6:
        section.append(Vector2(x,y)+Vector2.from_angle(i*TAU/6)*radius)
    shell.sweep(key,edge,line.normals,section,0,edge.size()-1)

func _box(frame: Basis, p: Vector3, size: Vector3, key: String) -> void:
    if not boxes.has(key): boxes[key] = []
    boxes[key].append(Transform3D(frame.scaled_local(size),p))

func _batch() -> void:
    for key in boxes:
        var cube := BoxMesh.new()
        cube.size = Vector3.ONE
        cube.material = materials[key]
        var mesh := MultiMesh.new()
        mesh.transform_format = MultiMesh.TRANSFORM_3D
        mesh.mesh = cube
        mesh.instance_count = boxes[key].size()
        for i in mesh.instance_count: mesh.set_instance_transform(i,boxes[key][i])
        var obj := MultiMeshInstance3D.new()
        obj.name = "Tunnel_"+key
        obj.multimesh = mesh
        obj.visibility_range_end = 210 if key in ["clear","lamp","blue","red"] else 117
        obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(obj)
    boxes.clear()

func _equipment() -> void:
    var next := .65
    var chain := 0.0
    var bay := 0
    for i in range(1,line.center.size()):
        chain += line.center[i].distance_to(line.center[i-1])
        if chain<next: continue
        var across := line.normals[i]
        var frame := Basis(across,UP,across.cross(UP))
        var p := line.center[i]+frame.z*(chain-next)
        var width := _width(i)
        if (line.northing(i) if line.is_fitted() else -p.z)>380.0 or i<line.diamond_begin-6:
            _box(frame,p+UP*1.98,Vector3(.135,4.49,.27),"iron")
            for s: int in SIDES:
                _box(frame,p+UP*1.97+across*.119*s,Vector3(.046,4.48,.35),"blackgreen")
            _box(frame,p+UP*3.743,Vector3(.43,.25,.49),"iron")
        _box(frame,p+UP*4.215,Vector3(width*2,.21,.122),"iron")
        _box(frame,p+UP*4.091,Vector3(width*2,.052,.25),"blackgreen")
        for s: int in SIDES:
            var wall := p+across*(width-.054)*s
            _box(frame,wall+UP*1.98,Vector3(.082,4.1,.079),"iron")
            for h in [.51,1.11,1.34,2.86,3.38]:
                _box(frame,wall+UP*h-across*.044*s,Vector3(.205,.042,.065),"railseat")
            if bay%4==(0 if s>0 else 2):
                var blue := bay%28==2
                var at := wall+UP*2.47-across*.071*s
                _box(frame,at,Vector3(.166,.255,.57),"iron")
                _box(frame,at-across*.11*s,Vector3(.086,.119,.431),"blue" if blue else "lamp")
                _box(frame,at+UP*.157,Vector3(.305,.033,.623),"nickel")
                var light := OmniLight3D.new()
                # Just beyond the diffuser. The last bore narrows to 1.73 m
                # from track centre, leaving only 40 cm beside the car.
                light.position = at-across*.167*s
                light.light_color = Color("50afff") if blue else (Color("ffce91") if bay%3 else Color("ddefff"))
                light.omni_range = 6.7
                light.light_energy = 1.04 if blue else 2.08
                light.light_specular = .45
                light.light_size = .036
                light.shadow_enabled = true
                # Cast from the real moving shell and doors, through the glass.
                # Exclude the full-length rail and cable meshes from each pass.
                light.shadow_caster_mask = Car.CABIN_LAYER | PARTITION_LAYER
                light.shadow_bias = .035
                light.shadow_normal_bias = .55
                light.distance_fade_enabled = true
                light.distance_fade_begin = 36
                light.distance_fade_length = 12
                light.distance_fade_shadow = light.distance_fade_begin + light.distance_fade_length
                add_child(light)
                if blue or bay%12==0:
                    _box(frame,wall+UP*1.81,Vector3(.21,.57,.415),"burgundy" if blue else "nickel")
                    _box(frame,wall+UP*1.84-across*.113*s,Vector3(.029,.199,.239),"black")
            if bay%26==6:
                var sig := wall+UP*2.23-across*.10*s
                _box(frame,sig,Vector3(.312,1.08,.245),"black")
                for j in 3:
                    var lens := sig+UP*(.282-.282*j)+frame.z*.148*s
                    _box(frame,lens,Vector3(.21,.21,.122),"iron")
                    _box(frame,lens+frame.z*.071*s,Vector3(.145,.145,.05),"clear" if j==0 else "black")
                    _box(frame,lens+UP*.12+frame.z*.061*s,Vector3(.24,.027,.221),"black")
        next += 3.048
        bay += 1
        if bay%22==0: _batch()
    _batch()
