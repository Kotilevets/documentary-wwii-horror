extends Node3D
## Rain at the dugout. The clock comes from the memory, including the
## individual impacts shared by the drop, its spray and its expanding rings.
const Wear := preload("res://src/rendering/road_wear.gd")
const Shore := preload("res://src/rendering/ferry_shore.gd")
const WATER_LAYER := 2
const WEATHER := """
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform float strength;
uniform vec2 wind;
const float CELL = 0.42;
float garden(vec2 p) {
	return min(length(p-vec2(2.07,4.22)),length(p-vec2(-2.87,4.11)));
}
bool porch(vec2 p) {
	return (abs(p.x)<1.43 && p.y>4.67 && p.y<7.4)
		|| (abs(p.x)<4.12 && p.y>6.25 && p.y<11.2);
}
float fall_speed(vec2 p) {
	return 5.2+3.1*fract(dot(p,vec2(3.21,4.62)));
}
// The seed changes only at the beginning of a fall. The last .32 seconds
// of each cycle are reserved for spray, then the wake on the water.
vec4 hit(vec2 cell, float layer) {
	vec2 id = cell+vec2(48.,21.)*layer;
	vec3 r = textureLod(field,(id+.5)/128.,0.).rgb;
	float phase = seconds*(1.06+r.z*.26)+r.x;
	vec3 q = textureLod(field,(id+vec2(31.,59.)*floor(phase)+.5)/128.,0.).rgb;
	vec2 target = (cell+.5-layer*.5+(q.rg-.5)*.37)*CELL;
	float age = (fract(phase)-.58)/(1.06+r.z*.26);
	float power = smoothstep(q.z*.86,q.z*.86+.14,strength)*(.46+.54*r.y);
	// No ring or spray from a drop that struck the eaves on the way.
	if (porch(target) || porch(target-wind*(2.27/fall_speed(target)))) { power = 0.; }
	return vec4(target,age,power);
}
"""

