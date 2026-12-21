extends RefCounted
## Late summer. Warm shafts in the clearing, cool shadows in the trees.
const Camp := preload("res://src/rendering/camp_clearing.gd")
const FILM := """
shader_type canvas_item;
uniform float time;
void fragment(){
	vec3 c=texture(TEXTURE,UV).rgb;
	float y=dot(c,vec3(.25,.64,.11));
	vec2 d=(UV-.5)*vec2(1.27,1.);
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+time,vec2(.06711056,.00583715))))-.5;
	vec3 lifted=c*vec3(1.04,1.02,.957)+vec3(.018,.028,.031);
	vec3 toned=mix(vec3(y),lifted,.93);
	toned=mix(toned,toned*vec3(1.041,1.014,.967),smoothstep(.26,.91,y));
	toned=(toned-.38)*1.127+.38;
	COLOR=vec4(toned*(1.-.39*dot(d,d))+.012*grain,1.);
}"""
const MOTES := """
shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,shadows_disabled;
uniform float ticks;
varying float light;
void vertex(){
	vec3 q=MODEL_MATRIX[3].xyz;
	float phase=q.x*8.+q.z*4.;
	float drift=ticks*.56;
	q.x+=.52*sin(.95*drift+q.y)+.17*cos(2.*drift+phase);
	q.y+=.25*sin(1.51*drift+phase)+.039*sin(6.*drift+phase);
	q.z+=.26*sin(.81*drift+phase);
	float d=length(q-INV_VIEW_MATRIX[3].xyz);
	light=(.3+.27*sin(phase+drift*2.))*smoothstep(.37,1.4,d)*(1.-smoothstep(5.,12.,d));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(q,1.));
	VERTEX.xy*=.004+.006*fract(phase);
}
void fragment(){
	ALBEDO=vec3(1.,.905,.56);
	ALPHA=light*(1.-smoothstep(.07,.49,length(UV-.5)));
}"""
var focus := CameraAttributesPractical.new()
var filter := ShaderMaterial.new()
var dust := ShaderMaterial.new()
var _paper := OmniLight3D.new()
var _high := false


func setup(world: Camp, screen: SubViewportContainer, quality: int) -> void:
	_high = quality>0 and RenderingServer.get_current_rendering_method()=="forward_plus"
	for child in world.get_children():
		if child is WorldEnvironment:
			var env: Environment = child.environment
			env.ambient_light_color = Color("e1e9f0")
			env.ambient_light_energy = .66
			env.fog_light_color = Color("d0dcca")
			env.fog_density = .013
			env.fog_light_energy = .69
			env.fog_height_density = .0027
			env.fog_sun_scatter = .27
			env.tonemap_exposure = 1.08
		if child is DirectionalLight3D:
			child.look_at(Vector3(.81,-.65,-.31))
			child.light_color = Color("ffe3b2")
			child.light_energy = 2.44
			child.shadow_normal_bias = .51
			child.shadow_blur = 1.46
	filter.shader = Shader.new()
	filter.shader.code = FILM
	screen.material = filter
	world.camera.near = .022
	world.camera.add_child(_paper)
	_paper.visible = false
	_paper.position = Vector3(-.32,.22,-.06)
	_paper.omni_range = 1.02
	_paper.omni_attenuation = 1.08
	_paper.light_color = Color("fff6df")
	_paper.light_energy = .34
	if _high:
		world.camera.attributes = focus
		focus.dof_blur_far_enabled = true
		focus.dof_blur_far_transition = .65
	if quality>0 and not world._still:
		_pollen(world)


func _pollen(world: Camp) -> void:
	dust.shader = Shader.new()
	dust.shader.code = MOTES
	var mesh := QuadMesh.new()
	mesh.material = dust
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = 411
	var rng := RandomNumberGenerator.new()
	rng.seed = 69384
	for i in batch.instance_count:
		var p := Vector3(rng.randf_range(-6.,6.),rng.randf_range(.21,4.65),rng.randf_range(-5.,8.))
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
	var field := MultiMeshInstance3D.new()
	field.name = "Thistledown"
	field.multimesh = batch
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(field)


func sample(t: float, near_page: bool, distance: float, blur: float) -> void:
	filter.set_shader_parameter("time",floorf(t*24.))
	if dust.shader:
		dust.set_shader_parameter("ticks",t)
	_paper.visible = near_page
	if _high:
		focus.dof_blur_amount = blur
		focus.dof_blur_far_distance = distance
		focus.dof_blur_far_transition = .28 if distance<1. else 2.2
