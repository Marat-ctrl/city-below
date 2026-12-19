extends SceneTree

const LOCAL_CENTERS := [[6.0,1.70,-2.59,-6.88],[6.74,2.25,-2.25,-6.74]]
var checked := 0
var failed := 0
var folder := "res://assets/trains/r160"


func _initialize() -> void:
	exercise.call_deferred()


func expect(ok: bool, why: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		print("FAIL ", why)


func imported(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var car := doc.generate_scene(state) as Node3D
	root.add_child(car)
	return car


func span(node: MeshInstance3D) -> Vector2:
	var bb := node.get_aabb()
	var a := node.to_global(bb.position).z
	var b := node.to_global(bb.end).z
	return Vector2(minf(a,b),maxf(a,b))


func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	for variant: int in 2:
		var file := "r160-cab" if variant==0 else "r160-intermediate"
		var car := imported(folder.path_join("%s.glb" % file))
		expect(car!=null,file+" near GLB import")
		if car==null:
			continue
		var number_plate:=car.find_child("Serial_Plates",true,false) as MeshInstance3D
		expect(number_plate!=null and number_plate.mesh.get_surface_count()==1,file+" shared serial plate surface")
		var actual_lamps:=car.find_child("Door_Status",true,false) as MeshInstance3D
		expect(actual_lamps!=null,file+" native R160 small indicators")
		for side: String in ["L","R"]:
			for index: int in 4:
				var stem := "Door_%s_%02d_" % [side,index+1]
				var lead := car.find_child(stem+"F",true,false) as Node3D
				var rear := car.find_child(stem+"R",true,false) as Node3D
				expect(lead!=null and rear!=null,file+" sliding door pair "+stem)
				if lead==null or rear==null:
					continue
				var lead_mesh := lead.get_child(0) as MeshInstance3D
				var rear_mesh := rear.get_child(0) as MeshInstance3D
				expect(lead_mesh!=null and rear_mesh!=null,file+" leaf meshes "+stem)
				if lead_mesh==null or rear_mesh==null:
					continue
				var c: float = -LOCAL_CENTERS[variant][index]
				var closed_lead := span(lead_mesh)
				var closed_rear := span(rear_mesh)
				expect(absf((lead.position.z+rear.position.z)*.5-c)<.001,
					file+" imported leaf centers "+stem)
				expect(absf(closed_lead.y-c)<.023 and absf(closed_rear.x-c)<.023,
					file+" closed leaves meet near opening center "+stem)
				var x := lead_mesh.to_global(lead_mesh.get_aabb().get_center()).x
				expect((x<0 if side=="L" else x>0),file+" exported flank "+stem)
				lead.position.z -= .648
				rear.position.z += .648
				var open_lead := span(lead_mesh)
				var open_rear := span(rear_mesh)
				expect(open_lead.y<=c-.630 and open_rear.x>=c+.630,
					file+" full 1.27 m door throat cleared "+stem)
		car.free()
		for suffix: String in ["-mid","-lod"]:
			var distance := imported(folder.path_join("%s%s.glb" % [file,suffix]))
			expect(distance!=null,file+suffix+" static GLB import")
			if distance:
				expect(distance.find_child("Door_L_01_F",true,false)==null,file+suffix+" no duplicate animation trees")
				var serial := distance.find_child("Serial_Plates",true,false) as MeshInstance3D
				expect((serial!=null and serial.mesh.get_surface_count()==1) if suffix=="-mid" else serial==null,
					file+suffix+" editable serial only on middle proxy")

				distance.free()
	print("R160 imported motion: ",checked," checks, ",failed," failed.")
	quit(failed)
