extends Node3D
## A patched tarpaulin over the south face of the depot. All dimensions
## below are local to the foot of the wall, directly below the ridge rope.
const BASE := Vector3(15, 0, -77)
const Runoff := preload("res://src/rendering/roof_runoff.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const Studies := preload("res://src/rendering/study_props.gd")
const DUCK := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fibres : filter_linear_mipmap, repeat_enable;
uniform float water;
uniform bool joinery = false;
varying vec3 local_p;
void vertex() {
	local_p = VERTEX;
}
void fragment() {
	// Five lengths of cloth joined down the fall. Project the overhang
	// along the hanging cloth so the weave continues below the edge.
	float slope = 2.55 - local_p.z * 0.35 / 2.36;
	vec2 p = vec2(local_p.x + 2.12,local_p.z + max(0.0,slope-local_p.y)*0.84);
	vec3 dye = texture(fibres,p*vec2(0.16,0.043)).rgb;
	float grain = texture(fibres,p*vec2(2.7,1.3)).g;
	float rain = texture(fibres,p*vec2(0.55,0.015)).b;
	float fold = abs(fract(p.x/0.848+0.5)-0.5);
	float stitch = 1.0-smoothstep(0.006,0.016,fold);
	float soak = water * (0.32 + 0.68*smoothstep(0.26,0.76,rain));
	float tone = COLOR.r*(0.62+0.49*dye.r+0.28*grain-0.21*stitch);
	if (joinery) {
		// Follow the grain up the posts and across the rails.
		vec2 grain_uv = local_p.y < 2.06 ? vec2(local_p.x + local_p.z,local_p.y)
				: vec2(local_p.y,local_p.x + local_p.z);
		vec3 knots = texture(fibres,grain_uv*vec2(1.87,0.075)).rgb;
		float wood = 0.65+0.69*knots.g+0.15*(grain-0.5);
		ALBEDO = COLOR.rgb * wood * (0.62+0.38*smoothstep(0.05,0.47,local_p.y));
		ROUGHNESS = 0.75 + 0.18*knots.b;
	} else {
		ALBEDO = vec3(tone*(1.0-0.33*soak));
		ROUGHNESS = mix(0.91,0.31+0.14*dye.b,soak);
		SPECULAR = 0.22+0.21*soak;
	}
}
"""
var _fabric := ShaderMaterial.new()
var _drip := ShaderMaterial.new()
var _edge := MultiMeshInstance3D.new()


func _ready() -> void:
	var maker := Rigger.new()
	maker._place(self, "DepotFrame", BASE, 40.0, maker.frame)
	maker._place(self, "DepotFly", BASE, 40.0, maker.canvas)
	var shader := Shader.new()
	shader.code = DUCK
	_fabric.shader = shader
	_fabric.set_shader_parameter(&"fibres", Wear.noise_tile())
	($DepotFly as MeshInstance3D).material_override = _fabric
	var wood := _fabric.duplicate() as ShaderMaterial
	wood.set_shader_parameter(&"joinery",true)
	($DepotFrame as MeshInstance3D).material_override = wood
	var shade := Studies.contact(self,"FlyShade",BASE+Vector3.BACK*1.03,Vector2(4.55,2.77))
	if shade:
		shade.modulate = Color(1.0,1.0,1.0,0.46)
	for side: int in [-1, 1]:
		Studies.contact(self, "PostShade%d" % (side+1), BASE+Vector3(2.01*side,0,2.23), Vector2(0.36,0.33))
	# Reuse the same free-fall, impact and spray as the intact clay eaves.
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = Runoff._droplet()
	batch.instance_count = 21
	var rng := RandomNumberGenerator.new()
	rng.seed = 28359
	for i in batch.instance_count:
		var u := (float(i)+rng.randf_range(0.18,0.82))/batch.instance_count
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY,maker.fringe(u,1.0)))
		batch.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),0.0))
	batch.custom_aabb = AABB(Vector3(-2.2,-0.05,2.0),Vector3(4.7,2.4,0.8))
	_drip.shader = Runoff.WATER
	_edge.name = "HemDrops"
	_edge.position = BASE
	_edge.multimesh = batch
	_edge.material_override = _drip
	_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_edge.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_edge.visibility_range_end = 24.0
	add_child(_edge)
	wet(0.0,0.0)


func wet(rain: float, seconds: float) -> void:
	_fabric.set_shader_parameter(&"water", rain)
	_edge.visible = rain > 0.001
	if _edge.visible:
		_drip.set_shader_parameter(&"weather",Vector4(seconds,rain,rain,0.0))


class Rigger extends "res://src/rendering/hamlet.gd":
	const ACROSS := 100
	const DEPTH := 20


	func frame() -> void:
		_board(Vector3(0,2.457,0.038),Vector3(4.085,0.136,0.076),TIMBER)
		_board(Vector3(0,2.112,2.23),Vector3(4.18,0.094,0.077),TIMBER)
		for i in 6:
			var x := 0.755*(i-2.5)
			_board(Vector3(x,2.441,0.079),Vector3(0.043,0.102,0.018),IRON)
			_board(Vector3(x,2.442,0.095),Vector3(0.018,0.018,0.016),EDGE)
		for side: float in [-1.0,1.0]:
			var foot := Vector3(2.01*side,0,2.23)
			_board(foot+Vector3.UP*1.033,Vector3(0.113,2.066,0.113),0.127)
			# Short corner braces stop above shoulder height.
			_board(foot+Vector3(-0.174*side,1.91,0),Vector3(0.057,0.475,0.076),
					TIMBER,Basis(Vector3.BACK,side*0.81))
			_board(foot+Vector3(0,1.932,-0.214),Vector3(0.086,0.594,0.073),
					TIMBER,Basis(Vector3.RIGHT,-0.758))
			_board(Vector3(2.01*side,2.306,1.143),Vector3(0.084,0.092,2.266),
					TIMBER,Basis(Vector3.RIGHT,atan2(0.35,2.36)))
			for h: float in [0.057,0.244,1.69,2.034]:
				var band := foot+Vector3.UP*h
				_board(band,Vector3(0.123,0.041,0.123),IRON)
				_board(band+Vector3.BACK*0.065,Vector3(0.015,0.016,0.013),0.13)
			# Two turns around each post and the loose ends below the knot.
			for i in 2:
				var tie := foot+Vector3.UP*(1.921+0.026*i)
				_board(tie,Vector3(0.129,0.016,0.129),0.208)
				_board(tie+Vector3(side*0.068,0.079,0.058),Vector3(0.016,0.295,0.017),
						0.19,Basis(Vector3.RIGHT,0.36))
				var end := Vector3(side*(0.047-0.04*i),-0.085,0.083)
				_board(tie+end,Vector3(0.016,0.19+0.058*i,0.014),EDGE,
						Basis(Vector3.BACK,side*(0.24-0.46*i)))
			_board(foot+Vector3(0.027*side,1.931,0.071),Vector3(0.055,0.044,0.037),0.21)


	func skin(u: float, v: float) -> Vector3:
		var span := sin(u*PI)
		var dip := sin(v*PI)
		var pleat := sin(62.83*u+sin(11.0*u+2.7*v))
		var crease := sin(134.0*u+3.1*v+1.6*pleat)
		var sag := dip*(0.01+0.097*span)+span*(0.021+0.012*pleat+0.006*crease)*v
		return Vector3(4.24*u-2.12,2.55-0.35*v-sag,2.36*v)


	func fringe(u: float, v: float) -> Vector3:
		var fold := sin(61.0*u+1.72*sin(16.0*u))
		var length := 0.137+0.054*sin(PI*u)+0.014*fold+0.004*cos(168*u)
		return skin(u,1.0)+Vector3(0,-v*length,v*(0.016*fold-0.018))


	func canvas() -> void:
		for i in ACROSS:
			var u := float(i)/ACROSS
			var w := float(i+1)/ACROSS
			var tone := 0.139 + 0.013*sin(floorf(i/20.0)*2.34)
			for j in DEPTH:
				var a := float(j)/DEPTH
				var b := float(j+1)/DEPTH
				_quad(skin(u,a),skin(w,a),skin(w,b),skin(u,b),tone)
			for j in 3:
				var a: float = [0.0,0.72,0.87][j]
				var b: float = [0.72,0.87,1.0][j]
				_quad(fringe(u,a),fringe(w,a),fringe(w,b),fringe(u,b),0.064 if j == 1 else tone)
		for u: float in [0.0,1.0]:
			for j in DEPTH:
				var a := skin(u,float(j)/DEPTH)
				var b := skin(u,float(j+1)/DEPTH)
				var lip := Vector3((u-0.5)*0.017,-0.093,0)
				_quad(a,b,b+lip,a+lip,0.11)
