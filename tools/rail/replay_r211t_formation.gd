extends SceneTree

const Solver := preload("res://tools/rail/r211t_formation_probe.gd")

class ArchiveRoad:
	var metres := PackedFloat64Array()
	var points := PackedVector3Array()
	func _init(rows: Array) -> void:
		if float(rows[0][0])>float(rows[-1][0]): rows.reverse()
		for r: Array in rows:
			metres.append(r[0])
			points.append(Vector3(r[1],r[2],r[3]))
	func at(s: float) -> Vector3:
		if s<metres[0] or s>metres[-1]: return Vector3.INF
		var i := clampi(metres.bsearch(s),1,metres.size()-1)
		return points[i-1].lerp(points[i],inverse_lerp(metres[i-1],metres[i],s))


func _initialize() -> void: run.call_deferred()


func _segment(stations: Array, s: float) -> String:
	for i: int in range(1,stations.size()):
		var first: Dictionary = stations[i-1]
		var second: Dictionary = stations[i]
		if s>=minf(first.at,second.at) and s<=maxf(first.at,second.at):
			return first.id+"–"+second.id
	return "outer"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty(): quit(2); return
	var archive = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var step := float(args[1]) if args.size()>1 else 2.0
	for side: String in ["-1","1"]:
		var road := ArchiveRoad.new(archive.lanes[side])
		var limits := Vector2(road.metres[0],road.metres[-1])
		var failures := {}
		var sectors := {}
		var passed := 0
		var total := 0
		var max_pin := 0.0
		var max_tread := 0.0
		var max_drawbar := 0.0
		var min_shell := INF
		var s := limits.x+51.0
		while s <= limits.y-51.0:
			var fit := Solver.solve(road.at,s,limits)
			total+=1
			if not fit.ok:
				var reason := String(fit.reason)
				failures[reason]=int(failures.get(reason,0))+1
				var segment := _segment(archive.stations,s)
				sectors[segment]=int(sectors.get(segment,0))+1
			else:
				passed+=1
				max_pin=maxf(max_pin,fit.max_pin_error)
				max_tread=maxf(max_tread,fit.max_tread_error)
				max_drawbar=maxf(max_drawbar,fit.max_drawbar_error)
				min_shell=minf(min_shell,fit.min_shell_gap)
			s += step
		print("ARCHIVED %s : %d/%d fit, max pin/tread/drawbar %.4f/%.4f/%.4f m, min shell %.4f m" % [
			side,passed,total,max_pin,max_tread,max_drawbar,min_shell])
		print(JSON.stringify(failures))
		var rank := sectors.keys()
		rank.sort_custom(func(a,b): return sectors[a]>sectors[b])
		for segment: String in rank.slice(0,8): print(segment," ",sectors[segment])
	quit()
