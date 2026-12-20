extends Node3D
## The current runs along +X. All time, including the little rings left
## downstream by the oars, comes from the same clock as the crossing.
const WATER_LAYER := 2
const SWELL := """
uniform float seconds;
float swell(vec2 p) {
	return 0.008*sin(dot(p,vec2(1.37,2.25))-seconds*1.52)
		+ 0.005*sin(dot(p,vec2(2.94,-2.36))-seconds*2.85)
		+ 0.004*sin(dot(p,vec2(0.61,4.35))+seconds*1.19);
}
"""
const RIVER := """
shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert;
uniform sampler2D speckle : repeat_enable, filter_linear_mipmap;
uniform sampler2D mirror_map : source_color, repeat_disable, filter_linear;
uniform bool mirrored;
uniform vec4 hull; // centre XZ, aft XZ
uniform float speed;
uniform vec4 dips;
uniform float pull;
uniform vec4 catch_sites;
uniform vec4 release_sites;
uniform vec2 ages;
varying vec3 place;
""" + SWELL + """
void vertex() {
	VERTEX.y = swell(VERTEX.xz);
	place = VERTEX;
}

vec4 flecks(vec2 p) {
	return texture(speckle, p/128.0);
}

// Shelter on the upstream side, a narrow tongue of foam downstream.
float pier(vec2 p) {
	float tail = max(0.,p.x);
	float r = length(p*vec2(1.0-smoothstep(0.,0.9,tail)*0.82,1.0));
	float lip = abs(length(p)-0.165);
	return 0.62*exp(-lip*13.) + 0.74*exp(-r*3.1)
		+ smoothstep(0.0,0.2,p.x)*exp(-tail*1.54-abs(abs(p.y)-0.085-0.18*tail)*15.);
}

float distance_to_pair(vec2 p, vec4 sites) {
	return min(length(p-sites.xy),length(p-sites.zw));
}

// The disturbed spots are left in the river, not attached to the hull.
// x is the surface tilt, y the broken foam inside each ring.
vec2 rings(vec2 p, vec4 sites, float age) {
	vec2 advected = p-vec2(age*0.68,0.);
	float r = distance_to_pair(advected,sites);
	float d = r - age*0.83;
	float fade = 1.-smoothstep(0.,2.15,age);
	return vec2(cos(36.*d)*exp(-abs(d)*5.8),exp(-r*4.))*fade;
}

void fragment() {
	vec2 p = place.xz;
	vec3 eye = normalize(CAMERA_POSITION_WORLD-place);
	vec2 local = vec2(dot(p-hull.xy,vec2(hull.w,-hull.z)), dot(p-hull.xy,hull.zw));
	float dist = length(CAMERA_POSITION_WORLD-place);
	float detail = 1.0-smoothstep(10.,45.,dist);
	vec2 current = p-vec2(seconds*0.73,0.);
	vec4 eddy = flecks(current*vec2(0.65,1.28));
	vec2 curl = (eddy.xy-0.5)*0.39;
	vec4 band = flecks((current+curl)*vec2(1.77,5.23)+seconds*vec2(0.55,-0.43));
	vec4 grain = flecks((current+curl*0.33)*vec2(6.3,18.3)-seconds*vec2(1.3,0.86));
	vec4 bubbles = flecks(current*vec2(38.,64.)+curl*7.);

	// Shoreline matches the low slope and coves of ferry_shore.gd.
	float k = p.x + (p.y < -13. ? 27. : 0.);
	float shore = 0.30*sin(k*0.67)+0.15*sin(k*1.41)+0.075*cos(k*2.7)-max(p.y,-26.-p.y);
	float bank = 1.-smoothstep(-0.2,1.7,shore);
	float fringe = exp(-12.*abs(shore-place.y*4.5-0.09+0.15*(band.x-0.5)));
	vec2 piles = vec2(-5.0,-2.6)+vec2(1.52,4.6)*clamp(round((p-vec2(-5.,-2.6))/vec2(1.52,4.6)),vec2(-1.,-5.),vec2(1.,0.));
	float wash = pier(p-piles)+pier(p-vec2(7.,-0.3));
	wash += pier(p-vec2(p.x<12. ? 10.15 : 13.85,-25.19));

	// Bow waves open into a V. The frothy trail behind the stern is
	// carried sideways as it gets older.
	float travel = max(0.,local.y+1.79);
	float side = abs(local.x-travel*0.091);
	float crest = side - (0.32*travel+0.215+0.072*band.y);
	float wake = smoothstep(-1.85,-1.23,local.y)*exp(-0.23*travel);
	float waves = sin(27.*crest+eddy.w*2.0)*exp(-abs(crest)*5.)*wake;
	float trail = smoothstep(1.38,1.95,local.y)*exp(-side*1.7)*wake;
	float beam = 0.561*(1.-local.y*local.y*(local.y<0. ? 0.247 : 0.173));
	float touch = abs(abs(local.x)-beam)+max(abs(local.y)-1.9,0.);
	float hull_line = exp(-touch*12.0);
	float blade = exp(-distance_to_pair(p,dips)*5.8)*pull;
	vec2 splash = rings(p,catch_sites,ages.x)+rings(p,release_sites,ages.y);

	float ripples = speed*waves + 0.68*splash.x;
	vec2 tilt = (eddy.zw-0.5)*vec2(0.060,0.084) + (band.zw-0.5)*vec2(0.048,0.123);
	tilt += (grain.xy-0.5)*vec2(0.043,0.084)*detail;
	tilt += vec2(0.018*cos(dot(p,vec2(1.37,2.25))-seconds*1.52),0.);
	tilt *= 1.+wash*1.2+blade*3.+splash.y*2.;
	tilt += vec2(0.132*sign(local.x),-0.081)*ripples;
	vec3 n = normalize(vec3(tilt.x,1.,tilt.y));
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);

	float fresnel = pow(1.-clamp(dot(eye,n),0.,1.),3.);
	vec2 offset = (VIEW_MATRIX*vec4(tilt.x,0.,tilt.y,0.)).xy;
	offset.y += 0.78*tilt.y;
	vec2 uv = vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
	uv += offset*vec2(0.15,0.38)*(0.42+detail) + (grain.xy-0.5)*0.004;
	vec3 reflected = vec3(0.39,0.425,0.445);
	if (mirrored) {
		reflected = texture(mirror_map,clamp(uv,vec2(0.001),vec2(0.999))).rgb;
	} else {
		// In the low-cost view approximate the far tree line in the mist.
		float extent = (eye.z>0.0 ? p.y+26.0 : -p.y)/max(0.025,abs(eye.z));
		float far_x = p.x-eye.x*extent+tilt.x*2.2;
		float horizon = 2.2+flecks(vec2(far_x*0.34,2.)).r*5.4;
		float silhouette = 1.-smoothstep(horizon-0.6,horizon+0.6,extent*eye.y+tilt.y*7.);
		reflected *= 1.-0.68*silhouette;
		reflected *= 1.-0.60*(1.-smoothstep(1.4,2.,abs(p.x+5.+tilt.x*7.)));
	}
	float fleck = smoothstep(0.48,0.88,bubbles.x*0.53+grain.y*0.47);
	float tension = smoothstep(0.59,0.82,band.r*0.57+eddy.z*0.43);
	float scum = 0.27*fringe + wash*0.65 + 0.18*hull_line + blade + splash.y;
	scum += speed*(0.66*trail+0.57*abs(waves)) + tension*0.15;
	float foam = clamp(scum*(0.20+fleck+0.40*tension),0.,1.);
	float shine = (0.27+0.68*fresnel)*(1.-bank*0.38)*(1.-foam*0.57);
	float water = (0.7+0.45*eddy.y)*(1.-0.39*bank)*(1.-hull_line*0.55);
	ALBEDO = vec3(0.025,0.036,0.041)*water+vec3(0.48,0.49,0.47)*foam;
	EMISSION = reflected*shine + vec3(0.065)*foam;
	ROUGHNESS = 0.6;
}

void light() {
	DIFFUSE_LIGHT += ALBEDO*LIGHT_COLOR*max(0.,dot(NORMAL,LIGHT))*ATTENUATION/PI;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 h = normalize(LIGHT + VIEW);
		float match_n = max(0.,dot(NORMAL,h));
		float glitter = 0.19*pow(match_n,120.)+1.28*pow(match_n,960.);
		SPECULAR_LIGHT += LIGHT_COLOR*ATTENUATION*glitter;
	}
}
"""
const LEAF := """
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
varying float shade;
""" + SWELL + """
void vertex() {
	float a = INSTANCE_CUSTOM.x*TAU;
	float drift = 0.34+0.53*INSTANCE_CUSTOM.y;
	VERTEX.x += mod(seconds*drift+INSTANCE_CUSTOM.z*80.,80.) - 32.;
	VERTEX.z += sin(seconds*0.52+a)*0.073;
	VERTEX.y += swell(VERTEX.xz)+0.008;
	shade = 0.09+0.26*INSTANCE_CUSTOM.w;
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	ALBEDO = vec3(1.,0.78,0.52)*shade;
	ROUGHNESS = 0.72;
}
"""
var _surface := ShaderMaterial.new()
var _leaves := ShaderMaterial.new()
var _still := false
var _catch_time := -10.0
var _release_time := -10.0
var _in_water := false
var _last_time := -1.0


