extends Node3D
## East slope of Hamlet._command_post, on the same roof deck. A moving
## tile and its three shards share the exact same profile and fracture cuts.
## The parent samples seconds since the impact. No rigid bodies or timers.
const Wear := preload("res://src/rendering/road_wear.gd")
const EAVE := Vector3(-5.72, 5.053, -95.0)
const G := 9.81
const GROUND := 0.0015
const SPACING := 0.262
const EXPOSED := 0.333
const LIP := 0.18
const RISE := 1.307
const RUN := 3.78
const HALF := 0.009
const WIDTH := 0.132
# Row, column, time the fixing gives way, time spent sliding.
const LOOSE := [
	Vector4(0,-10,0.038,0.216), Vector4(0,-9,0.083,0.233),
	Vector4(0,-11,0.104,0.260), Vector4(0,-8,0.137,0.271),
	Vector4(0,-12,0.190,0.245), Vector4(1,-10,0.178,0.366),
	Vector4(1,-9,0.226,0.404), Vector4(1,-11,0.257,0.412),
]
# Across the channel. The higher edges, weathered nose and fresh break
# stay attached to the same piece as it turns over.
const PROFILE := [
	Vector2(-0.129,0.018), Vector2(-0.107,0.015), Vector2(-0.088,0.003),
	Vector2(-0.049,-0.005), Vector2(0.054,-0.005), Vector2(0.10,0.006),
	Vector2(0.119,0.018), Vector2(0.129,0.018)
]
const CLAY := """
shader_type spatial;
uniform sampler2D flecks : repeat_enable, filter_linear_mipmap;
uniform float moisture;
varying vec3 seed;
void vertex() {
	seed = INSTANCE_CUSTOM.xyz;
}
void fragment() {
	vec3 pores = texture(flecks, UV*vec2(0.64,1.05)+seed.xy).rgb;
	vec3 drip = texture(flecks, UV*vec2(0.034,0.146)+seed.yx).rgb;
	float dry = 0.68 + 0.36*pores.r + 0.27*drip.g;
	float clay = COLOR.r*seed.z*dry;
	float glaze = moisture * (0.53 + 0.47 * smoothstep(0.13,0.68,drip.g));
	ALBEDO = vec3(clay*(1.0-0.31*glaze));
	ROUGHNESS = mix(0.72+0.24*pores.g,0.19+0.11*pores.g,glaze);
	SPECULAR = 0.21 + 0.23 * glaze;
	EMISSION = vec3(clay*0.044);
}
"""
var total: int = LOOSE.size()
var fallen := 0
var _tiles: MultiMesh
var _shards: Array[MultiMesh] = []
var _fixed := 0
var _deck := Basis(Vector3.BACK, -atan2(RISE, RUN))
var _pitch := _deck * Basis(Vector3.BACK, 0.068)
var _material := ShaderMaterial.new()
var _profiles: Array[PackedVector3Array] = []
var _flights: Array[Flight] = []


class Flight:
	var start: float
	var slide: float
	var at: Vector3
	var velocity: Vector3
	var axis: Vector3
	var spin: float
	var hit: float
	var seed: Color
	var breaks: Array[Shard] = []


class Shard:
	var initial: Transform3D
	var rest: Transform3D
	var duration: float


func wet(moisture: float) -> void:
	_material.set_shader_parameter(&"moisture", moisture)


func _ready() -> void:
	var shader := Shader.new()
	shader.code = CLAY
	_material.shader = shader
	_material.set_shader_parameter(&"flecks", Wear.noise_tile())
	# Cut the courses back along the diagonal hip of the existing roof.
	var seats: Array[Vector3] = []
	for row in 12:
		var s := 0.126 + row*EXPOSED
		for col in range(-15,16):
			if absf(col*SPACING) + 0.129 > 4.28 - 0.82*s:
				continue
			var fixed := true
			for key: Vector4 in LOOSE:
				if key.x == row and key.y == col:
					fixed = false
					break
			if fixed:
				seats.append(_seat(s,col))
	_fixed = seats.size()
	_tiles = _batch("Courses", -1, _fixed+total)
	for i in _fixed:
		_tiles.set_instance_transform(i, Transform3D(_pitch,seats[i]))
		_tiles.set_instance_custom_data(i, _tone(i))
	for i in 3:
		_shards.append(_batch("Broken%d" % i,i,total))
	var landings: Array[Vector3] = []
	for i in total:
		_flights.append(_launch(i,landings))
	sample(-1.0)


func _seat(s: float, col: int) -> Vector3:
	return EAVE - _deck.x*s + _deck.y*0.028 + Vector3.BACK*(col*SPACING)


static func _tone(i: int) -> Color:
	var offset := Wear.seed_uv(i + 1.0)
	return Color(offset.x,offset.y,0.77 + 0.22*sin(i*3.84),1.0)


func _launch(i: int, landings: Array[Vector3]) -> Flight:
	var tile := Flight.new()
	var key: Vector4 = LOOSE[i]
	tile.start = key.z
	tile.slide = key.w
	tile.at = _seat(0.126+key.x*EXPOSED,int(key.y))
	var distance := 0.126 + key.x*EXPOSED + LIP
	# Gravity along the roof minus rolling friction. The initial impulse
	# varies across the strip. Take the final tangent speed over the edge.
	var speed := distance / key.w + 1.24*key.w
	tile.velocity = _deck.x*speed + Vector3.BACK*((key.y+10)*0.091+0.06*sin(i))
	tile.axis = Vector3(sin(i)*0.36,cos(i)*0.29,-1.0).normalized()
	tile.spin = 9.4 + 3.1*cos(2.4*i)
	tile.seed = _tone(i+_fixed)
	# Solve contact for a turning edge, not the centre of the tile.
	var lo := 0.8
	var hi := 1.1
	for j in 12:
		var t := (lo+hi)*0.5
		var pose := _air(tile,t)
		if pose.origin.y > _floor(pose.basis,0):
			lo = t
		else:
			hi = t
	tile.hit = hi
	var contact := _air(tile,hi)
	for piece in 3:
		var shard := Shard.new()
		shard.initial = contact.translated_local(Vector3.RIGHT*(piece-1)*WIDTH)
		var k := 3*i+piece
		var yaw := 2.4*k
		var flat := Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT, PI if k%3 == 1 else 0.0)
		var at := _landing(shard.initial.origin,yaw,landings)
		at.y = _floor(flat,piece+1)
		shard.rest = Transform3D(flat,at)
		shard.duration = 0.37 + 0.076*sin(3.49*k)
		tile.breaks.append(shard)
	return tile


