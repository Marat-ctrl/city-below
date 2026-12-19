extends RefCounted
## One complete physical path per station landing. Replace it only after the new
## path has passed the same obstruction tests as the original Rector entrance.
const Evidence := preload("res://scripts/manhattan/evidence.gd")
const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const ContinuousEntrance := preload("res://scripts/manhattan/continuous_entrance.gd")
const AuthoredStreetLink := preload("res://scripts/manhattan/authored_street_link.gd")
const AuthoredLineOne := preload("res://scripts/manhattan/authored_line_one.gd")
const BrightonLocal := preload("res://scripts/manhattan/brighton_local_headhouse.gd")
const Lenox145 := preload("res://scripts/manhattan/lenox_145_public_access.gd")
const Newkirk := preload("res://scripts/manhattan/newkirk_headhouse.gd")
const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const East53StreetLiner := preload("res://scripts/manhattan/east_fifty_third_street_liner.gd")
const MouthBounds := preload("res://scripts/manhattan/street_mouth_bounds.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")


const PIN_ARCHIVE := "res://data/city_walk_pins.json"
const CONSTITUENT_STREET_COMPLEXES := ["609","611"]
# The two park-wall stairs face one another. Keep the MTA anchors, using
# NYC OTI outlines and OSM street endpoints for the facing only.
const FIFTH_AV_PARK_STREET_OUT := {
    "row-fm6m~usqh~enmx": Vector3(.917,0,.399),
    "row-mgz3.dqab_twyt": Vector3(-.917,0,-.399),
}
static var _pins := {}
static var _loaded := false

static func saved_pins() -> Dictionary:
    if not _loaded:
        _loaded = true
        if FileAccess.file_exists(PIN_ARCHIVE):
            var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PIN_ARCHIVE))
            if data is Dictionary: _pins = data
    return _pins


const WTC_INTERIOR_PINS := ["row-b26j.3svc~qmsv","row-hnmc_u6vj.9cdb",
    "row-ki4f.9evm-zna4","row-rnpc~drbb-egpb"]

static func saved_position(official: String) -> Dictionary:
    if official in StationKit.CORTLANDT_OUTDOOR_STAIRS or official in WTC_INTERIOR_PINS \
            or official in StationKit.ChambersMezzanine.WEST_STAIRS:
        return {}
    var pin: Dictionary = saved_pins().get(official,{})
    return pin if float(pin.get("offset_m",INF))<=.075 else {}


static func is_surface_pin(official: String) -> bool:
    return official not in WTC_INTERIOR_PINS


static func is_public_frontage(entry: Dictionary) -> bool:
    return is_surface_pin(String(entry.id)) and not Evidence.STREET_LIFT_REFERENCES.has(entry.id) \
        and PublicExit.can_model_street_walk(entry,true)


static func matches_street_owner(stop: Dictionary, entry: Dictionary) -> bool:
    # The paid passages connect these stations. A street branch must not
    # bypass them by starting on a different constituent's platform.
    return String(stop.complex) not in CONSTITUENT_STREET_COMPLEXES or entry.get("stop_id","") == stop.id


static func options(city: Node, index: int) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if index < 0 or index >= city.stops.size(): return result
    var stop: Dictionary = city.stops[index]
    if stop.has("public_stop_id"): return result
    var id := String(stop.id)
    if city._authored_entries.has(id):
        var original: Dictionary = city._authored_entries[id].duplicate()
        original.point = city.project(original.lat,original.lon)
        result.append(original)
        return result
    var records: Array = city.evidence.entrances_by_complex.get(String(stop.complex),[])
    var outdoor := records.filter(func(entry: Dictionary) -> bool:
        return is_public_frontage(entry) and not city._street_aliases.has(entry.id) \
            and matches_street_owner(stop,entry))
    result = PublicExit.direct_walk_entries(stop,outdoor,city.project,outdoor.size())
    for record: Dictionary in outdoor:
        if record.entry_allowed == record.exit_allowed: continue
        var extra := record.duplicate()
        extra.point = city.project(record.lat,record.lon)
        extra.station_name = ("Entrance only • " if record.entry_allowed else "Exit only • ")+record.name
        result.append(extra)
    return result


