extends RefCounted
## One complete physical path per station landing. Replace it only after the new
## path has passed the same obstruction tests as the original Rector entrance.
const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const ContinuousEntrance := preload("res://scripts/manhattan/continuous_entrance.gd")
const AuthoredStreetLink := preload("res://scripts/manhattan/authored_street_link.gd")
const AuthoredLineOne := preload("res://scripts/manhattan/authored_line_one.gd")
const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")


const PIN_ARCHIVE := "res://data/city_walk_pins.json"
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
    # Archived aprons for these two stairs were displaced by the old east branch.
    if official in StationKit.CORTLANDT_OUTDOOR_STAIRS or official in WTC_INTERIOR_PINS or official in StationKit.ChambersMezzanine.WEST_STAIRS: return {}
    return saved_pins().get(official,{})


static func is_surface_pin(official: String) -> bool:
    return official not in WTC_INTERIOR_PINS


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
    result = PublicExit.direct_walk_entries(stop,records,city.project,records.size())
    # Interior easements need the building to be exact. Model its doorway
    # as a schematic station house. Mark exit-only paths explicitly.
    for record: Dictionary in records:
        if not is_surface_pin(String(record.id)): continue
        if record.entry_allowed and not record.exit_allowed and PublicExit.can_model_street_walk(record,true):
            var inbound := record.duplicate()
            inbound.point = city.project(record.lat,record.lon)
            inbound.station_name = "Entrance only • "+record.name
            result.append(inbound)
            continue
        if not record.exit_allowed or str(record.get("restricted","")).to_lower() in ["yes","true","1"]: continue
        var house: bool = record.kind in ["Easement - Passage","Underpass"]
        if not house and (record.entry_allowed or String(record.kind).to_lower() not in PublicExit.WALKABLE_STREET_TYPES): continue
        var extra := record.duplicate()
        extra["source_kind"] = record.kind
        if house: extra.kind = "Station House"
        extra.point = city.project(record.lat,record.lon)
        extra.station_name = record.name if record.entry_allowed else "Exit only • "+record.name
        result.append(extra)
    return result


static func landing(city: Node, index: int) -> Vector3:
    if city.station_nodes.has(index):
        return city.station_nodes[index].transfer_landing()
    var stop: Dictionary = city.stops[index]
    if stop.id=="G06": return StationKit.archer_street_landing()
    var finish: Dictionary = city._finish(stop)
    var y := StationKit.PLATFORM_Y + StationKit.LANDING_RISE
    if stop.environment != "tunnel":
        y = StationKit.PLATFORM_Y - StationKit.LANDING_RISE
    elif finish.form == "dual" or (finish.form == "island" and float(finish.through_offset)>=3.4):
        y = StationKit.SUBWAY_FLOOR
    return Vector3(StationKit.LANDING_X,y,StationKit.passage_z(stop.id))


static func build(city: Node, index: int, official_id: String = "") -> bool:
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
    var local := landing(city,index)
    if not local.is_finite() or local.x < 12.0: return false
    var rails := RailIndex.new(city.track_mesh)
    var rail_blocked := rails.blocked
    var usable_branches := {}
    # Prefer every surveyed point before considering an offset apron. In open
    # cuts some pins lie inside a track at the sampled DEM height. Keep the
    # source coordinates and publish the displacement for these approximations.
    var saved := saved_position(official_id)
    var phases := [0.0,12.0,18.0,26.0,34.0]
    if not official_id.is_empty(): phases.append_array([-8.0,-17.0,-27.0])
    if saved.get("stop_id","")==id: phases.push_front(-1.0)
    for offset: float in phases:
        for source: Dictionary in candidates:
            if not official_id.is_empty() and source.id != official_id: continue
            if official_id.is_empty() and (not source.entry_allowed or not source.exit_allowed): continue
            var west: bool = id == "138" and source.id in StationKit.CORTLANDT_OUTDOOR_STAIRS
            var chambers: bool = id == "137" and source.id in StationKit.ChambersMezzanine.WEST_STAIRS
            if (west or chambers) and offset != 0.0: continue
            var entry := source.duplicate()
            var pin: Vector3 = source.point
            var branch := Vector3(-StationKit.LANDING_X,StationKit.PLATFORM_Y,StationKit.CORTLANDT_WEST_Z) \
                if west else local
            var mouth := frame*branch
            var outward_station := -frame.basis.x if west else frame.basis.x
            if chambers:
                branch = StationKit.ChambersMezzanine.street_landing(frame.affine_inverse()*pin,entry.id)
                mouth = frame*branch
                outward_station = frame.basis*StationKit.ChambersMezzanine.street_direction(entry.id)
                entry["straight_stair"] = true
            elif not usable_branches.has(west):
                usable_branches[west] = _clear_landing(city,rails,frame.origin,mouth,outward_station)
            if not chambers and not usable_branches[west]: continue
            var positions := [pin]
            if offset < -1:
                positions = []
                for along: float in [offset,-offset]:
                    for cross: float in [0.0,10.0,-10.0]:
                        positions.append(pin+frame.basis.z*along+frame.basis.x*cross)
            elif offset<0:
                positions = [Vector3(saved.position[0],saved.position[1],saved.position[2])]
            elif offset>0:
                var across := (frame.affine_inverse()*pin).x
                var preferred := 1.0 if across>=0 else -1.0
                positions = []
                for side: float in [preferred,-preferred]:
                    var shift := side*offset-across
                    if absf(shift)<=40.0: positions.append(pin+frame.basis.x*shift)
            for point: Vector3 in positions:
                point.y = city.terrain.ground_at(point.x,point.z)
                if not point.is_finite() or rails.blocked(point): continue
                entry.point = point
                var keepouts: Array = city._street_entrance_keepouts(frame.origin,point)
                if chambers:
                    keepouts = keepouts.filter(func(box: Dictionary) -> bool:
                        return not box.frame.origin.is_equal_approx(frame.origin))
                elif west:
                    for box: Dictionary in keepouts:
                        var station_frame: Transform3D = box.frame
                        if station_frame.origin.is_equal_approx(frame.origin):
                            # The Cortlandt Way approach runs beside its shallow western roof.
                            # Train lanes and neighboring structures still keep their volumes.
                            box.top = 4.95
                            break
                var entrance := ContinuousEntrance.new()
                city.add_child(entrance)
                var headings: Array = [Vector3(saved.out[0],saved.out[1],saved.out[2])] if offset==-1.0 else city._street_entrance_headings(point,mouth)
                if chambers: headings = [outward_station]
                for outward: Vector3 in headings:
                    entry["street_in"] = -outward
                    if not entrance.build(mouth,outward_station,entry,point.y,keepouts,rail_blocked): continue
                    if is_instance_valid(old):
                        city.remove_child(old)
                        old.queue_free()
                    entrance.name = "WorldStreetEntrance_"+id
                    entrance.set_meta("official_kind",entry.get("source_kind",entry.kind))
                    entrance.set_meta("apron_offset_m",Vector2(point.x-pin.x,point.z-pin.z).length())
                    city._street_links[index] = entrance
                    return true
                entrance.free()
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
