extends Node3D
## Ambient details only. World coordinates match the four Act II clearings.
## All motion is a function of chapter time, including the weather shaders.

const Train := preload("res://src/rendering/road78_life_train.gd")
const Sound := preload("res://src/rendering/road78_life_audio.gd")
const Weather := preload("res://src/rendering/village_weather.gd")
const HEARTH := Vector3(-32., .15, -6.)
const STOVE := Vector3(-33., 4.8, -7.)
const ASH := [Vector3(-66.,.5,-69.), Vector3(-17.,.5,-69.), Vector3(32.,.5,66.)]
const POOLS := [Vector3(38.,.024,-72.), Vector3(88.,.019,-50.),
		Vector3(-51.,.021,-29.), Vector3(49.,.022,27.)]
const RADII := [Vector2(13.,12.), Vector2(12.,14.), Vector2(19.,23.), Vector2(22.,24.)]
const BOUNDS := AABB(Vector3(-128.,-2.,-100.),Vector3(256.,24.,200.))

const SMOKE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform vec3 drift;
uniform float height;
uniform float width;
uniform float opacity;
uniform float dusk;
uniform float steam;
uniform float ash;
varying flat vec3 params;
void vertex(){
	vec4 r = INSTANCE_CUSTOM;
	float age = fract(r.x + seconds * .154);
	float growth = mix(age * 2.7, sqrt(age), smoothstep(.0,.21,age));
	vec3 p = MODEL_MATRIX[3].xyz;
	p += vec3(0.,height*growth,0.) + drift * mix(age*age, pow(age,1.24), steam);
	p += vec3(sin(5.4*r.y+age*4.),r.z-.5,cos(8.*r.y+age*4.)) * age * width * .27;
	float diameter = (.83 + width*growth) * (.82 + .43*r.z);
	vec3 side = INV_VIEW_MATRIX[0].xyz * diameter;
	vec3 up = INV_VIEW_MATRIX[1].xyz * diameter;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side,0.),vec4(up,0.),
			vec4(INV_VIEW_MATRIX[2].xyz,0.),vec4(p,1.));
	float low = .66*(1.-smoothstep(.0,.13,age));
	params = vec3(age,r.w,(1.-smoothstep(.21,1.,age))*(opacity+low));
}
void fragment(){
	vec2 uv = .48*UV + vec2(params.y,params.x*.22+params.y);
	float coarse = texture(field,uv).r;
	float detail = texture(field,uv*2.91-params.x*.21).r;
	float size = length(2.*UV-1.) + .39*(.5-coarse) + .16*(.5-detail);
	float fringe = 1.-smoothstep(.09,.93,size);
	float value = mix(.278,.041,ash)*(.37+coarse+.48*detail)*(1.-.74*dusk);
	ALBEDO = vec3(value)*vec3(1.04,1.,.967);
	ALPHA = fringe*params.z*(.38+.62*coarse);
}
"""

const SPARKS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float seconds;
uniform float flame;
varying flat vec3 fire;
void vertex(){
	vec4 r = INSTANCE_CUSTOM;
	float u = fract(r.w + seconds*(.34 + .41*r.z));
	float flame_tip = step(.75, r.y)*flame;
	vec3 p = MODEL_MATRIX[3].xyz;
	float angle = r.x*6.283;
	float radius = mix(.18+.93*r.z,.05+.239*r.z,flame);
	p += vec3(cos(angle),0.,sin(angle))*radius;
	p.y -= (1.-flame)*.134*radius;
	float spark = step(.36,r.y)*(1.-flame_tip);
	p += spark*vec3(.97*u*u+.16*u*sin(32.*u+angle),u*(1.1+1.7*r.x),-.37*u);
	vec2 span = mix(vec2(.101,.053),vec2(.028,.073),spark);
	float wave = .81+.19*sin(13.*seconds+angle*2.);
	span = mix(span,vec2(.21,.74*wave*(.62+.47*r.w)),flame_tip);
	p.y += flame_tip*span.y*.34;
	vec3 side = INV_VIEW_MATRIX[0].xyz*span.x;
	vec3 up = vec3(.213*flame_tip,1.,.0)*span.y;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side,0.),vec4(up,0.),
			vec4(INV_VIEW_MATRIX[2].xyz,0.),vec4(p,1.));
	fire = vec3(wave*mix(1.,1.-smoothstep(.09,.94,u),spark),flame_tip,angle);
}
void fragment(){
	vec2 d = UV*2.-1.;
	d.x += fire.y*(.32*sin(d.y*3.+17.*seconds+fire.z)+.37*sin(11.*seconds+5.*d.y-fire.z))*(1.-UV.y);
	d.x *= 1.+fire.y*2.5*pow(1.-UV.y,2.);
	float hot = 1.-smoothstep(.03,.95,length(d));
	ALBEDO = mix(vec3(.9,.069,.003),vec3(2.6,.82,.19),hot*fire.y);
	ALPHA = hot*fire.x;
}
"""