static func east_53_side_exit(frame: Transform3D) -> Dictionary:
    var saved := saved_position(StationKit.East53.SIDE_STAIR)
    if saved.get("stop_id","")!=StationKit.East53.IND: return {}
    var coordinate := Vector3(saved.position[0],saved.position[1],saved.position[2])
    var direction := Vector3(saved.out[0],0.0,saved.out[2])
    return StationKit.East53.side_entrance(frame,coordinate,direction,StationKit.PLATFORM_Y)


static func landing(city: Node, index: int) -> Vector3:
    if city.station_nodes.has(index):
        return city.station_nodes[index].transfer_landing()
    var stop: Dictionary = city.stops[index]
    if stop.id=="D43": return StationKit.Stillwell.MOUTH
    if stop.id=="G05": return StationKit.archer_street_landing(true,StationKit.jamaica_z_sign(city.placements[index].basis))
    if stop.id=="G06": return StationKit.archer_street_landing()
    if stop.id==StationKit.East53.IND: return StationKit.East53.street_mouth(StationKit.PLATFORM_Y)
    var finish: Dictionary = city._finish(stop)
    var track_widths: Vector2 = finish.get("four_track_widths",Vector2.ZERO)
    if stop.id=="725" and finish.get("island_mezzanine",false):
        return Vector3(StationKit.LANDING_X,StationKit.PLATFORM_Y+StationKit.LANDING_RISE,StationKit.passage_z("725"))
    if stop.id=="127" and track_widths.x>0.0:
        return Vector3(StationKit.TIMES_LOWER_X,StationKit.SUBWAY_FLOOR,StationKit.passage_z("127"))
    if finish.form=="dual" and track_widths.x>0.0:
        return StationKit.four_track_landing(String(stop.id),track_widths.y,float(finish.get("platform_stagger_m",0.0)))
    var y := StationKit.PLATFORM_Y + StationKit.LANDING_RISE
    if stop.id=="F27" and finish.has("public_platform_curve"):
        var church = finish.public_platform_curve
        return church.bend(church.landing(y))
    if stop.id=="G24" and finish.get("island_mezzanine",false) and finish.has("public_platform_curve"):
        # Match the loaded island's raised landing when its outdoor mouth streams first.
        return finish.public_platform_curve.bend(Vector3(StationKit.LANDING_X,y,StationKit.passage_z(stop.id)))
    if stop.environment != "tunnel":
        y = StationKit.PLATFORM_Y - StationKit.LANDING_RISE
    elif finish.form == "dual" or (finish.form == "island" and float(finish.through_offset)>=3.4):
        y = StationKit.SUBWAY_FLOOR
    return Vector3(StationKit.LANDING_X,y,StationKit.passage_z(stop.id))


