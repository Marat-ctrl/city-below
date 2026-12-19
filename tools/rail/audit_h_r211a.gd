extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const MODEL := "R211A"
const STOPS := ["H04","H12","H13","H14","H15"]
const INTERMEDIATE := ["H12","H13","H14"]
const CURB_RETREAT := .174

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var city := City.instantiate()
    city.live_stock_by_path["H:0"] = MODEL
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var report: Dictionary = service.stock_path_reports().get("H:0",{})
    print("H_GATE ",JSON.stringify(report))
    var count := 0
    var clear := 0
    var fits := 0
    var trial_clear := 0
    var terminal_roads := []
    for run_at in service._runs:
        var original: Service.Corridor = run_at.corridor
        if original.route!="H" or original.index!=0: continue
        var corridor := _candidate(original)
        terminal_roads = corridor.turnouts_by_station.keys()
        var calls: Array[Dictionary] = service._locate_calls(corridor,city.stops,city.project,STOPS)
        for leg: Dictionary in service._make_legs(corridor,calls):
            if leg.kind!=service.Leg.DWELL: continue
            var id := String(leg.station_id)
            if id not in STOPS: continue
            var direction := int(leg.direction)
            var front := float(leg.distance)
            var center := front-direction*corridor.half_body_centres
            var side: float = service._physical_side(corridor,direction)
            var poses: Array[Transform3D] = service._physical_car_poses(corridor,front,direction,side)
            var deck: Dictionary = city._preview_stock_deck(id)
            var trial := deck.duplicate(true)
            if id in INTERMEDIATE and trial.form=="side": trial.edge += CURB_RETREAT
            var on_rail: bool = service._rail_covers(corridor,center)
            var body_clear := _body_clears(poses,deck,false)
            var trial_body_clear := _body_clears(poses,trial,not is_equal_approx(deck.edge,trial.edge))
            var boardable := Passenger.formation_fits_platform(poses,deck,MODEL)
            count += 1
            clear += int(on_rail and body_clear)
            fits += int(on_rail and boardable)
            trial_clear += int(on_rail and trial_body_clear)
            print("H_CALL ",JSON.stringify({"station":id,"direction":direction,"role":leg.call_kind,
                "center_m":center,"distance_to_end_m":minf(center,corridor.metres[-1]-center),"on_rail":on_rail,
                "deck_form":deck.form,"body_clears":body_clear,"formation_fits":boardable,
                "current":_measure_doors(poses,deck),"trial_body_clears":trial_body_clear,
                "trial":_measure_doors(poses,trial)}))
        break
    print("H_TOTAL ",JSON.stringify({"calls":count,"solid_clear":clear,"all_doors_fit":fits,
        "trial_solid_clear":trial_clear,"real_terminal_movements":terminal_roads}))
    city.queue_free()
    await process_frame
    var require_ready := "--require-ready" in OS.get_cmdline_user_args()
    quit(0 if count==10 and (not require_ready or (report.get("accepted",false) and fits==10 and clear==10)) else 1)

func _candidate(source: Service.Corridor) -> Service.Corridor:
    var corridor := Service.Corridor.new()
    corridor.route = source.route
    corridor.points = source.points
    corridor.metres = source.metres
    corridor.track_rights = source.track_rights
    corridor.track_widths = source.track_widths
    corridor.hidden_spans = source.hidden_spans
    corridor.terminuses = source.terminuses
    corridor.turnout = source.turnout
    corridor.turnouts_by_station = source.turnouts_by_station
    corridor.movements_by_direction = source.movements_by_direction
    corridor.traffic_source = source.traffic_source
    corridor.set_stock(MODEL)
    return corridor

func _body_clears(poses: Array[Transform3D],deck: Dictionary,has_exact_edge: bool) -> bool:
    var slab := deck.duplicate(true)
    if not slab.has("platform_spans") and slab.form in ["side","dual","mixed"]:
        if not has_exact_edge: slab.edge -= .04
        slab.outer += .04
    var stock := Stock.get_profile(MODEL)
    for pose in poses:
        if not Passenger._shell_clears_platform(pose,slab,stock): return false
    return true

func _measure_doors(poses: Array[Transform3D],deck: Dictionary) -> Dictionary:
    var stock := Stock.get_profile(MODEL)
    var best := {"bays":-1,"min_gap_m":null,"max_gap_m":null}
    for side: int in [-1,1]:
        var bays := 0
        var nearest := INF
        var farthest := -INF
        for i in poses.size():
            var pose := poses[i]
            for z: float in Stock.door_slots(MODEL,Stock.car_kind(MODEL,i),Stock.cab_reversed(MODEL,i),side):
                var bay_clear := true
                for sample: float in [z-stock.door_half_width,z,z+stock.door_half_width]:
                    var at := Passenger.platform_coordinates(
                        pose*Vector3(side*stock.threshold_x,stock.floor_y,sample),deck)
                    var outward: Vector3 = Passenger._platform_basis(at.z,deck).inverse()*(pose.basis.x*side)
                    var best_gap := INF
                    for face: Vector2 in Passenger._boardable_edges(deck):
                        if outward.x*signf(at.x)*face.y<.64: continue
                        var gap := (face.x-absf(at.x))*face.y
                        if absf(gap)<absf(best_gap): best_gap = gap
                    if is_finite(best_gap):
                        nearest = minf(nearest,best_gap)
                        farthest = maxf(farthest,best_gap)
                    if not Passenger.doorway_landing(pose,side,sample,deck,MODEL).is_finite(): bay_clear = false
                if bay_clear: bays += 1
        if bays<int(best.bays): continue
        if bays==int(best.bays) and best.min_gap_m!=null and absf(nearest)>absf(float(best.min_gap_m)): continue
        best = {"bays":bays,"min_gap_m":nearest if is_finite(nearest) else null,
            "max_gap_m":farthest if is_finite(farthest) else null}
    return best