func build(still: bool, quality: int) -> void:
	_still = still
	var rng := RandomNumberGenerator.new()
	rng.seed = 4197
	# A tiny seamless field of independent random values, with mipmaps
	# to keep the highlights from sparkling in the distance.
	var words := PackedInt32Array()
	words.resize(128*128)
	for i in words.size():
		words[i] = rng.randi() - 2147483648
	var noise := Image.create_from_data(128,128,false,Image.FORMAT_RGBA8,words.to_byte_array())
	noise.generate_mipmaps()
	_surface.shader = Shader.new()
	_surface.shader.code = RIVER
	_surface.set_shader_parameter(&"speckle",ImageTexture.create_from_image(noise))
	_surface.set_shader_parameter(&"ages",Vector2(5.0,5.0))
	_surface.set_shader_parameter(&"hull",Vector4(6.0,-2.25,0.0,1.0))
	var plane := PlaneMesh.new()
	plane.size = Vector2(300,29.2)
	plane.subdivide_width = 1099 if quality>0 else 549
	plane.subdivide_depth = 113 if quality>0 else 59
	var river := MeshInstance3D.new()
	river.name = "Olha"
	river.mesh = plane
	river.position.z = -13.0
	river.material_override = _surface
	river.layers = WATER_LAYER
	river.extra_cull_margin = 0.1
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(river)
	_drift(rng,150 if quality>0 else 64)


