extends Node3D
## Two rectangular lights in the north leaf. The broken rim and falling
## prisms are the two sides of the very same radial cuts.
const CRACK := 0.104
const G := 9.81
const GAUGE := 0.0028
const HEIGHT := 1.39
const REFLECTION := """
shader_type spatial;
render_mode cull_disabled;
varying float silver;
void vertex() {
	silver = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
	float sky = smoothstep(-0.15,0.38,r.y);
	float glint = pow(max(0.0,dot(r,normalize(vec3(0.5,0.79,0.34)))),28.0);
	vec3 edges = vec3(UV,1.0-UV.x-UV.y);
	vec3 distances = edges/max(fwidth(edges),vec3(0.0001));
	float bevel = 1.0-smoothstep(0.0,1.19,min(min(distances.x,distances.y),distances.z));
	float reflection = mix(0.019,0.103,sky)+0.23*glint;
	float cut = max(bevel,COLOR.r);
	ALBEDO = vec3(0.042+0.052*silver);
	EMISSION = vec3((reflection+cut*0.184)*(0.47+0.72*silver));
	ROUGHNESS = 0.29;
	SPECULAR = 0.34;
}
"""
var count := 0
var settled := 0
var broken := false
var _rim: MultiMeshInstance3D
var _air: MultiMesh
var _parts: Array[Shard] = []
var _rng := RandomNumberGenerator.new()
static var _prism: ArrayMesh


class Shard:
	var at: Vector3
	var basis: Basis
	var flight: Vector3
	var axis: Vector3
	var spin: float
	var lag: float
	var hit: float
	var hop: float
	var flat: Basis


func _ready() -> void:
	position = Vector3(-6,HEIGHT,-95)
	rotation.y = PI*0.5
	if _prism == null:
		_prism = _triangle()
	_rng.seed = 612947
	var rim: Array[Transform3D] = []
	_cut(rim,Vector2(0.219,-0.038),Vector2(-0.032,-0.028),0.0)
	_cut(rim,Vector2(0.219,-0.404),Vector2(0.049,0.052),0.048)
	_rim = _batch("Teeth",rim.size())
	for i in rim.size():
		_rim.multimesh.set_instance_transform(i, rim[i])
	count = _parts.size()
	_air = _batch("Shards",count).multimesh
	hide()


func _batch(label: String, n: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = _prism
	mesh.instance_count = n
	mesh.custom_aabb = AABB(Vector3(-2,-1.49,-0.2),Vector3(4,2,3.8))
	for i in n:
		mesh.set_instance_custom_data(i,Color(_rng.randf(),0,0))
	node.multimesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 24.0
	add_child(node)
	return node


func _cut(rim: Array[Transform3D], at: Vector2, offset: Vector2, delay: float) -> void:
	var size := Vector2(0.182,0.176)
	var corners := [at-size,at+Vector2(size.x,-size.y),at+size,at+Vector2(-size.x,size.y)]
	var edges := PackedVector2Array()
	var teeth := PackedVector2Array()
	var inside := PackedVector2Array()
	var hit := at+offset
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side+1)%4]
		for k in 5:
			var edge := a.lerp(b, (k + (_rng.randf_range(-0.23,0.23) if k else 0.0))/5.0)
			edges.append(edge)
			var radius := _rng.randf_range(0.83,0.99) if k%2 else _rng.randf_range(0.52,0.9)
			teeth.append(hit.lerp(edge,radius))
			inside.append(hit.lerp(edge,_rng.randf_range(0.16,0.41)))
	for i in edges.size():
		var j := (i+1)%edges.size()
		rim.append(_plate(edges[i],edges[j],teeth[j]))
		rim.append(_plate(teeth[j],teeth[i],edges[i]))
		_loosen(hit,inside[i],inside[j],delay)
		_loosen(inside[i],teeth[i],teeth[j],delay+0.011)
		_loosen(teeth[j],inside[j],inside[i],delay+0.019)


static func _plate(a: Vector2,b: Vector2,c: Vector2) -> Transform3D:
	var x := Vector3(b.x-a.x,b.y-a.y,0)
	var y := Vector3(c.x-a.x,c.y-a.y,0)
	return Transform3D(Basis(x,y,Vector3.BACK*GAUGE),Vector3(a.x,a.y,0.073))


func _loosen(a: Vector2,b: Vector2,c: Vector2,delay: float) -> void:
	var part := Shard.new()
	var shape := _plate(a,b,c)
	part.at = shape.origin + (shape.basis.x+shape.basis.y)/3.0
	part.basis = shape.basis
	part.lag = delay+_rng.randf_range(0.0,0.036)
	part.flight = Vector3(_rng.randf_range(-1.43,1.46),_rng.randf_range(-0.42,1.21),
			_rng.randf_range(1.05,2.73))
	part.axis = Vector3(_rng.randf_range(-1,1),_rng.randf_range(-1,1),0.45).normalized()
	part.spin = _rng.randf_range(7.7,22.0)
	var speed := sqrt(part.flight.y*part.flight.y+2.0*G*(part.at.y+HEIGHT-0.004))
	part.hit = (part.flight.y+speed)/G
	part.hop = 2.0*speed*_rng.randf_range(0.075,0.22)/G
	part.flat = Basis(Vector3.UP,_rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,-PI/2)
	_parts.append(part)


func sample(age: float, swing: float) -> void:
	broken = age >= CRACK
	visible = broken
	settled = 0
	if not broken:
		return
	var pin := Vector3(0.434,0,0.114)
	var hinge := Basis(Vector3.UP,swing)
	_rim.transform = Transform3D(hinge, pin-hinge*pin)
	for i in count:
		var piece := _parts[i]
		var t := age-CRACK-piece.lag
		var point := piece.at
		var shape := piece.basis
		if t <= 0.0:
			shape = hinge*shape
			point = _rim.transform*point
		else:
			var second := clampf(t-piece.hit,0,piece.hop)
			var end := piece.hit+piece.hop
			var turn := Basis(piece.axis,minf(end,t)*piece.spin)
			shape = turn.slerp(piece.flat,smoothstep(piece.hit-0.02,end,t))*shape
			point += piece.flight*(minf(piece.hit,t)+0.49*second)
			var low := minf(0.0,minf(shape.x.y,shape.y.y)) - (shape.x.y+shape.y.y)/3.0
			var ground := 0.0016 + i*0.000039-HEIGHT-low+0.5*absf(shape.z.y)
			if t < piece.hit:
				point.y = maxf(ground,point.y-G*0.5*t*t)
			else:
				point.y = ground+0.5*G*second*(piece.hop-second)
				if t >= end:
					settled += 1
		_air.set_instance_transform(i,Transform3D(shape,point-(shape.x+shape.y)/3.0))


static func _triangle() -> ArrayMesh:
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = REFLECTION
	draw.set_material(mat)
	var p := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN]
	draw.set_color(Color.BLACK)
	for side: float in [-1,1]:
		draw.set_normal(Vector3.BACK*side)
		for index in ([0,2,1] if side > 0 else [0,1,2]):
			var uv: Vector2 = p[index]
			draw.set_uv(uv)
			draw.add_vertex(Vector3(uv.x,uv.y,side*0.5))
	draw.set_color(Color.WHITE)
	for i in 3:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i+1)%3]
		draw.set_normal(Vector3(b.y-a.y,a.x-b.x,0).normalized())
		for j in [0,1,2,0,2,3]:
			var uv := a if j in [0,1] else b
			draw.set_uv(uv)
			draw.add_vertex(Vector3(uv.x,uv.y,0.5 if j in [1,2] else -0.5))
	draw.index()
	return draw.commit()
