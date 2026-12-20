extends Node3D
## East window of the command post. Local +X is north, +Z faces the street.
## The loose shutter keeps its upper pin. Every pose is a function of time
## since impact, including the final hanging position and the wood chips.
const Wear := preload("res://src/rendering/road_wear.gd")
const RELEASE := 0.195
# Leave the inside edge clear of the 119 mm jamb moulding when sagging.
const PIN := Vector3(-0.516, 0.433, 0.176)
const COUNT := 11
const WOOD := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
varying vec3 rest;

void vertex() {
	rest = VERTEX;
}

void fragment() {
	// Board-local grain follows the diagonal brace as well as the battens.
	float c = cos(UV.x);
	float s = sin(UV.x);
	vec2 p = mat2(vec2(c,-s),vec2(s,c)) * rest.xy;
	vec3 wear = texture(fibres, rest.xy*0.28 + rest.z*0.4).rgb;
	p.x += (wear.g-0.5)*0.004 + 0.0025*sin(14.0*p.y + p.x*29.0);
	vec3 grain = texture(fibres,p*vec2(1.94,0.062)).rgb;
	float worn = smoothstep(0.39,0.85,grain.g*0.63+wear.r*0.37);
	float dye = 0.60+grain.r*0.57+0.33*worn;
	ALBEDO = COLOR.rgb * mix(dye,0.75+0.48*wear.b,UV.y);
	ROUGHNESS = mix(0.91,0.41+0.25*wear.g,UV.y);
	METALLIC = UV.y*0.58;
}
"""
static var _wood: ShaderMaterial
var tilt := 0.0
var _south: MeshInstance3D
var _north: MeshInstance3D
var _chips: MultiMesh


func _ready() -> void:
	position = Vector3(-6, 1.39, -95)
	rotation.y = PI*0.5
	if _wood == null:
		var grain := Shader.new()
		grain.code = WOOD
		_wood = ShaderMaterial.new()
		_wood.shader = grain
		_wood.set_shader_parameter(&"fibres", Wear.noise_tile())
	var shop := Joiner.new()
	shop._place(self, "Pintles", Vector3.ZERO, 36, shop.anchors)
	shop._place(self, "SouthShutter", PIN, 36, shop.leaf.bind(-1.0))
	shop._place(self, "NorthShutter", Vector3(-PIN.x,PIN.y,PIN.z), 36, shop.leaf.bind(1.0))
	_south = get_node("SouthShutter")
	_north = get_node("NorthShutter")
	for leaf: MeshInstance3D in [_south,_north]:
		leaf.material_override = _wood
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_chips = MultiMesh.new()
	_chips.transform_format = MultiMesh.TRANSFORM_3D
	_chips.mesh = shop.splinter()
	_chips.instance_count = COUNT
	_chips.custom_aabb = AABB(Vector3(-1.45,-1.45,0), Vector3(1.2,1.4,1.42))
	var bits := MultiMeshInstance3D.new()
	bits.name = "Splinters"
	bits.multimesh = _chips
	bits.visibility_range_end = 17.0
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bits)
	sample(-1.0)


func sample(age: float) -> void:
	var t := maxf(0.0, age-0.043)
	var loose := maxf(0.0, age-RELEASE)
	var tail := 1.0-smoothstep(1.92,2.52,t)
	# Bounce against the holdbacks, then swing on the bent top pin.
	var flap := 0.56*exp(-3.3*t)*absf(sin(14.3*t))*tail
	var rebound := 0.49*exp(-3.9*t)*absf(sin(17.5*t))*tail
	var ease := exp(-3.3*loose)*tail
	tilt = 0.38*(1.0 - ease*(cos(6.7*loose)+0.49254*sin(6.7*loose)))
	var pitch := 0.127*(1.0 - ease*cos(10.3*loose))
	_north.rotation.y = -0.035 - rebound
	_south.basis = Basis(Vector3.BACK,tilt) * Basis(Vector3.UP,0.053+flap) * Basis(Vector3.RIGHT,-pitch)
	_chips.visible_instance_count = COUNT if age >= RELEASE else 0
	if age >= RELEASE:
		for i in COUNT:
			_chip(i, loose)


func _chip(i: int, t: float) -> void:
	# Thin, tapered strips tear away from the lower mounting block.
	# The floor is at -1.39 in the local frame. Land on the broad face.
	var a := i*2.39996
	var velocity := Vector3(-0.65+0.72*sin(a),0.66*cos(1.7*a),0.57+0.11*(i%7))
	var size := Vector3(0.024+0.011*(i%4),0.003+0.0004*(i%3),0.006+0.0014*(i%4))
	var at := Vector3(PIN.x,-PIN.y,PIN.z+0.037)
	var floor_y := -1.388+size.y
	var impact := sqrt(velocity.y*velocity.y + 19.62*(at.y-floor_y))
	var hit := (impact+velocity.y)/9.81
	var hop := impact*(0.032+0.005*sin(a))
	var rebound := clampf(t-hit,0.0,hop)
	at += velocity * (minf(t,hit)+rebound*0.36)
	if t <= hit:
		at.y -= 4.905*t*t
	else:
		at.y = floor_y+4.905*rebound*(hop-rebound)
	var spin := Basis(Vector3.UP,a)*Basis(Vector3.BACK,1.17+t*(9.6+0.75*i))
	var rest := Basis(Vector3.UP,a*1.17)
	var shape := spin.slerp(rest,smoothstep(hit,hit+hop,t))*Basis.from_scale(size)
	at.y = maxf(at.y,-1.388+absf(shape.x.y)+absf(shape.y.y))
	_chips.set_instance_transform(i,Transform3D(shape,at))


class Joiner extends "res://src/rendering/hamlet.gd":
	func anchors() -> void:
		for side: float in [-1,1]:
			for y: float in [-0.433,0.433]:
				var at := Vector3(side*0.491,y,0.121)
				_board(at-Vector3.BACK*0.065,Vector3(0.074,0.126,0.111),0.13)
				_board(at,Vector3(0.071,0.105,0.017),IRON)
				_board(at+Vector3(side*0.025,-0.032,0.034),Vector3(0.018,0.025,0.067),0.079)
				for s: float in [-1,1]:
					_rivet(at+Vector3(-0.018*side,s*0.037,0.009),0.006)


	func leaf(side: float) -> void:
		_surface.set_uv(Vector2.ZERO)
		for i in 4:
			var x := side*(0.074+i*0.114)
			var tone := 0.121+0.025*sin(4.72*i+side)
			var length := 1.242+0.009*sin(i*7.9+side)
			_board(Vector3(x,-0.433,-0.041),Vector3(0.111,length,0.027),tone)
			for s: float in [-1,1]:
				_board(Vector3(x+s*0.052,-0.433,-0.027),Vector3(0.004,length,0.003),tone*1.54)
		var slope := -side*0.432
		_surface.set_uv(Vector2(slope,0))
		_board(Vector3(side*0.244,-0.433,-0.015),Vector3(0.069,0.82,0.026),0.17,Basis(Vector3.BACK,slope))
		for y: float in [0,-0.866]:
			_surface.set_uv(Vector2(PI/2.0,0))
			_board(Vector3(side*0.244,y,-0.015),Vector3(0.452,0.122,0.026),0.164)
			_surface.set_uv(Vector2(0,1))
			_board(Vector3(side*0.161,y,0.002),Vector3(0.324,0.052,0.009),IRON)
			_board(Vector3(side*0.326,y,0.003),Vector3(0.058,0.058,0.009),0.047,
					Basis(Vector3.BACK,PI*0.25))
			_turn_profile(Vector3(0,y,0),PackedVector2Array([Vector2(0.014,-0.019),
					Vector2(0.014,0.034),Vector2(0.005,0.039)]),PackedFloat32Array([1.0,1.8]),1.0,0.065)
			for x: float in [0.063,0.19,0.32]:
				_rivet(Vector3(side*x,y,0.008),0.01)
			for s: float in [-1,1]:
				_rivet(Vector3(side*0.424,y+0.034*s,-0.001),0.006)


	func _rivet(at: Vector3, radius: float) -> void:
		for i in 8:
			var a := Vector3.RIGHT.rotated(Vector3.BACK,i*PI*0.25)*radius
			_triangle(at+Vector3.BACK*radius*0.52,at+a.rotated(Vector3.BACK,PI*0.25),at+a,0.176)


	func splinter() -> ArrayMesh:
		_surface = SurfaceTool.new()
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_surface.set_material(mat)
		var tip := Vector3(1.0,0.0,0.18)
		var butt := Vector3(-1.0,0.0,0.0)
		var rim := [Vector3.BACK,Vector3.UP,Vector3.FORWARD,Vector3.DOWN]
		for i in 4:
			var a: Vector3 = butt+rim[i]
			var b: Vector3 = butt+rim[(i+1)%4]
			_triangle(a,b,tip,0.31 if i%2 == 0 else 0.19)
			_triangle(b,a,butt,0.135)
		return _surface.commit()
