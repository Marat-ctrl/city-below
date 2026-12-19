extends SceneTree

const Ride := preload("res://scripts/manhattan/passenger_ride.gd")

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var ride := Ride.new()
    if not ride.has_method("walking_entry") or not ride.has_method("walking_exit"):
        expect(false,"walk input can cross a real passenger doorway without E")
        quit(failures)
        return
    var deck := {"frame":Transform3D.IDENTITY,"form":"side","edge":3.335,"outer":6.63,"half_length":83.0}
    var pose := Transform3D(Basis.IDENTITY,Vector3(1.905,0,0))
    var car := {"id":"A/0/1","route":"A","car_index":1,"pose":pose,"side":1,"opening":1.0,"boards":true}
    var action := Callable(ride,"walking_entry")
    var ready := Vector3(3.55,1.10,4.87)
    var entry: Dictionary = action.call([car],deck,ready,Vector3(-.12,0,0))
    expect(not entry.is_empty(),"enter when moving across the open door threshold")
    expect(entry.is_empty() or absf(float(entry.local_z)-4.87)<.002,"preserve the actual lane through the doorway")
    expect(action.call([car],deck,ready,Vector3(.1,0,0)).is_empty(),"walking away does not board")
    expect(action.call([car],deck,ready,Vector3(0,0,.1)).is_empty(),"walking parallel does not board")
    expect(action.call([car],deck,ready+Vector3.BACK*.43,Vector3(-.12,0,0)).is_empty(),"bulkhead outside clear opening never boards")
    expect(action.call([car],deck,ready+Vector3.UP*.9,Vector3(-.12,0,0)).is_empty(),"floor height gate rejects wrong level")
    expect(action.call([car],deck,ready+Vector3.RIGHT*.7,Vector3(-.12,0,0)).is_empty(),"distant approach never snaps")
    car.opening = .8
    expect(action.call([car],deck,ready,Vector3(-.12,0,0)).is_empty(),"not enough door clearance never boards")
    car.opening = 1.0
    car.boards = false
    expect(action.call([car],deck,ready,Vector3(-.12,0,0)).is_empty(),"exit-only cannot be boarded with walk")
    if not entry.is_empty():
        ride.board(entry)
        var leave := Callable(ride,"walking_exit")
        expect(leave.call([],deck,Vector3(.08,0,0)).is_empty(),"moving train has no passenger exit")
        expect(leave.call([car],deck,Vector3(-.08,0,0)).is_empty(),"walking inside does not alight")
        expect(leave.call([car],deck,Vector3(0,0,.08)).is_empty(),"walking along the aisle does not alight")
        var exit: Dictionary = leave.call([car],deck,Vector3(.08,0,0))
        expect(not exit.is_empty(),"can walk out a physically aligned exit-only door")
        expect(exit.is_empty() or Ride.is_on_platform(exit.landing,deck),"walking exit reaches platform floor")
        expect(exit.is_empty() or absf(float(exit.local_z)-4.87)<.002,"exit follows the doorway lane")
    print("Passenger walk thresholds: %d checks, %d failures." % [checks,failures])
    quit(failures)
