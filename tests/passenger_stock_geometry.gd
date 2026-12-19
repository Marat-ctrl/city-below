extends SceneTree

const Ride := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func platform(edge: float, y := 1.0922, length := 104.0) -> Dictionary:
    return {"frame":Transform3D.IDENTITY,"form":"side","edge":edge,"outer":edge+4.0,
        "half_length":length,"floor_y":y}


func coach(stock: String, kind: String, side: int, slots: Array, reversed := false) -> Dictionary:
    return {"id":"train","route":"fixture","car_index":1,"car_kind":kind,"cab_reversed":reversed,
        "pose":Transform3D(Basis.IDENTITY,Vector3(side*1.905,0,0)),
        "model_id":stock,"side":side,"slots":slots,"opening":1.0,"boards":true}


func check_doors(stock: String, kind: String, side: int, slots: Array, sill: float,
        car_floor: float, reversed := false) -> void:
    var ride := Ride.new()
    var car := coach(stock,kind,side,slots,reversed)
    var deck := platform(1.905+sill+.145)
    var motion := Vector3(-side*.16,0,0)
    for bay: float in slots:
        var feet := Vector3(side*(1.905+sill+.43),deck.floor_y+.014,bay)
        var entry := ride.walking_entry([car],deck,feet,motion)
        var door_name := "%s %s side %d at %.3f" % [stock,kind,side,bay]
        expect(not entry.is_empty(),door_name+" admits a platform walk")
        if entry.is_empty(): continue
        ride.begin_boarding(entry)
        var cumulative := 0.0
        for tick in 50:
            var after := ride.advance_threshold(feet,car.pose,1.0/60)
            cumulative = maxf(cumulative,after.distance_to(feet))
            feet = after
            if not ride.transitioning(): break
        expect(not ride.transitioning() and cumulative <= .045,door_name+" has a continuous threshold")
        expect(is_equal_approx(feet.y,car_floor) and is_equal_approx(feet.z,bay),
            door_name+" preserves its clear lane to the correct deck height")
        car.boards = false
        expect(ride.walking_entry([car],deck,feet,motion).is_empty(),door_name+" exit-only cannot board")
        var exit := ride.walking_exit([car],deck,-motion)
        expect(not exit.is_empty() and Ride.is_on_platform(exit.get("landing",Vector3.INF),deck),
            door_name+" permits a physical exit")
        if not exit.is_empty():
            ride.begin_alighting(exit.landing)
            cumulative = 0.0
            for tick in 50:
                var after := ride.advance_threshold(feet,car.pose,1.0/60)
                cumulative = maxf(cumulative,after.distance_to(feet))
                feet = after
                if not ride.transitioning(): break
            expect(not ride.transitioning() and feet.is_equal_approx(exit.landing) and cumulative <= .045,
                door_name+" alights by the same capsule motion")
        car.boards = true


func check_fit(ride: RefCounted) -> void:
    if not ride.has_method("formation_fits_platform"):
        expect(false,"rolling stock has a dwell fit gate")
        return
    var shell_line: Array[Transform3D] = []
    for i in 10:
        shell_line.append(Transform3D(Basis.IDENTITY,Vector3(1.905,0,(i-4.5)*15.6464)))
    var deck := platform(3.392,1.0922,89.0)
    expect(ride.call("formation_fits_platform",shell_line,deck,"R142"),
        "all R142 boarding apertures fit a full length dock")
    expect(not ride.call("formation_fits_platform",shell_line,platform(3.392,1.0922,69.0),"R142"),
        "does not accept a dock when an outlying door is beyond the edge")
    expect(not ride.call("formation_fits_platform",shell_line,platform(3.19),"R142"),
        "train sill must not cross the modeled platform edge")
    expect(not ride.call("formation_fits_platform",shell_line,platform(3.785),"R142"),
        "overlarge platform gap cannot be boarded")
    expect(not ride.call("formation_fits_platform",shell_line,platform(3.392,1.390),"R142"),
        "different heights cannot be approved by a horizontal fit")
    deck.stair_bounds = [Rect2(3.4,-5.0,1.5,10.0)]
    expect(not ride.call("formation_fits_platform",shell_line,deck,"R142"),
        "stair well blocks a previously valid formation")
    expect(not ride.call("formation_fits_platform",shell_line,platform(3.5),"missing"),
        "an unspecified model cannot inherit another train's boarding envelope")
    var narrowed := platform(3.392,1.0922,89.0)
    var panel_z := shell_line[6].origin.z+2.777
    narrowed.to_coordinates = func(point: Vector3) -> Vector3:
        if absf(point.z-panel_z)<.5: point.x += .20
        return point
    narrowed.from_coordinates = func(point: Vector3) -> Vector3:
        if absf(point.z-panel_z)<.5: point.x -= .20
        return point
    expect(Ride.platform_door_slots(shell_line[6],1,narrowed,"R142","B").size() == 3,
        "all door centers miss the narrow steel-panel intrusion")
    expect(not ride.call("formation_fits_platform",shell_line,narrowed,"R142"),
        "an intrusion between open apertures rejects the formation")
    narrowed.to_coordinates = func(point: Vector3) -> Vector3:
        if absf(point.z-panel_z)<.5: point += Vector3(.20,.80,0)
        return point
    narrowed.from_coordinates = func(point: Vector3) -> Vector3:
        if absf(point.z-panel_z)<.5: point -= Vector3(.20,.80,0)
        return point
    expect(ride.call("formation_fits_platform",shell_line,narrowed,"R142"),
        "the same XY projection is harmless when separated vertically")