# A short spiral about the nominal rebound keeps the final broken edges
# apart. Reserve each footprint just once, before sampling the animation.
static func _landing(origin: Vector3, yaw: float, taken: Array[Vector3]) -> Vector3:
	var at := origin + Vector3.RIGHT*0.21
	at.y = 0.0
	for i in 96:
		var angle := yaw + 2.4*i
		var radius := 0.31 + 0.011*i
		var candidate := at + Vector3(sin(angle),0,cos(angle))*radius
		var free_space := true
		for other in taken:
			if candidate.distance_squared_to(other) < 0.31*0.31:
				free_space = false
				break
		if free_space:
			taken.append(candidate)
			return candidate
	taken.append(at)
	return at


func _air(tile: Flight, t: float) -> Transform3D:
	var step := LIP + (EAVE-tile.at).dot(_deck.x)
	var pos := tile.at + _deck.x*step + tile.velocity*t - Vector3.UP*0.5*G*t*t
	return Transform3D(Basis(tile.axis,tile.spin*t)*_pitch,pos)


func _floor(shape: Basis, index: int) -> float:
	var low := 0.0
	for corner: Vector3 in _profiles[index]:
		low = minf(low,(shape*corner).y)
	return GROUND-low


func _fragment(shard: Shard, t: float, index: int) -> Transform3D:
	if t >= shard.duration:
		return shard.rest
	var u := t/shard.duration
	var pose := shard.initial.interpolate_with(shard.rest,u)
	pose.origin.y += G*0.5*t*(shard.duration-t)
	pose.origin.y = maxf(pose.origin.y,_floor(pose.basis,index))
	return pose


func sample(age: float) -> void:
	fallen = 0
	var count := _fixed
	for tile in _flights:
		var t := maxf(0.0,age-tile.start)
		var flight := t-tile.slide
		if flight >= tile.hit:
			for i in 3:
				var chip := _fragment(tile.breaks[i],flight-tile.hit,i+1)
				_shards[i].set_instance_transform(fallen,chip)
				_shards[i].set_instance_custom_data(fallen,tile.seed)
			fallen += 1
			continue
		var pose: Transform3D
		if flight < 0:
			var speed := tile.velocity.dot(_deck.x) - 2.48*tile.slide
			pose = Transform3D(_pitch,tile.at + _deck.x*(speed+1.24*t)*t)
		else:
			pose = _air(tile,flight)
		_tiles.set_instance_transform(count,pose)
		_tiles.set_instance_custom_data(count,tile.seed)
		count += 1
	_tiles.visible_instance_count = count
	for batch in _shards:
		batch.visible_instance_count = fallen


func _batch(label: String, piece: int, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _mesh(piece)
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3(-9.8,-0.05,-99.5),Vector3(8.5,6.6,9.0))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visibility_range_end = 31.0
	add_child(node)
	return batch


static func _edge(cut: int, j: int) -> float:
	if cut == 0:
		return -1.5*WIDTH
	if cut == 3:
		return 1.5*WIDTH - (0.008 if j == 0 or j == 7 else 0.0)
	return (cut-1.5)*WIDTH + 0.016*sin(j*2.67+cut*4.3) + 0.009*cos(j*0.93)


func _mesh(piece: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_material)
	var start := 0 if piece < 0 else piece
	var end := 3 if piece < 0 else piece+1
	var offset := 0.0 if piece < 0 else WIDTH*(piece-1)
	var support := PackedVector3Array()
	var last := PackedVector3Array()
	for i in PROFILE.size():
		var p: Vector2 = PROFILE[i]
		var left := _edge(start,i)-offset
		var right := _edge(end,i)-offset
		var q := PackedVector3Array([
			Vector3(left,p.y-HALF,p.x), Vector3(right,p.y-HALF,p.x),
			Vector3(right,p.y+HALF,p.x), Vector3(left,p.y+HALF,p.x)
		])
		if i == 0:
			_quad(tool,q[0],q[1],q[2],q[3],0.058)
		else:
			_quad(tool,last[3],last[2],q[2],q[3],0.151 if i in [1,6] else 0.117)
			_quad(tool,last[0],q[0],q[1],last[1],0.058)
			_quad(tool,last[1],q[1],q[2],last[2],0.206 if end == 3 else 0.302)
			_quad(tool,last[0],last[3],q[3],q[0],0.08 if start == 0 else 0.302)
		last = q
		support.append_array(q)
	_quad(tool,last[0],last[3],last[2],last[1],0.126)
	_profiles.append(support)
	tool.index()
	return tool.commit()


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: float) -> void:
	tool.set_normal((c-a).cross(b-a).normalized())
	tool.set_color(Color(tone,tone,tone))
	for p: Vector3 in [a,b,c,a,c,d]:
		tool.set_uv(Vector2(p.x,p.z))
		tool.add_vertex(p)
