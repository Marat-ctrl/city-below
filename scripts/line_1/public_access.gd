extends Node3D

const Billboards := preload("res://scripts/line_1/local_billboards.gd")

const PAID_S := -60.36
const PLAZA_Y := 15.2182
const BATTERY_Y := 14.3832
const PAID_Y := 9.1222

@onready var south: Node3D = $"../SouthFerry"
@onready var rector: Node3D = $"../RectorSt"
@onready var railway: Node3D = $"../Railway"

func _ready() -> void:
    _south_wayfinding()
    _ferry_plaza()
    _street_elevator()
    _apply_street_plan(south)
    Billboards.place(south, rector, railway.layout)

func _south_wayfinding() -> void:
    var layout = railway.layout
    for data in [
        [1.83,-59.05,7.10,"Transfer   R  W  →","Whitehall St",0.0],
        [9.8,PAID_S,7.32,"Whitehall St   R  W","Exit via Whitehall St",-90.0],
        [20.2,PAID_S,7.32,"South Ferry   1","Transfers",90.0],
        [31.0,-65.39,7.72,"Exit","Whitehall Street",180.0],
        [38.0,-53.37,7.35,"Whitehall St   R  W","Platform access",0.0],
        [38.0,-43.80,3.76,"South Ferry   1","Transfer upstairs",180.0],
    ]:
        var p: Vector3 = south.to_local(layout.sf_point(data[1],data[0]))
        p.y = data[2] + PAID_Y - 4.8762 if data[2] > 4.0 else data[2] + 1.3266
        _board(south,p,data[3],data[4],data[5])
    for data in [[6.0,PAID_S,7.60],[13.3,PAID_S,7.60],[20.8,PAID_S,7.60],
                 [27.8,-58.4,7.55],[37.6,-59.5,7.55],[38.0,-49.0,5.25],[38.0,-37.6,3.42]]:
        var light := OmniLight3D.new()
        var p: Vector3 = south.to_local(layout.sf_point(data[1],data[0]))
        p.y = data[2] + PAID_Y - 4.8762 if data[2] > 4.0 else data[2] + 1.3266
        light.position = p
        light.light_color = Color("#fff1d9")
        light.light_energy = 1.45
        light.omni_range = 5.2 if data[1] == -49.0 else 8.4
        light.shadow_enabled = false
        light.distance_fade_enabled = true
        light.distance_fade_begin = 33.0
        light.distance_fade_length = 20.0
        south.add_child(light)

func _ferry_plaza() -> void:
    # Surface-only route to the terminal; the ferry is not inside the paid subway.
    for item in [
        [Vector3(-2.9,PLAZA_Y+2.4,76),"Staten Island Ferry","via Peter Minuit Plaza",22.0],
        [Vector3(-27.0,PLAZA_Y+2.4,84),"Whitehall Terminal","Staten Island Ferry",22.0],
        [Vector3(4.6,BATTERY_Y+2.4,-67),"State St / The Battery","South Ferry   1",180.0],
    ]:
        _board(south,item[0],item[1],item[2],item[3],2.72)
        _box(south,item[0]-Vector3.UP*1.22,Vector3(.1,2.36,.1),Color("#344148"))

func _street_elevator() -> void:
    var at := south.to_local(Vector3(55.8,PLAZA_Y,26.9))
    var tower := StaticBody3D.new()
    tower.name = "StreetLiftCabin"
    south.add_child(tower)
    tower.position = at
    _lift_shell(tower,Vector3(0,.026,0),Vector3(2.66,.08,2.38),Color("#807f77"))
    _lift_shell(tower,Vector3(0,2.94,0),Vector3(2.72,.18,2.46),Color("#babdbb"))
    for side in [-1,1]:
        var x: float = side*1.245
        for z in [-1.075,1.075]:
            _box(tower,Vector3(x,1.56,z),Vector3(.09,2.95,.09),Color("#6d7475"))
        _lift_shell(tower,Vector3(x,1.49,0),Vector3(.047,2.79,2.15),Color("#5c7881"))
        _lift_shell(tower,Vector3(side*.958,1.18,1.07),Vector3(.58,2.22,.13),Color("#70878c"))
        var leaf := _box(tower,Vector3(side*.323,1.10,1.049),
            Vector3(.641,2.11,.055),Color("#a3adad"))
        leaf.name = "GEO-InteractiveDoor__lift_plaza__%s" % ("SL" if side < 0 else "SR")
    _lift_shell(tower,Vector3(0,1.55,-1.10),Vector3(2.48,2.87,.055),Color("#5c7881"))
    _lift_shell(tower,Vector3(0,2.50,1.09),Vector3(2.48,.70,.095),Color("#5c7881"))
    _box(tower,Vector3(0,2.74,0),Vector3(1.43,.04,.45),Color("#eceade"))
    var lamp := OmniLight3D.new()
    lamp.position = Vector3(0,2.55,0)
    lamp.omni_range = 2.8
    lamp.light_energy = 0.5
    tower.add_child(lamp)
    _board(tower,Vector3(0,2.65,1.17),"Elevator","South Ferry   1",0,2.05)

func _lift_shell(parent: StaticBody3D, at: Vector3, size: Vector3, color: Color) -> void:
    _box(parent,at,size,color)
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collider.shape = shape
    collider.position = at
    parent.add_child(collider)

func _apply_street_plan(station: Node3D) -> void:
    for node in station.get_node("Model").find_children("GEO-Plaza*", "MeshInstance3D", true, false):
        var mesh := node as MeshInstance3D
        for index in mesh.mesh.get_surface_count():
            var pavement := mesh.mesh.surface_get_material(index) as StandardMaterial3D
            if pavement == null or pavement.albedo_texture == null:
                continue
            var material := ShaderMaterial.new()
            material.shader = preload("res://materials/nyc_street_plan.gdshader")
            material.set_shader_parameter("plan",preload("res://materials/nyc_street_plan.png"))
            material.set_shader_parameter("paving",pavement.albedo_texture)
            mesh.set_surface_override_material(index,material)

func _board(parent: Node3D, at: Vector3, main: String, detail: String, yaw: float, width := 2.35) -> void:
    var post := Node3D.new()
    parent.add_child(post)
    post.position = at
    post.rotation_degrees.y = yaw
    _box(post,Vector3.ZERO,Vector3(width,.61,.086),Color("#181f25"))
    for side in [-1,1]:
        var text := Label3D.new()
        text.text = main + ("\n" + detail if not detail.is_empty() else "")
        text.font_size = 55
        text.outline_size = 0
        text.pixel_size = .0030
        text.modulate = Color("#f8f3e3")
        text.position.z = side*.049
        text.rotation_degrees.y = 180.0 if side < 0 else 0.0
        post.add_child(text)

func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var slab := BoxMesh.new()
    slab.size = size
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = .91
    slab.material = material
    var mesh := MeshInstance3D.new()
    mesh.mesh = slab
    mesh.position = at
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mesh)
    return mesh