func set_reflection(tex: Texture2D) -> void:
	_surface.set_shader_parameter(&"mirror_map",tex)
	_surface.set_shader_parameter(&"mirrored",tex!=null)


func sample(t: float, boat: Transform3D, speed: float, phase: float, effort: float) -> void:
	var clock := 0.0 if _still else t
	var aft := Vector2(boat.basis.z.x,boat.basis.z.z).normalized()
	var hull := Vector4(boat.origin.x,boat.origin.z,aft.x,aft.y)
	_surface.set_shader_parameter(&"seconds",clock)
	_leaves.set_shader_parameter(&"seconds",clock)
	_surface.set_shader_parameter(&"hull",hull)
	_surface.set_shader_parameter(&"speed",0.0 if _still else smoothstep(0.0,1.5,absf(speed)))
	var u := clampf(effort,0.0,1.0) if not _still else 0.0
	var dip := lerpf(0.145,0.23+0.17*sin(phase*TAU),u)
	var depth := 1.95*sin(dip)-0.535-boat.origin.y
	var pull := smoothstep(-0.02,0.13,depth)
	var wet := depth>0.0 and u>0.0
	if t<_last_time:
		_catch_time = -10.0
		_release_time = -10.0
		_in_water = false
	# Match the oarlocks and blade centres on the boat. Keep each pair of
	# entry and exit sites in world space after the blades move on.
	if wet or _in_water:
		var angle := lerpf(0.43,-0.48*cos(TAU*phase),u)
		var span := clampf((0.535+boat.origin.y)/sin(dip),1.53,1.95)*cos(dip)
		var x := 0.766+cos(angle)*span
		var z := -0.11+sin(angle)*span
		var a := boat*Vector3(-x,0.0,z)
		var b := boat*Vector3(x,0.0,z)
		var dips := Vector4(a.x,a.z,b.x,b.z)
		_surface.set_shader_parameter(&"dips",dips)
		if wet!=_in_water:
			if wet:
				_surface.set_shader_parameter(&"catch_sites",dips)
				_catch_time = clock
			else:
				_surface.set_shader_parameter(&"release_sites",dips)
				_release_time = clock
	_in_water = wet
	_last_time = t
	_surface.set_shader_parameter(&"ages",Vector2(clock-_catch_time,clock-_release_time))
	_surface.set_shader_parameter(&"pull",pull)


func _drift(rng: RandomNumberGenerator, count: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		var edge := Vector3(0.019*side,0.002,0.005)
		for p: Vector3 in [Vector3.FORWARD*0.069,edge,Vector3.ZERO,Vector3.ZERO,edge,Vector3.BACK*0.055]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = st.commit()
	batch.use_custom_data = true
	batch.instance_count = count
	for i in count:
		var size := rng.randf_range(0.48,1.36)
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
		var z := rng.randf_range(-25.8,-0.15)
		batch.set_instance_transform(i,Transform3D(basis,Vector3(0.0,0.0,z)))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	batch.custom_aabb = AABB(Vector3(-33,-0.15,-27),Vector3(82,0.3,28))
	_leaves.shader = Shader.new()
	_leaves.shader.code = LEAF
	var leaves := MultiMeshInstance3D.new()
	leaves.name = "WillowLeaves"
	leaves.layers = WATER_LAYER
	leaves.multimesh = batch
	leaves.material_override = _leaves
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(leaves)