const EARTH := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mirror_map : source_color, repeat_disable, filter_linear;
uniform bool mirrored;
""" + WEATHER + """
float basin(vec2 p, vec2 at, vec2 size) {
	vec2 d = (p-at)/size;
	return 1.-dot(d,d);
}
vec3 wake(vec2 p, float layer) {
	vec4 h = hit(floor(p/CELL+layer*.5),layer);
	vec2 d = p-h.xy;
	float r = length(d);
	float radius = .013+h.z*.36;
	float fade = h.w*smoothstep(-.012,.013,h.z)*(1.-smoothstep(.10,.31,h.z));
	float x = r-radius;
	float envelope = 1.-smoothstep(.003,.031,abs(x));
	float wave = cos(236.*x)*envelope*fade;
	return vec3(d*(wave/max(r,.001)),max(0.,wave));
}
void fragment() {
	vec2 p = UV;
	float earth = texture(soil,p*.33).r;
	float sand = texture(grit,p*.55).r;
	float worn = smoothstep(.27,.82,COLOR.r+(earth-.12)*1.8);
	vec3 grain = texture(field,p*23./128.).rgb-.5;
	vec3 rough = texture(field,p*5.7/128.).rgb-.5;
	vec3 wash = texture(field,p*1.73/128.).rgb-.5;
	float width = max(length(dFdx(p)),length(dFdy(p)));
	float bed = smoothstep(.48,.71,garden(p));
	float hollows = basin(p,vec2(.08,2.38),vec2(.79,1.36));
	hollows = max(hollows,basin(p,vec2(1.38,3.83),vec2(.71,.64)));
	hollows = max(hollows,basin(p,vec2(-1.49,3.88),vec2(.61,.55)));
	hollows = max(hollows,basin(p,vec2(-2.34,3.24),vec2(.84,.5)));
	hollows = max(hollows,basin(p,vec2(2.68,3.33),vec2(.92,.44)));
	hollows = max(hollows,basin(p,vec2(-.37,-1.47),vec2(.56,1.12)));
	float wet = max(.13+hollows*.49,.34*worn-.17)+wash.r*.71+rough.b*.44+grain.r*.29;
	float water = smoothstep(.30,.39,wet)*bed;
	if (porch(p)) { water = 0.; }
	float moist = smoothstep(-.47,.36,wet);
	float grey = mix(earth*.82+.016,sand*1.22+.057,worn)*(.39+.61*COLOR.g);
	float base = clamp(grey*(.92+.19*rough.r)*(.84-.41*moist),.013,.32);
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	vec2 land = (.047*rough.rg+.081*grain.gb)*(1.-water);
	vec3 wave = vec3(0.);
	if (strength>0. && water>0. && width<.031) {
		wave = (wake(p,0.)+wake(p,1.))*(1.-smoothstep(.006,.031,width));
	}
	vec2 slope = .118*wave.xy+.014*rough.rb+.01*grain.rg;
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	vec3 up = mat3(VIEW_MATRIX)*n;
	NORMAL = normalize(mix(NORMAL+mat3(VIEW_MATRIX)*vec3(land.x,0.,land.y),up,water));
	float skim = 1.-clamp(dot(eye,n),0.,1.);
	vec3 reflected = vec3(.088,.151,.22)*(.77+.21*wash.b);
	if (mirrored) {
		vec2 uv = vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
		vec3 offset = mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y);
		uv += vec2(.24*offset.x,.34*offset.y+.27*slope.y);
		reflected = texture(mirror_map,clamp(uv,vec2(.001),vec2(.999))).rgb;
	}
	float crest = max(0.,wave.z*.19+.16*dot(wave.xy,eye.xz));
	EMISSION = water*(reflected*(.33+.52*pow(skim,3.))+vec3(.67,.85,1.)*crest);
	ALBEDO = mix(vec3(1.,.88,.75)*base,vec3(.027,.032,.035),water);
	ROUGHNESS = mix(.84-.43*moist,.18,water);
	SPECULAR = mix(.24,.57,max(water,.45*moist));
}
"""

const DROPS := """
shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 flame;
uniform bool striking;
varying vec3 tint;
varying float opacity;
""" + WEATHER + """
void vertex() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec4 r = INSTANCE_CUSTOM;
	vec3 dir = vec3(wind.x,-1.,wind.y);
	vec3 centre;
	float power;
	float span;
	float size;
	bool bead = false;
	if (striking) {
		vec2 cell = MODEL_MATRIX[3].xz;
		vec4 h = hit(cell,r.x);
		float t = h.z;
		power = h.w;
		centre = vec3(h.x,.009+.008*sin(h.x*5.)*cos(h.y*2.7),h.y);
		// The separate seed bed models its own water level and runoff.
		centre.y += .083*(1.-smoothstep(.28,.65,garden(h.xy)));
		bead = r.y>.15;
		if (bead) {
			float life = .12+.09*r.z;
			float u = clamp(t/life,0.,1.);
			float angle = TAU*(r.y+r.w*.24);
			vec2 away = vec2(cos(angle),sin(angle))*(.23+.36*r.w);
			centre.xz += away*t;
			centre.y += 4.9*t*(life-t);
			dir = normalize(vec3(away.x,4.9*(life-2.*t),away.y));
			span = .007+.012*r.w;
			size = .004+.003*r.z;
			power *= sin(PI*u)*smoothstep(.42,.54,garden(h.xy));
		} else {
			float speed = fall_speed(h.xy);
			dir.xz /= speed;
			centre += dir*t*speed;
			span = min(.12+.046*r.w,max(.0,-t*speed*1.9));
			size = .002+.0013*r.z;
			power *= smoothstep(.0,.055,-t);
			power *= 1.-smoothstep(1.87,2.26,centre.y);
		}
	} else {
		// Higher, sparser curtain in the trees, anchored in world space.
		float speed = 5.9+3.1*r.z;
		float cycle = r.x+seconds*speed*.1;
		float y = 10.*(1.-fract(cycle));
		dir.xz /= speed;
		vec2 p = MODEL_MATRIX[3].xz+fract(floor(cycle)*vec2(.75488,.56984)+r.y)*23.;
		p += dir.xz*(5.-y);
		p = eye.xz+mod(p-eye.xz+14.5,29.)-14.5;
		centre = vec3(p.x,y,p.y);
		power = smoothstep(.92*r.w,.92*r.w+.08,strength)*(.44+.56*r.z);
		power *= smoothstep(.08,.31,y)*(1.-smoothstep(8.,10.,y));
		span = speed*(.012+.012*r.w);
		size = .002+.002*r.y;
	}
	if (centre.y<2.38 && (porch(centre.xz) || (!striking && porch(centre.xz-dir.xz*(2.27-centre.y))))) {
		power = 0.;
	}
	vec3 rel = centre-eye;
	float dist = length(rel);
	power *= smoothstep(.23,.83,dist)*(1.-smoothstep(9.,14.,dist));
	if (power<.002) { size = 0.; span = 0.; }
	vec3 side = cross(dir,rel);
	side *= inversesqrt(max(dot(side,side),.000001));
	size *= 1.+.22*dist;
	VERTEX = centre+(UV.x-.5)*size*side+dir*(UV.y-.5)*span;
	float warm = min(length(centre-vec3(-1.,1.4,5.08)),length(centre-vec3(2.12,1.41,5.91)));
	warm = min(warm,length(centre-flame)*1.58);
	tint = mix(vec3(1.,.69,.34),vec3(.36,.57,.81),smoothstep(.37,2.54,warm));
	opacity = power*(bead ? .76 : .39)*(1.-.53*smoothstep(1.3,9.,dist));
}
void fragment() {
	float edge = 1.-smoothstep(.04,.51,abs(UV.x-.5));
	float tip = smoothstep(.0,.76,UV.y)*(1.-smoothstep(.83,1.,UV.y));
	ALBEDO = tint;
	ALPHA = opacity*edge*tip;
}
"""

var lantern: OmniLight3D
var _camera: Camera3D
var _glass: Camera3D
var _ground := ShaderMaterial.new()
var _fall := ShaderMaterial.new()
var _impacts := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _batches: Array[MultiMeshInstance3D] = []


func setup(clearing: Node3D, rich: bool) -> void:
	name = "FirstRain"
	_camera = clearing.get("camera") as Camera3D
	var paths := clearing.get_node("Footpaths") as MeshInstance3D
	var boards := clearing.get_node("Threshold") as MeshInstance3D
	# Never edit a shared material from the daytime clearing.
	var oak := boards.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	oak.roughness = .36
	oak.albedo_color = Color("c2b9af")
	oak.metallic_specular = .53
	oak.normal_scale = .57
	boards.material_override = oak
	_ground.shader = Shader.new()
	_ground.shader.code = EARTH
	_ground.set_shader_parameter("soil",Shore.SOIL)
	_ground.set_shader_parameter("grit",Shore.GRIT)
	paths.material_override = _ground
	paths.layers = WATER_LAYER
	_fall.shader = Shader.new()
	_fall.shader.code = DROPS
	_impacts.shader = _fall.shader
	_impacts.set_shader_parameter("striking",true)
	for mat: ShaderMaterial in [_ground,_fall,_impacts]:
		mat.set_shader_parameter("field",Wear.noise_tile())
	_rng.seed = 57161
	_curtain(rich)
	_spray(rich)
	if rich and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()!="gl_compatibility":
		_reflection()
	sample(0.,0.,false)


func _batch(label: String, mat: ShaderMaterial, count: int) -> MultiMesh:
	var field := MultiMeshInstance3D.new()
	field.name = label
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = QuadMesh.new()
	mesh.instance_count = count
	mesh.custom_aabb = AABB(Vector3(-33.,-.4,-33.),Vector3(66.,11.,66.))
	field.multimesh = mesh
	field.layers = WATER_LAYER
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	field.material_override = mat
	_batches.append(field)
	add_child(field)
	return mesh


func _curtain(rich: bool) -> void:
	var batch := _batch("Rain",_fall,16200 if rich else 6100)
	for i in batch.instance_count:
		var p := Vector3(_rng.randf_range(-14.5,14.5),0.,_rng.randf_range(-14.5,14.5))
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		batch.set_instance_custom_data(i,Color(_rng.randf(),_rng.randf(),_rng.randf(),_rng.randf()))


func _spray(rich: bool) -> void:
	# Two interleaved lattices. Each group holds one arriving drop and
	# the two or three glints thrown up by that particular impact.
	var group := 4 if rich else 3
	var width := 36 if rich else 24
	var batch := _batch("Spray",_impacts,width*width*2*group)
	var i := 0
	for layer in 2:
		for x in width:
			for z in width:
				var p := Vector3(x-width*.5,0.,z-width*.5+4.)
				for j in group:
					batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
					batch.set_instance_custom_data(i,Color(layer,float(j)/group,_rng.randf(),_rng.randf()))
					i += 1


func _reflection() -> void:
	# Mirror the actual view under the flat centre of the clearing. Neither
	# the ground nor the drop batches can be sampled recursively.
	var mirror := SubViewport.new()
	mirror.size = Vector2i(480,270)
	mirror.gui_disable_input = true
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(mirror)
	_glass = Camera3D.new()
	_glass.cull_mask = _camera.cull_mask & ~WATER_LAYER
	_glass.near = _camera.near
	_glass.far = _camera.far
	mirror.add_child(_glass)
	_glass.current = true
	_ground.set_shader_parameter("mirror_map",mirror.get_texture())
	_ground.set_shader_parameter("mirrored",true)


func sample(clock: float, intensity: float, still: bool) -> void:
	var t := 0. if still else clock
	var rain := 0. if still else clampf(intensity,0.,1.)
	for batch in _batches:
		batch.visible = rain>.001
	var wind := Vector2(1.34+.57*sin(.63*t)+.23*sin(1.3*t),-.51+.29*sin(.44*t))
	var flame := Vector3.DOWN*20.
	if is_instance_valid(lantern) and lantern.is_visible_in_tree() and lantern.light_energy>0.:
		flame = lantern.global_position
	for mat: ShaderMaterial in [_ground,_fall,_impacts]:
		mat.set_shader_parameter("seconds",t)
		mat.set_shader_parameter("strength",rain)
		mat.set_shader_parameter("wind",wind)
	_fall.set_shader_parameter("flame",flame)
	_impacts.set_shader_parameter("flame",flame)
	if _glass:
		var flip := Vector3(1.,-1.,1.)
		_glass.position = _camera.position*flip
		_glass.basis = Basis(_camera.basis.x*flip,-_camera.basis.y*flip,_camera.basis.z*flip)
		_glass.fov = _camera.fov
		_glass.reset_physics_interpolation()
