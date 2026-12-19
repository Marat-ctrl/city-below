extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")

var checked := 0
var failures := 0

func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func run() -> void:
    for style in ["irt","ind","vault","elevated"]:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":"fixture","name":"Fixture","routes":["1"]},
            {"style":style,"environment":"elevated" if style=="elevated" else "tunnel"})
        var spot := station.find_child("PlatformFixtureShadow",true,false) as SpotLight3D
        expect(spot != null,"named local station shadow: " + style)
        var lights := station.find_children("*","Light3D",true,false)
        expect(lights.size() == 9,"still 8 omni fixtures and only one spot: " + style)
        var sources := 0
        for light: Light3D in lights:
            sources += int(light.shadow_enabled)
        expect(sources == 1,"only one scheduled shadow pass: " + style)
        if spot != null:
            var view := station.walk_spawn() + Vector3.UP*1.63
            station.update_lighting(view)
            expect(spot.visible,"near fixture casts shadows: " + style)
            expect(spot.distance_fade_enabled and spot.distance_fade_shadow<=11.0
                and spot.spot_range<=5.8001,"local shadow culling bounds: " + style)
            station.update_lighting(view+Vector3.BACK*130.0)
            expect(not spot.visible,"out-of-range lights do not cast shadows: " + style)
            station.update_lighting(view)
            station.set_lighting_active(false)
            expect(not spot.visible,"closing station removes its shadow pass: " + style)
        station.free()
    print("Station shadow budget: %d checks, %d failures." % [checked,failures])
    quit(failures)
