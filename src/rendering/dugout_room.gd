extends "res://src/scenes/epilogue/report_table.gd"
## Inside the dugout, with the table surface at y=0. Separate camera and
## lights; nothing in this world participates in the garrison simulation.
const Props := preload("res://src/rendering/study_props.gd")
const LAMP := Vector3(-0.555,0,-0.145)
const FRAME_GRADE := """
shader_type canvas_item;
uniform float grain_clock;
void fragment() {
	vec3 rgb = texture(TEXTURE, UV).rgb;
	float grey = dot(rgb, vec3(0.28,0.59,0.13));
	float noise = fract(52.982 * fract(dot(floor(FRAGCOORD.xy) + grain_clock,vec2(0.06711056,0.00583715)))) - 0.5;
	vec2 d = (UV - vec2(0.5,0.46))*vec2(1.19,1.0);
	float v = clamp(grey * (1.015 - 0.84*dot(d,d)) + noise * 0.029,0.0,1.0);
	vec3 film = mix(vec3(0.025,0.022,0.021),vec3(1.0,0.97,0.86),vec3(v));
	film += vec3(0.088,-0.012,-0.092)*sin(v*3.14159);
	COLOR = vec4(mix(film, rgb, 0.30),1.);
}
"""
const CHIMNEY := """
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled;
void fragment() {
	float rim = pow(1.0-abs(dot(NORMAL,VIEW)),2.2);
	ALBEDO = vec3(0.87,0.81,0.63);
	ROUGHNESS = 0.12;
	ALPHA = 0.027+0.34*rim;
}
"""
const HALO := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform float power;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float dist = 2.0*length(UV-vec2(0.5));
	ALBEDO = vec3(1.0,0.62,0.24);
	ALPHA = power*(0.65*exp(-10.*dist)+0.085*pow(max(0.,1.-dist),2.));
}
"""
var flame := Node3D.new()
var key: OmniLight3D
var glow: ShaderMaterial
var steam: Array[MeshInstance3D] = []
var _coal: OmniLight3D


func build(screen: SubViewportContainer) -> void:
	_rng.seed = 733
	_grade = _shader(FRAME_GRADE)
	screen.material = _grade
	camera = Camera3D.new()
	camera.near = 0.009
	camera.far = 7.0
	add_child(camera)
	camera.current = true
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025,0.024,0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.17
	env.ambient_light_color = Color("dedee2")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.68
	env.tonemap_white = 3.8
	if GameState.graphics_quality()>0 and RenderingServer.get_current_rendering_method()=="forward_plus":
		# The quilted coat uses canvas. Resolve its moving sleeve and
		# the hand on the sheet within a hand's breadth of each surface.
		env.ssao_enabled = true
		env.ssao_radius = .105
		env.ssao_intensity = 1.65
		env.ssao_detail = .76
		env.ssao_light_affect = .39
	world.environment = env
	add_child(world)
	_shelter()
	_desk()
	_oil_lamp()
	_enamel()
	cup.position = Vector3(0.49,0,0.29)
	cup.rotation.y = -PI*0.5
	_vapour()
	# Soft reflected light from the sheet, cool edge of the morning slit.
	_light(Vector3(0.24,0.63,0.52),0.34,2.66,Color("ffe6ce"))
	_light(Vector3(0.95,0.88,-1.19),1.29,2.19,Color("d9e7ff"))
	_light(Vector3(-0.53,0.97,-1.10),0.61,1.5,Color("ffe6c4"))
	_ambient_patches()


func _shader(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	return mat


func _light(p: Vector3, energy: float, reach: float, tint: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.18
	add_child(light)
	return light


func _emit(tint: Color, intensity := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = intensity
	return m


func _desk() -> void:
	for i in 7:
		var z := (i-3)*0.154
		var plank := _block(self,Vector3(0,-0.025,z),Vector3(1.72,0.05,0.153),0.74+_rng.randf_range(-0.09,0.09),"wood")
		plank.rotation.x = _rng.randf_range(-0.002,0.002)
		for x: float in [-0.747,0.747]:
			_cyl(self,Vector3(x,0.0001,z-0.035),0.0038,0.001,0.21)
			_cyl(self,Vector3(x,0.0001,z+0.035),0.0038,0.001,0.21)
	for i in 44:
		var cut := _block(self,Vector3(_rng.randf_range(-0.76,0.76),0.00019,_rng.randf_range(-0.52,0.51)),
				Vector3(_rng.randf_range(0.012,0.092),0.00009,0.00059),_rng.randf_range(0.16,0.51))
		cut.rotation.y = _rng.randf_range(-0.43,0.43)
	for side: float in [-1,1]:
		for z: float in [-0.43,0.43]:
			_block(self,Vector3(side*0.75,-0.4,z),Vector3(0.09,0.75,0.09),0.58,"wood")
		_block(self,Vector3(side*0.75,-0.1,0),Vector3(0.068,0.10,1.04),0.57,"wood")
	# Field notebook, string, folded paper and two brass clips.
	var book := Node3D.new()
	book.position = Vector3(0.53,0,-0.177)
	book.rotation.y = -0.24
	add_child(book)
	_block(book,Vector3(0,0.014,0),Vector3(0.169,0.027,0.212),0.49,"canvas")
	for i in 5:
		_block(book,Vector3(0.007,0.007+0.0036*i,0),Vector3(0.16,0.003,0.207-i*0.0004),0.75-0.037*i)
	_block(book,Vector3(-0.076,0.014,0),Vector3(0.023,0.03,0.212),0.21)
	_block(book,Vector3(0.056,0.014,0),Vector3(0.008,0.030,0.214),0.23)
	_block(book,Vector3(-0.002,0.028,-0.018),Vector3(0.081,0.0009,0.043),0.75)
	for i in 3:
		_block(book,Vector3(-0.005,0.0286,-0.03+i*0.01),Vector3(0.057-0.007*i,0.00015,0.0015),0.31)
	for i in 3:
		var sheet := _block(self,Vector3(-0.506,0.0012+i*0.0006,0.163),Vector3(0.193,0.0005,0.125),0.63+0.06*i)
		sheet.rotation.y = 0.35-0.113*i
	Props.rest(self,"glasses",Vector3(-0.509,0.003,0.172),-0.33)
	Props.rest(self,"phone",Vector3(0.645,0,-0.394),0.18)
	_ring(self,Vector3(0.392,0.00025,0.235),0.043,0.001,0.27)
	_ring(self,Vector3(0.390,0.00025,0.234),0.045,0.00045,0.32)


func _shelter() -> void:
	# Split logs, chinking, posts and rafters. A narrow gap admits daylight.
	_block(self,Vector3(0,0.24,-1.805),Vector3(4.7,2.50,0.10),0.105)
	for i in 12:
		var y := -0.70+0.193*i
		var log_piece := _cyl(self,Vector3(0,y,-1.68),_rng.randf_range(0.098,0.112),4.24,
				_rng.randf_range(0.48,0.68),"wood")
		log_piece.rotation.z = PI/2.0
		if i in [6,7,8]:
			var seam := _block(self,Vector3(1.03,y-0.098,-1.612),Vector3(0.78,0.009,0.021),0.5)
			seam.material_override = _emit(Color("c6d8f2"),1.45)
		for side: float in [-1,1]:
			var beam := _cyl(self,Vector3(1.98*side,y,0),0.105,3.43,0.51,"wood")
			beam.rotation.x = PI/2
	for x: float in [-1.62,-0.79,0.73,1.61]:
		_block(self,Vector3(x,0.26,-1.478),Vector3(0.115,2.28,0.16),0.58,"wood")
		_block(self,Vector3(x,1.22,0),Vector3(0.15,0.20,3.46),0.54,"wood")
	_block(self,Vector3(0,1.36,0),Vector3(4.55,0.09,3.73),0.69,"wood")
	_block(self,Vector3(0,-0.804,0),Vector3(4.55,0.10,3.51),0.44,"wood")
	for y: float in [0.05,0.52]:
		_block(self,Vector3(-1.125,y,-1.43),Vector3(0.99,0.046,0.288),0.68,"wood")
	for i in 5:
		_block(self,Vector3(-0.957+i*0.042,0.184,-1.381),Vector3(0.037,0.213+0.019*sin(i*5.1),0.152),
				0.38+i*0.063,"canvas").rotation.z = -0.052
	Props.rest(self,"bottle",Vector3(-1.42,0.073,-1.402),0.54)
	Props.rest(self,"messkit",Vector3(-1.18,0.073,-1.382),0.0)
	Props.rest(self,"flask",Vector3(-0.87,0.543,-1.36),-0.37)
	Props.rest(self,"bowl",Vector3(-1.32,0.543,-1.403),0.0)
	# A noticeboard, pinned field sheets and a hanging strap.
	_block(self,Vector3(-0.287,0.56,-1.54),Vector3(0.665,0.535,0.035),0.42,"wood")
	for i in 3:
		var paper := Node3D.new()
		paper.position = Vector3(-0.459+i*0.165,0.613-0.066*i,-1.516+i*0.004)
		paper.rotation.z = [0.095,-0.052,0.176][i]
		add_child(paper)
		_block(paper,Vector3.ZERO,Vector3(0.207,0.286,0.001),0.70+0.06*i)
		_block(paper,Vector3(0,0.091,0.0008),Vector3(0.126,0.006,0.0004),0.18)
		for j in 14:
			_block(paper,Vector3(0,0.061-0.01*j,0.0008),Vector3(0.164-0.041*int(j%4==3),0.0023,0.0004),0.36)
		_cyl(paper,Vector3(0,0.127,0.003),0.0052,0.006,0.183).rotation.x = PI/2.0
	Props.rest(self,"stove",Vector3(1.06,-0.75,-1.14),0.27)
	_cyl(self,Vector3(1.08,0.563,-1.22),0.068,1.55,0.205)
	for h: float in [0,0.39,0.93]:
		_cyl(self,Vector3(1.08,h,-1.22),0.073,0.044,0.19)
	_coal = _light(Vector3(1.02,-0.41,-0.81),1.18,1.26,Color("ff8a38"))
	_block(self,Vector3(0.075,-0.33,-0.705),Vector3(0.637,0.083,0.38),0.5,"wood")


func _turned(parent: Node3D, radius_height: Array, mat: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(radius_height.size()-1):
		var a: Vector2 = radius_height[j]
		var b: Vector2 = radius_height[j+1]
		for i in 36:
			for pair: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(1,1),Vector2i(0,1),Vector2i(0,0)]:
				var u := TAU*(i+pair.x)/36.0
				var r := Vector3(cos(u),0,sin(u))
				var v := a if pair.y==0 else b
				surface.set_normal(((b.y-a.y)*r+(a.x-b.x)*Vector3.UP).normalized())
				surface.add_vertex(r*v.x+Vector3.UP*v.y)
	var m := MeshInstance3D.new()
	m.mesh = surface.commit()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


func _oil_lamp() -> void:
	var lamp := Node3D.new()
	lamp.position = LAMP
	add_child(lamp)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("785c36")
	metal.metallic = 0.63
	metal.roughness = 0.42
	_turned(lamp,[Vector2(0.068,0),Vector2(0.069,0.009),Vector2(0.059,0.014),Vector2(0.055,0.024),
			Vector2(0.067,0.039),Vector2(0.070,0.058),Vector2(0.065,0.066),Vector2(0.040,0.080),
			Vector2(0.033,0.084),Vector2(0.028,0.093),Vector2(0.035,0.101),Vector2(0.035,0.116),
			Vector2(0.008,0.120)],metal)
	for v: Vector2 in [Vector2(0.068,0.008),Vector2(0.064,0.033),Vector2(0.070,0.059),Vector2(0.033,0.093),
			Vector2(0.035,0.102),Vector2(0.035,0.116),Vector2(0.022,0.314)]:
		_ring(lamp,Vector3.UP*v.y,v.x,0.0016,0.27).material_override = metal
	for i in 26:
		var a := TAU*i/26
		_block(lamp,Vector3(sin(a)*0.0349,0.109,0.0349*cos(a)),Vector3(0.004,0.009,0.0014),0.069).rotation.y = a
	for side: float in [-1,1]:
		var x := 0.024*side
		_cyl(lamp,Vector3(x,0.101,0.026),0.0023,0.043,0.18).rotation.x = PI/2.0
		_cyl(lamp,Vector3(x,0.101,0.047),0.0084,0.003,0.35).rotation.x = PI/2.0
	_block(lamp,Vector3(0,0.124,0),Vector3(0.016,0.012,0.005),0.113)
	_turned(lamp,[Vector2(0.032,0.112),Vector2(0.040,0.129),Vector2(0.046,0.153),Vector2(0.045,0.173),
			Vector2(0.036,0.192),Vector2(0.025,0.212),Vector2(0.023,0.235),Vector2(0.021,0.303),
			Vector2(0.022,0.315)],_shader(CHIMNEY))
	lamp.add_child(flame)
	flame.position = Vector3.UP*0.127
	_turned(flame,[Vector2(0.005,0),Vector2(0.011,0.008),Vector2(0.009,0.023),
			Vector2(0.004,0.038),Vector2(0.0002,0.052)],_emit(Color("ffcf67"),6.1))
	_turned(flame,[Vector2(0.008,0.001),Vector2(0.012,0.010),Vector2(0.004,0.032)],
			_emit(Color("fff7db"),8.2))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*0.53
	glow = _shader(HALO)
	glow.render_priority = 3
	var haze := _mesh(lamp,quad,Vector3.UP*0.154,1.0)
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.material_override = glow
	key = _light(LAMP+Vector3(0.072,0.21,0.045),1.12,2.04,Color("ffcb87"))
	key.shadow_enabled = GameState.graphics_quality() > 0
	key.shadow_bias = 0.022
	key.shadow_normal_bias = 0.4
	key.shadow_blur = 1.26
	key.light_size = .043 if key.shadow_enabled else 0.
	_light(LAMP+Vector3(-0.15,0.42,-0.05),0.37,1.75,Color("ffc892"))


func _ambient_patches() -> void:
	Props.contact(self,"LampFoot",LAMP,Vector2(0.172,0.165))
	Props.contact(self,"CupFoot",cup.position,Vector2(0.119,0.120))
	Props.contact(self,"Book",Vector3(0.53,0,-0.177),Vector2(0.222,0.258),-0.24)


func _vapour() -> void:
	# A few translucent wisps, visible only against the dark coat.
	var mat := _shader("""