const RIPPLE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float seconds;
uniform float strength;
uniform float impact = -5.;
uniform vec3 splash;
varying flat float alpha;
void vertex(){
	vec4 r = INSTANCE_CUSTOM;
	float t = fract(r.x + seconds*(.61+.33*r.y));
	vec3 p = MODEL_MATRIX[3].xyz;
	float radius = .02 + t*(.31+r.z*.28);
	alpha = smoothstep(r.w*.81,r.w*.81+.12,strength)*(1.-t)*.45;
	if (INSTANCE_ID==0){
		t = clamp(seconds-impact,0.,1.);
		p = splash;
		radius = .21+1.94*t;
		alpha = (1.-t)*.78;
	}
	VERTEX = vec3(VERTEX.x,0.,VERTEX.y)*radius;
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),
			vec4(0.,0.,1.,0.),vec4(p,1.));
}
void fragment(){
	float d = length(2.*UV-1.);
	float ring = min(abs(d-.85),abs(d-.49)+.04);
	ALBEDO = vec3(.29,.31,.32);
	ALPHA = alpha*(1.-smoothstep(.018,.138,ring));
}
"""

const LEAF := """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, shadows_disabled;
uniform float seconds;
uniform float flakes;
varying flat float tone;
void vertex(){
	vec4 r = INSTANCE_CUSTOM;
	float t = fract(r.y+seconds*(.087+.036*r.z));
	vec2 q = MODEL_MATRIX[3].xz + vec2((7.+8.*flakes)*t, cos(r.x*31.+4.*t)-1.7*t);
	vec2 eye = INV_VIEW_MATRIX[3].xz;
	q = eye+mod(q-eye+21.,42.)-21.;
	float y = (1.-t)*8.04;
	float a = r.z*37.+seconds*(2.47+r.w*3.2);
	float fade = smoothstep(.0,.07,t)*(1.-smoothstep(.91,1.,t));
	fade *= smoothstep(1.,3.,length(q-eye))*(1.-smoothstep(13.,21.,length(q-eye)));
	vec3 p = vec3(q.x,y,q.y);
	vec3 u = vec3(cos(a),sin(a),.0)*.067;
	vec3 v = vec3(-sin(a)*cos(a),cos(a)*cos(a),sin(a))*.115;
	VERTEX = p + ((UV.x-.5)*u+(UV.y-.5)*v)*fade*(1.-.58*flakes);
	tone = .061 + .124*r.y;
}
void fragment(){
	if(length((UV-.5)*2.) > 1.) discard;
	ALBEDO = mix(vec3(tone,tone*.62,tone*.24),vec3(tone*1.7),flakes);
}
"""

static var _noise: Texture2D
var _train: Train
var _audio: Sound
var _rng := RandomNumberGenerator.new()
var _clocked: Array[ShaderMaterial] = []
var _drops: ShaderMaterial
var _rings: ShaderMaterial
var _light: OmniLight3D
var _moving := true
var _phase := .0
var _late := false
var _marshland := false


func build(zone: String, leg: int, seed_value: int) -> void:
	for child in get_children():
		child.free()
	_train = null
	_light = null
	_rings = null
	_drops = null
	_clocked.clear()
	_rng.seed = seed_value + leg*3011
	_phase = _rng.randf_range(0., TAU)
	_late = leg >= 4
	_marshland = zone == "marsh"
	_moving = not GameState.flag("reduce_motion")
	var centres := []
	var quality := GameState.graphics_quality()
	if _moving and zone in ["ash","haven"]:
		_fall(quality, zone == "ash")
	match zone:
		"ash":
			_smoke(self, STOVE, 9., 4., .26)
			for point: Vector3 in ASH:
				centres.append(point)
				_smoke(self, point, 6.7, 3.65, .17)
				_embers(point, false)
		"haven":
			centres.append(HEARTH)
			_smoke(self, HEARTH, 5.3, 2.18, .143)
			_embers(HEARTH, true)
		"rail":
			_train = Train.new()
			_train.name = "Freight"
			add_child(_train)
			_train.build(leg, _rng)
			_smoke(_train, Train.STACK, 10., 10.93, .39)
		"marsh":
			if _moving:
				_marsh(quality)
	_audio = Sound.new()
	add_child(_audio)
	_audio.build(zone, centres, seed_value)


func pose(clock: float, camera_at: Vector3, active: bool) -> void:
	if _train:
		_train.pose(clock, camera_at)
	if _moving:
		for mat in _clocked:
			mat.set_shader_parameter(&"seconds", clock)
	var rain := .58 + .19 * sin(clock*.133+_phase) + .131 * cos(clock*.24)
	var impact := Vector3.ZERO
	if _drops:
		_drops.set_shader_parameter(&"strength", rain)
		_drops.set_shader_parameter(&"wind", Vector2(1.27+.55*sin(.37*clock), -.73))
		_rings.set_shader_parameter(&"strength", rain)
	if _light and _moving:
		_light.light_energy = 1.37 + .118 * sin(17.*clock) + .13 * cos(26.*clock)
	if _marshland:
		impact = _nearest_water(camera_at, clock)
	if _audio.pose(clock, camera_at, active, _train, rain, impact) and _rings:
		_rings.set_shader_parameter(&"splash", impact)
		_rings.set_shader_parameter(&"impact", clock)


func _fall(quality: int, ash: bool) -> void:
	var mat := _material(LEAF)
	mat.set_shader_parameter(&"flakes", float(ash))
	var count := 112 + quality * 124
	var leaves := _patch(self, "Ash" if ash else "Leaves", mat, count, BOUNDS)
	for i in count:
		var point := Vector3(_rng.randf_range(-21.,21.), .0, _rng.randf_range(-21.,21.))
		leaves.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))


func _material(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	_clocked.append(mat)
	return mat


func _patch(parent: Node3D, label: String, mat: ShaderMaterial, count: int, box: AABB) -> MultiMesh:
	var sheet := MultiMeshInstance3D.new()
	sheet.name = label
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(sheet)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = QuadMesh.new()
	mesh.instance_count = count
	mesh.custom_aabb = box
	for i in count:
		mesh.set_instance_transform(i, Transform3D.IDENTITY)
		mesh.set_instance_custom_data(i, Color(float(i)/count, _rng.randf(), _rng.randf(), _rng.randf()))
	sheet.multimesh = mesh
	return mesh


func _smoke(parent: Node3D, point: Vector3, height: float, width: float, opacity: float) -> void:
	if not _noise:
		var field := FastNoiseLite.new()
		field.seed = 92542
		field.frequency = .046
		field.fractal_octaves = 4
		_noise = ImageTexture.create_from_image(field.get_seamless_image(192,192))
	var mat := _material(SMOKE)
	var steam := parent == _train
	var wind := Vector3(height*.71,.0,-height*.27)
	if steam:
		wind = -_train.basis.x * (Train.SPEED / .154)
	mat.set_shader_parameter(&"field", _noise)
	mat.set_shader_parameter(&"drift", wind)
	mat.set_shader_parameter(&"height", height)
	mat.set_shader_parameter(&"width", width)
	mat.set_shader_parameter(&"opacity", opacity)
	mat.set_shader_parameter(&"steam", float(steam))
	mat.set_shader_parameter(&"ash", float(point != HEARTH))
	mat.set_shader_parameter(&"dusk", float(_late))
	var box := AABB(point - Vector3(width,2.,width), Vector3(width*2.,height+width,2.*width))
	box = box.merge(AABB(box.position + parent.basis.inverse()*wind, box.size))
	var mesh := _patch(parent, "Smoke", mat, 52 if steam else 23, box)
	for i in mesh.instance_count:
		mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))


func _embers(point: Vector3, haven: bool) -> void:
	var mat := _material(SPARKS)
	mat.set_shader_parameter(&"flame", float(haven))
	var box := AABB(point - Vector3(1.,.36,1.), Vector3(3.,4.,2.))
	var mesh := _patch(self, "Coals", mat, 58 if haven else 33, box)
	for i in mesh.instance_count:
		mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
	if haven:
		_light = OmniLight3D.new()
		_light.position = point + Vector3.UP*.43
		_light.light_color = Color(1.,.571,.271)
		_light.omni_range = 4.81
		_light.light_energy = 1.37
		add_child(_light)


func _marsh(quality: int) -> void:
	var shower := MultiMeshInstance3D.new()
	shower.name = "Rain"
	shower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shower.multimesh = Weather.rain_tile(Weather.COUNTS[quality], BOUNDS)
	_drops = ShaderMaterial.new()
	_drops.shader = Weather.RAIN
	for roof: String in ["house","barn","neighbour"]:
		_drops.set_shader_parameter(roof, Vector4(500.,500.,1.,1.))
	_clocked.append(_drops)
	shower.material_override = _drops
	add_child(shower)
	_rings = _material(RIPPLE)
	var per_pool := 64 + 78 * quality
	var mesh := _patch(self, "Ripples", _rings, 1 + per_pool * POOLS.size(), BOUNDS)
	for j in POOLS.size():
		for i in per_pool:
			var d: Vector2 = Vector2.RIGHT.rotated(TAU*_rng.randf()) * sqrt(_rng.randf()) * .86 * RADII[j]
			var p: Vector3 = POOLS[j] + Vector3(d.x,.009,d.y)
			mesh.set_instance_transform(j*per_pool+i+1, Transform3D(Basis.IDENTITY,p))


func _nearest_water(eye: Vector3, clock: float) -> Vector3:
	var best := Vector3.INF
	var drift := Vector2.RIGHT.rotated(_phase + .42*clock)*4.6
	for i in POOLS.size():
		var d: Vector3 = eye - POOLS[i]
		var q: Vector2 = ((Vector2(d.x,d.z) + drift) / RADII[i]).limit_length(.81) * RADII[i]
		var p: Vector3 = POOLS[i] + Vector3(q.x, .012, q.y)
		if p.distance_squared_to(eye) < best.distance_squared_to(eye):
			best = p
	return best


func rolling() -> bool:
	if _train==null:
		return false
	var front := -Train.SPEED*_train.until_centre
	return front>=-85. and front<=85.+_train.length_m
