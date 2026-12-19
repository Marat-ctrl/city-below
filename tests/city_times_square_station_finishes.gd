extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Art := preload("res://scripts/manhattan/times_square_station_art.gd")

class RoofProbe extends Node3D:
    var lowest_soffit := INF

    func _box(kind: String, at: Vector3, size: Vector3, _tint: Color) -> void:
        if kind == Art.SHUTTLE_SOFFIT:
            lowest_soffit = minf(lowest_soffit,at.y-size.y*.5)

    func _detail_box(_kind: String, _at: Vector3, _size: Vector3, _tint: Color) -> void:
        pass

const STATIONS := {
    "127": ["times_square_green_steel_and_faience","dual","T",Color("#f6efd9")],
    "R16": ["times_broadway_blue_and_cream","dual","42",Color("#faf1dd")],
    "725": ["times_flushing_riveted_steel_and_ts","island","TS",Color("#ecf5ed")],
    "902": ["times_shuttle_slate_and_cool_fixtures","island","",Color("#e8f0ff")],
    "A27": ["port_authority_ind_purple_band","dual","",Color("#fff1d9")],
    "D16": ["bryant_park_ind_orange_band","dual","",Color("#fef3df")],
    "724": ["fifth_avenue_oxblood_and_gold","island","5",Color("#f6f1e3")],
}

var checked := 0
var failed := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failed += 1
        print("FAIL ",label)


func run() -> void:
    Engine.max_fps = 30
    var city: Node3D = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built:
        await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var palettes := {}
    for stop_id: String in STATIONS:
        var station_index: int = city.by_id[stop_id]
        city.select_station(station_index)
        await physics_frame
        await physics_frame
        var model: Node3D = city.station_nodes[station_index]
        var finish: Array = STATIONS[stop_id]
        verify_station(model,stop_id,finish)
        palettes[model.get_meta("station_finish_palette","")] = stop_id
    expect(palettes.size() == STATIONS.size(),"seven distinguishable steel finishes")
    print("Times Square public platforms: %d checks, %d failed." % [checked,failed])
    quit(failed)


func verify_station(model: Node3D, stop_id: String, finish: Array) -> void:
    var art: Node3D = model.get_node("PublicStation")
    expect(model.get_meta("station_art","")==finish[0],stop_id+" documented finish")
    expect(model.get_meta("station_form","")==finish[1],stop_id+" existing public platform form")
    var lights := art.find_children("*","Light3D",false,false)
    expect(lights.size()==9,stop_id+" existing fixture pool")
    expect(lights.all(func(lamp: Light3D) -> bool: return lamp.light_color == finish[3]),
        stop_id+" family-specific lamp tint")
    var markers := art.find_children("PlatformMarker*","Label3D",false,false)
    expect(markers.size()>=4,stop_id+" station name and route markers still present")
    if stop_id == "A27":
        expect(markers.all(func(marker: Label3D) -> bool:
            var half_title := .22 if "\n" in marker.text else .11
            return marker.position.y+half_title < 3.815),
            "Port Authority titles stay below the overhead beam")
    expect(int(model.get_meta("station_detail_batches",0))<=45,stop_id+" batched details")
    expect(int(model.get_meta("station_detail_instances",0))<=1250,stop_id+" detail instance limit")
    if stop_id!="127":
        var floor_name := "Flushing Platform Floor" if stop_id=="725" else "Times Square Floor"
        var floor_skin := art.get_node_or_null(floor_name) as MultiMeshInstance3D
        expect(floor_skin!=null and floor_skin.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
            stop_id+" shared square-tile floor")
    if stop_id in ["R16","725","A27","D16","724"]:
        var station_plates := art.find_children("TimesColumnPlate*","Label3D",false,false)
        expect(station_plates.size()>=8,stop_id+" repeated column identity")
        if stop_id in ["D16","724"]:
            var legend := "42 St\nBryant\nPark" if stop_id=="D16" else "5 Av\nBryant Pk"
            expect(station_plates.all(func(plate: Label3D) -> bool: return plate.text==legend),
                stop_id+" platform name on column plates")
    if stop_id == "902":
        var soffit := art.get_node_or_null("Shuttle Platform Soffit") as MultiMeshInstance3D
        expect(soffit!=null and soffit.multimesh.instance_count==3,"Shuttle slab spans platform and both tracks")
        if soffit:
            expect(soffit.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Shuttle ceiling has no extra shadow caster")
        var roof_probe := RoofProbe.new()
        var layout: Dictionary = model.boarding_geometry()
        Art.shuttle_roof(roof_probe,layout.outer,layout.edge,layout.half_length*2.0)
        expect(is_finite(roof_probe.lowest_soffit) and roof_probe.lowest_soffit>=4.10,
            "Shuttle soffit stays above berth clearance")
        roof_probe.free()
        var beam := art.get_node_or_null("Shuttle Roof Steel") as MultiMeshInstance3D
        expect(beam!=null and beam.multimesh.instance_count==3,"Shuttle fixtures have continuous mounting beams")
    if not String(finish[2]).is_empty():
        var glyph := String(finish[2])
        var plaques := art.find_children("TimesTerraCotta*" if stop_id!="127" else "MidtownFaience*",
            "Label3D",false,false)
        expect(plaques.size()>=12 and plaques.all(func(plate: Label3D) -> bool: return plate.text==glyph),
            stop_id+" correct historical wall monogram")
        if stop_id in ["R16","725"]:
            var positions: Array[float] = []
            for plaque: Label3D in plaques:
                if plaque.position.x<0:
                    positions.append(plaque.position.z)
            positions.sort()
            for i in range(1,positions.size()):
                expect(is_equal_approx(positions[i]-positions[i-1],4.572),
                    stop_id+" 15-foot historic plaque cadence")
    var local_spawn: Vector3 = model.walk_spawn()
    var feet: Vector3 = model.to_global(Vector3(local_spawn.x,Kit.PLATFORM_Y,local_spawn.z))
    var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.1,feet-Vector3.UP*.3,1)
    var hit := root.world_3d.direct_space_state.intersect_ray(ray)
    expect(not hit.is_empty() and absf(hit.position.y-feet.y)<.04,stop_id+" original platform collision")