shader_type spatial;
render_mode blend_mix,unshaded,cull_disabled,depth_draw_never;
void fragment(){
	float x = UV.x - 0.5 + 0.09*sin(UV.y*7.1);
	ALPHA = 0.052*pow(max(0.,sin(3.14159*UV.y)),2.)*exp(-58.*x*x);
	ALBEDO = vec3(0.87,0.78,0.63);
}""")
	for i in 5:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(0.071,0.124)
		var wisp := _mesh(cup,sheet,Vector3.ZERO,1.0)
		wisp.material_override = mat
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		steam.append(wisp)


func animate_room(t: float, still: bool) -> void:
	var u := 0.0 if still else t
	_grade.set_shader_parameter("grain_clock",floorf(u*15.0))
	var flicker := 0.046*sin(9.1*u)+0.037*sin(16.2*u)+0.024*sin(26.5*u)
	flame.scale = Vector3(1.0-flicker,1.0+1.84*flicker,1.0-flicker)
	flame.rotation.z = 0.081*sin(u*6.55)+0.034*sin(u*14.33)
	key.light_energy = 1.12+0.94*flicker
	glow.set_shader_parameter("power",1.2+flicker)
	_coal.light_energy = 1.18 + sin(3.62*u)*0.073
	for i in steam.size():
		var f := fposmod(u*0.57+i*0.2,1.0)
		steam[i].position = Vector3(0.016*sin(5*f+2*i),0.127+0.113*f,-0.014+0.006*i)
		steam[i].scale = Vector3(0.63+0.96*f,0.78+0.5*f,1)
		steam[i].transparency = 1.0-sin(PI*f)
