extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Builder := preload("res://scripts/manhattan/street_builder.gd")
const WTC_STEPS := ["row-ma73~3htz.pk28", "row-hfs7_e66a~57ic"]
const CASES := {
    "138":{WTC_STEPS[0]:"cortlandt_glass",WTC_STEPS[1]:"cortlandt_glass"},
    "137":{"row-jg2p_rhub-w22f":"chambers_iron","row-saqh_mrs5~qn8r":"chambers_iron"},
    "420":{"row-fjn7.seie~xpcm":"battery_control_house","row-edw6_mqhr-krcs":"battery_control_house"},
    "726":{"row-u3tn-v62t_6dzi":"hudson_canopy","row-n36c.75k5_yhfb":"hudson_canopy"}
}

var failures := 0
var checks := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, why: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",why)

func run() -> void:
    var city := Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    for stop: String in CASES:
        var index: int = city.by_id[stop]
        city.select_station(index)
        for official: String in CASES[stop]:
            check(Builder.build(city,index,official),stop+" "+official+" has a physically navigable street branch")
            var entrance: Node3D = city._street_links.get(index)
            if not is_instance_valid(entrance): continue
            check(entrance.get_meta("official_id","") == official,official+" keeps official public record")
            check(float(entrance.get_meta("apron_offset_m",INF)) < .08,official+" mouth remains at MTA coordinate")
            check(entrance.get_meta("street_finish","") == CASES[stop][official],
                official+" builds the landmark-specific exterior")
            check(entrance.has_node("StreetEntranceMouth/StreetFrontage"),official+" exterior is rendered in scene")
            var path: PackedVector3Array = entrance.walk_points()
            check(not path.is_empty() and path[-1].distance_to(entrance.street_position()) < .02,
                official+" uses one continuous route to the street")
            if stop == "138":
                var local: Vector3 = city.placements[index].affine_inverse()*entrance.station_position()
                check(local.x < -8 and local.z > 50,official+" joins the Cortlandt Way platform-side branch")
                var options := Builder.options(city,index)
                check(not options.any(func(pin: Dictionary) -> bool: return pin.get("source_kind","")=="Easement - Passage"),
                    "Oculus and concourse easements are not mislabeled as street stairs")
            city._street_links.erase(index)
            city.remove_child(entrance)
            entrance.free()
        await process_frame
    print("Public station frontages: %d checks, %d failures" % [checks,failures])
    quit(failures)