static func build(city: Node, index: int, official_id: String = "", held_mouth: Node3D = null) -> bool:
    var old := city._street_links.get(index) as Node3D
    if is_instance_valid(old) and (official_id.is_empty() or old.get_meta("official_id")==official_id):
        return true
    var candidates := options(city,index)
    if candidates.is_empty(): return false
    if official_id.is_empty():
        # Keep the ordinary foot route first even when a lift pin is nearer.
        candidates = candidates.filter(func(entry: Dictionary) -> bool: return entry.kind!="Elevator") + candidates.filter(func(entry: Dictionary) -> bool: return entry.kind=="Elevator")
    var stop: Dictionary = city.stops[index]
    var id := String(stop.id)
    var frame: Transform3D = city.placements[index]
    if city._authored_entries.has(id):
        if not official_id.is_empty() and candidates[0].id != official_id: return false
        var link := AuthoredStreetLink.new()
        link.name = "AuthoredStreetEntrance_"+id
        city.add_child(link)
        link.build(candidates[0],id,frame,AuthoredLineOne.street_walk(id),
            AuthoredLineOne.STREET_OUT[id],1.02 if id=="139" else .93)
        city._street_links[index] = link
        return true
    if id=="D15":
        for source: Dictionary in candidates:
            if not official_id.is_empty() and source.id!=official_id: continue
            var door := StationKit.Rock.door(frame,source)
            var entry := source.duplicate()
            entry.rockefeller=true
            entry.street_in=-(frame.basis*Vector3(door.street))
            entry.station_name="47–50 Sts • "+door.title+"   B D F M"
            var entrance := ContinuousEntrance.new()
            city.add_child(entrance)
            var grade: float=city.terrain.ground_at(entry.point.x,entry.point.z)
            if entrance.build(frame*Vector3(door.at),frame.basis*Vector3(door.out),entry,grade,[],Callable(),city.terrain.ground_at):
                entrance.set_meta("rockefeller",true)
                if old!=null: old.queue_free()
                city._street_links[index]=entrance
                return true
            entrance.free()
        return false
    if id==Newkirk.STOP:
        return _newkirk_mouth(city,index,official_id,candidates,frame,old,held_mouth)
    if BrightonLocal.supports(id):
        return _brighton_local_mouth(city,index,id,official_id,candidates,frame,old,held_mouth)
    if id==Lenox145.STOP:
        return _lenox_mouth(city,index,official_id,candidates,frame,old,held_mouth)
    var local := landing(city,index)
    if not local.is_finite() or local.x < 12.0: return false
    var rails := RailIndex.new(city.track_mesh)
    var rail_blocked := rails.blocked
    var usable_branches := {}
    for source: Dictionary in candidates:
        if not official_id.is_empty() and source.id != official_id: continue
        if official_id.is_empty() and (not source.entry_allowed or not source.exit_allowed): continue
        var west: bool = id == "138" and source.id in StationKit.CORTLANDT_OUTDOOR_STAIRS
        var chambers: bool = id == "137" and source.id in StationKit.ChambersMezzanine.WEST_STAIRS
        var entry := source.duplicate()
        var pin: Vector3 = source.point
        pin.y = city.terrain.ground_at(pin.x,pin.z)
        if not pin.is_finite() or rails.blocked(pin): continue
        var branch := Vector3(-StationKit.LANDING_X,StationKit.PLATFORM_Y,StationKit.CORTLANDT_WEST_Z) \
            if west else local
        var mouth := frame*branch
        var outward_station := -frame.basis.x if west else frame.basis.x
        var side_exit := east_53_side_exit(frame) if id==StationKit.East53.IND and source.id==StationKit.East53.SIDE_STAIR else {}
        if not side_exit.is_empty():
            mouth = frame*Vector3(side_exit.mouth)
            outward_station = frame.basis*Vector3(side_exit.out)
            entry["straight_stair"] = true
        elif chambers:
            branch = StationKit.ChambersMezzanine.street_landing(frame.affine_inverse()*pin,entry.id)
            mouth = frame*branch
            outward_station = frame.basis*StationKit.ChambersMezzanine.street_direction(entry.id)
            entry["straight_stair"] = true
        elif not usable_branches.has(west):
            usable_branches[west] = _clear_landing(city,rails,frame.origin,mouth,outward_station)
        if not chambers and side_exit.is_empty() and not usable_branches[west]: continue
        entry.point = pin
        var keepouts: Array = city._street_entrance_keepouts(frame.origin,pin)
        if id==StationKit.East53.IND:
            keepouts.append_array(StationKit.East53.street_keepouts(frame,StationKit.PLATFORM_Y,side_exit))
        if chambers:
            keepouts = keepouts.filter(func(box: Dictionary) -> bool:
                return not box.frame.origin.is_equal_approx(frame.origin))
        elif west:
            for box: Dictionary in keepouts:
                var station_frame: Transform3D = box.frame
                if station_frame.origin.is_equal_approx(frame.origin):
                    # Cortlandt Way runs alongside, not through, the shallow station roof.
                    box.top = 4.95
                    break
        var headings: Array = city._street_entrance_headings(pin,mouth)
        var saved := saved_position(String(source.id))
        if saved.get("stop_id","")==id:
            var preferred := Vector3(saved.out[0],saved.out[1],saved.out[2])
            headings = headings.filter(func(heading: Vector3) -> bool: return heading.dot(preferred)<.999)
            headings.push_front(preferred)
        if chambers or not side_exit.is_empty(): headings = [outward_station]
        if id=="724" and FIFTH_AV_PARK_STREET_OUT.has(source.id):
            headings = [FIFTH_AV_PARK_STREET_OUT[source.id]]
        for outward: Vector3 in headings:
            var entrance := ContinuousEntrance.new()
            city.add_child(entrance)
            entry["street_in"] = -outward
            if not entrance.build(mouth,outward_station,entry,pin.y,keepouts,rail_blocked,city.terrain.ground_at):
                entrance.free()
                continue
            if not side_exit.is_empty():
                East53StreetLiner.install(entrance,frame,side_exit.mouth,city.terrain.ground_at)
            if _shares_mouth(city,entrance,old,held_mouth):
                entrance.free()
                continue
            if is_instance_valid(old):
                city.remove_child(old)
                old.queue_free()
            entrance.name = "WorldStreetEntrance_"+id
            entrance.set_meta("official_kind",entry.kind)
            entrance.set_meta("apron_offset_m",0.0)
            city._street_links[index] = entrance
            return true
    return false