func check_lane_widths() -> void:
    var ride := Ride.new()
    var deck := platform(3.575)
    var feet := Vector3(3.859,1.10,2.6958)
    var toward := Vector3(-.2,0,0)
    var r160 := coach("R160B","B",1,[2.25])
    var r211 := coach("R211A","B",1,[2.2558])
    expect(ride.walking_entry([r160],deck,feet,toward).is_empty(),"R160 jamb blocks the outer lane")
    expect(not ride.walking_entry([r211],deck,feet,toward).is_empty(),"wider R211 door admits the outer lane")
    deck.stair_bounds = [Rect2(3.577,2.69,.019,.012)]
    expect(ride.walking_entry([r211],deck,feet,toward).is_empty(),"the threshold cannot cross a stair lip")


func check_asset_slots(stock_id: String, kind: String) -> void:
    var prefix := String(Stock.get_profile(stock_id).asset_prefix)
    var path := prefix+("-cab.glb" if kind == "A" else "-intermediate.glb")
    var asset := load(path) as PackedScene
    expect(asset != null, path+" imported")
    if asset == null: return
    var car := asset.instantiate()
    for side: int in [-1,1]:
        var label := "L" if side < 0 else "R"
        var centers := Stock.door_slots(stock_id,kind,false,side)
        for i in centers.size():
            var stem := "Door_%s_%02d" % [label,i+1]
            var first := car.find_child(stem+"_F",true,false) as Node3D
            var second := car.find_child(stem+"_R",true,false) as Node3D
            expect(first != null and second != null
                and absf(centers[i]-(first.position.z+second.position.z)*.5)<.001,
                stock_id+" "+kind+" "+stem+" runtime opening matches the exported pair")
    car.free()


func check_hull(ride: RefCounted) -> void:
    if not ride.has_method("hull_blocks_step"):
        expect(false,"rolling stock has a profile-aware external hull")
        return
    var infront := Vector3(1.95,1.13665,.42)
    var inside := Vector3(1.45,1.13665,.42)
    expect(not Ride.hull_blocks_step(infront,inside,.26,1,[.42],"R142"),"open R142 leaf and tread align")
    expect(Ride.hull_blocks_step(infront,inside,.26,0,[],"R142"),"closed leaves block entry")
    expect(Ride.hull_blocks_step(infront,inside,.26,-1,[.42],"R142"),"opposite R142 doors are still closed")
    expect(Ride.hull_blocks_step(infront,inside,.26,1,[-.42],"R142"),"wrong hand does not clear the R142 hull")
    expect(Ride.hull_blocks_step(infront+Vector3.UP*.80,inside+Vector3.UP*.80,.26,1,[.42],"R142"),
        "cannot move through the door lintel")
    expect(not Ride.hull_blocks_step(infront+Vector3.UP*2.7,inside+Vector3.UP*2.7,.26,0,[],"R142"),
        "walkable bridge above the train is independent")
    for stock in ["R160B","R211A","R211T"]:
        expect(Ride.hull_blocks_step(Vector3(0,1.1557,9.5),Vector3(0,1.1557,9.04),.26,1,[],stock),
            stock+" end extent exceeds R62A shell")


func run() -> void:
    check_doors("R142","B",1,[-4.55,.42,5.37],1.33985,1.13665)
    check_doors("R142","B",-1,[-5.37,-.42,4.55],1.33985,1.13665)
    check_doors("R142","A",1,[-5.37,-.42,4.55],1.33985,1.13665,true)
    check_doors("R160B","A",1,[-6.0,-1.7,2.59,6.88],1.524,1.1557)
    check_doors("R211A","B",1,[-6.7678,-2.2560,2.2558,6.7677],1.524,1.1557)
    check_doors("R211T","B",-1,[-6.7678,-2.2560,2.2558,6.7677],1.524,1.1557)
    var ride := Ride.new()
    var right := coach("R142","B",1,[-.42])
    expect(ride.walking_entry([right],platform(3.39),Vector3(3.65,1.10,-.42),Vector3(-.2,0,0)).is_empty(),
        "a legacy or wrong-hand slot cannot manufacture an R142 door")
    right.slots = [.42]
    right.opening = .8
    expect(ride.walking_entry([right],platform(3.39),Vector3(3.65,1.10,.42),Vector3(-.2,0,0)).is_empty(),
        "doors still moving cannot grant early entry")
    check_fit(ride)
    check_hull(ride)
    check_lane_widths()
    for stock in ["R142","R160B","R211A","R211T"]:
        var cab := coach(stock,"A",1,[0.0])
        cab.local_z = 0.0
        ride.board(cab)
        ride.walk(Vector3(0,0,-12.0))
        var cab_limit := -6.28 if stock == "R142" else -7.20
        expect(ride.floor_local.z >= cab_limit+.25,stock+" cabin partition remains solid")
        ride.walk(Vector3(0,0,25.0))
        expect(ride.floor_local.z < (7.5 if stock == "R142" else 8.76),
            stock+" has no unmodeled intercar walk off the closed end")
        ride.clear()
    var tail := coach("R142","A",1,[-.42],true)
    tail.local_z = -.42
    ride.board(tail)
    ride.walk(Vector3(0,0,12.0))
    expect(ride.floor_local.z <= 6.28-.26,"reversed cab partitions protect the opposite end")
    if "--assets" in OS.get_cmdline_user_args():
        for stock in ["R142","R160B","R211A","R211T"]:
            for kind in ["A","B"]:
                check_asset_slots(stock,kind)
    print("Passenger stock geometry: %d/%d checks passed." % [checks-failures,checks])
    quit(1 if failures else 0)
