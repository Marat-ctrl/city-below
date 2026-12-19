extends RefCounted

const LIMIT := 16
const MOUTH_JOIN_TOLERANCE := .001
const CODE := """
uniform int street_hole_count = 0;
uniform float mouth_join_tolerance = 0.001;
uniform vec4 street_holes[16];
uniform vec4 street_directions[16];

bool in_street_hole(vec2 position) {
    for (int i = 0; i < 16; i++) {
        if (i >= street_hole_count) {
            break;
        }
        vec4 hole = street_holes[i];
        vec2 delta = position - hole.xy;
        if (dot(delta, delta) < (hole.z + hole.w) * (hole.z + hole.w)) {
            vec2 outwards = street_directions[i].xy;
            float along = dot(delta, outwards);
            float across = dot(delta, vec2(outwards.y, -outwards.x));
            if (along <= mouth_join_tolerance && along >= -hole.w && abs(across) <= hole.z) {
                return true;
            }
        }
    }
    return false;
}
"""

static func shader_source(source: String, world: String) -> String:
    return source.replace("void fragment() {",CODE + """
void fragment() {
    if (in_street_hole(%s.xz)) {
        discard;
    }
""" % world)


static func normalize(rows: Array) -> Array[Vector4]:
    var data: Array[Vector4] = []
    for row in rows:
        if not row is Array or row.size() < 4 or not row[0] is Vector3 or not row[1] is Vector3:
            continue
        var position: Vector3 = row[0]
        var direction := Vector2(row[1].x,row[1].z).normalized()
        var width := float(row[2])
        var depth := float(row[3])
        if not position.is_finite() or not direction.is_finite() or direction.is_zero_approx() \
                or not is_finite(width) or not is_finite(depth) or width <= 0.0 or depth <= 0.0:
            continue
        data.append(Vector4(position.x,position.z,clampf(width,.20,4.0),clampf(depth,.25,18.0)))
        data.append(Vector4(direction.x,direction.y,0.0,0.0))
        if data.size() == LIMIT*2:
            break
    return data


static func apply(material: ShaderMaterial, data: Array[Vector4]) -> void:
    if material == null:
        return
    var wells := PackedVector4Array()
    var angles := PackedVector4Array()
    wells.resize(LIMIT)
    angles.resize(LIMIT)
    for i in data.size()/2:
        wells[i] = data[2*i]
        angles[i] = data[2*i+1]
    material.set_shader_parameter("street_hole_count",data.size()/2)
    material.set_shader_parameter("mouth_join_tolerance",MOUTH_JOIN_TOLERANCE)
    material.set_shader_parameter("street_holes",wells)
    material.set_shader_parameter("street_directions",angles)


static func contains(point: Vector3, data: Array[Vector4]) -> bool:
    for i in range(0,data.size(),2):
        var hole: Vector4 = data[i]
        var direction := Vector2(data[i+1].x,data[i+1].y)
        var delta := Vector2(point.x-hole.x,point.z-hole.y)
        var along := delta.dot(direction)
        if along <= MOUTH_JOIN_TOLERANCE and along >= -hole.w and absf(delta.cross(direction)) <= hole.z:
            return true
    return false