static func _brighton_local_mouth(city: Node,index: int,id: String,official_id: String,
        entries: Array[Dictionary],frame: Transform3D,old: Node3D,held: Node3D) -> bool:
    var pin := String(BrightonLocal.PINS[id])
    if not official_id.is_empty() and official_id!=pin: return false
    var options := entries.filter(func(entry: Dictionary) -> bool: return entry.id==pin)
    if options.size()!=1 or not options[0].entry_allowed or not options[0].exit_allowed: return false
    var row: Dictionary = options[0]
    var at: Vector3 = row.point
    var north: Vector3 = city.project(row.lat+.00001,row.lon)-at
    north.y = 0
    north = frame.basis.z if north.dot(frame.basis.z)>=0 else -frame.basis.z
    at.y = city.terrain.ground_at(at.x,at.z)
    if not at.is_finite(): return false
    var house := BrightonLocal.new()
    house.name = "BrightonPublicHeadHouse_"+id
    city.add_child(house)
    house.build(id,frame,at,north,StationKit.PLATFORM_Y)
    var link := house.door(row)
    if _shares_mouth(city,link,old,held):
        house.free()
        return false
    if is_instance_valid(old):
        var removed := old.get_parent() if old is BrightonLocal.Door else old
        removed.get_parent().remove_child(removed)
        removed.queue_free()
    city._street_links[index] = link
    return true


static func _lenox_mouth(city: Node,index: int,requested: String,candidates: Array[Dictionary],
        frame: Transform3D,old: Node3D,held: Node3D) -> bool:
    var id := String(Lenox145.STAIRS.keys()[0]) if requested.is_empty() else requested
    if not Lenox145.STAIRS.has(id): return false
    var house := city.get_node_or_null("Lenox145PublicAccess") as Lenox145
    if house==null:
        var records := {}
        for candidate: Dictionary in candidates:
            var key := String(candidate.id)
            if not Lenox145.STAIRS.has(key): continue
            if candidate.entry_allowed!=Lenox145.STAIRS[key][2] or not candidate.exit_allowed: continue
            var at: Vector3 = candidate.point
            at.y = city.terrain.ground_at(at.x,at.z)
            if not at.is_finite(): continue
            var record := candidate.duplicate()
            record.point = frame.affine_inverse()*at
            records[key] = record
        if records.size()!=Lenox145.STAIRS.size(): return false
        house = Lenox145.new()
        house.name = "Lenox145PublicAccess"
        city.add_child(house)
        house.build(frame,records,StationKit.PLATFORM_Y)
    var link := house.door(id)
    if _shares_mouth(city,link,old,held):
        link.free()
        if not city._street_links.values().any(func(other: Node3D) -> bool: return other.get_parent()==house):
            house.free()
        return false
    if is_instance_valid(old):
        old.get_parent().remove_child(old)
        old.queue_free()
    city._street_links[index] = link
    return true

static func _newkirk_mouth(city: Node,index: int,official_id: String,entries: Array[Dictionary],
        frame: Transform3D,old: Node3D,held: Node3D) -> bool:
    var id := Newkirk.STREET_DOORS[0] if official_id.is_empty() else official_id
    if id not in Newkirk.STREET_DOORS: return false
    var house := city.get_node_or_null("NewkirkPlazaHeadhouse") as Newkirk
    var source := {}
    var sills: Array[Vector3] = []
    for official: String in Newkirk.STREET_DOORS:
        var matches := entries.filter(func(entry: Dictionary) -> bool: return entry.id==official)
        if matches.size()!=1 or not matches[0].entry_allowed or not matches[0].exit_allowed: return false
        var row: Dictionary = matches[0]
        var point: Vector3 = row.point
        point.y = city.terrain.ground_at(point.x,point.z)
        if not point.is_finite(): return false
        sills.append(frame.affine_inverse()*point)
        if official==id: source = row
    if house==null:
        house = Newkirk.new()
        house.name = "NewkirkPlazaHeadhouse"
        city.add_child(house)
        house.build(frame,sills,StationKit.PLATFORM_Y)
    var link := house.door(source)
    if _shares_mouth(city,link,old,held):
        link.free()
        if not city._street_links.values().any(func(other: Node3D) -> bool: return other.get_parent()==house):
            house.free()
        return false
    if is_instance_valid(old):
        old.get_parent().remove_child(old)
        old.queue_free()
    city._street_links[index] = link
    return true

static func _shares_mouth(city: Node, entrance: Node3D, replaced: Node3D, held: Node3D) -> bool:
    if held!=null and MouthBounds.between(entrance,held): return true
    var at: Vector3 = entrance.street_position()
    for other: Node3D in city._street_links.values():
        if other==replaced or at.distance_squared_to(other.street_position())>441.0: continue
        if MouthBounds.between(entrance,other): return true
    return false


static func _clear_landing(city: Node,rails: RailIndex,platform: Vector3,mouth: Vector3,heading: Vector3) -> bool:
    var boxes: Array = city._street_entrance_keepouts(platform,mouth)
    for step in range(6):
        var point := mouth+heading*step
        if rails.blocked(point): return false
        for box: Dictionary in boxes:
            var delta: Vector3 = box.frame.affine_inverse()*point
            if absf(delta.x) < box.half_width+1.93 and absf(delta.z)<box.half_length+1.93 \
                    and delta.y < box.top+.22 and delta.y+Passage.HEIGHT>box.bottom-.22:
                return false
    return true


# The renderer bins hundreds of spans per tile. Use narrower bins for the
# planner's many clearance samples, using the same two rails as the renderer.
class RailIndex:
    const CELL := 12.0
    var tracks: Node3D
    var loaded := {}
    var ready := {}
    var bins := {}

    func _init(source: Node3D) -> void:
        tracks = source

    func blocked(point: Vector3) -> bool:
        var p := Vector2(point.x,point.z)
        var tile := Vector2i((p / tracks.MESH_CELL).floor())
        if not ready.has(tile):
            ready[tile] = true
            for x in range(-1,2):
                for z in range(-1,2):
                    var key := tile+Vector2i(x,z)
                    if loaded.has(key): continue
                    loaded[key] = true
                    for span in tracks._render_grid.get(key,[]):
                        for lane in tracks._lane_sources(span):
                            var a: Vector2 = lane.planar_begin
                            var b: Vector2 = lane.planar_end
                            var low := Vector2i(((a.min(b)-Vector2.ONE*3.3)/CELL).floor())
                            var high := Vector2i(((a.max(b)+Vector2.ONE*3.3)/CELL).floor())
                            for i in range(low.x,high.x+1):
                                for j in range(low.y,high.y+1):
                                    var slot := Vector2i(i,j)
                                    if not bins.has(slot): bins[slot] = []
                                    bins[slot].append(lane)
            # Adjacent tiles still need their own outer ring when entered.
        for lane in bins.get(Vector2i((p/CELL).floor()),[]):
            if point.y > maxf(lane.begin.y,lane.end.y)+4.27 or point.y+Passage.HEIGHT < minf(lane.begin.y,lane.end.y)-.54:
                continue
            if Geometry2D.get_closest_point_to_segment(p,lane.planar_begin,lane.planar_end).distance_squared_to(p)<3.28*3.28:
                return true
        return false
