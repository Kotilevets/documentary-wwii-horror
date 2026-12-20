extends Node3D
## A second 3D world only while the river is visible. No lights, time or
## physics from the garrison are shared with the memory.
const Shore := preload("res://src/rendering/ferry_shore.gd")
const Boat := preload("res://src/rendering/ferry_boat.gd")
const Bridge := preload("res://src/rendering/ferry_bridge.gd")
const Water := preload("res://src/rendering/ferry_water.gd")
const Props := preload("res://src/rendering/study_props.gd")
const BOX := Vector3(12.3,0.68,-32.2)
const HAZE := """
shader_type sky;
void sky() {
	vec3 v = EYEDIR;
	float d = max(dot(normalize(vec3(-0.38,0.195,-1.)),v),0.);
	float e = clamp(1.-v.y,0.,1.);
	vec3 sky_col = mix(vec3(.125,.155,.19),vec3(.64,.64,.605),pow(e,3.));
	sky_col += vec3(.8,.67,.46)*(pow(d,20.)*.45+pow(d,400.)*.56+smoothstep(.99963,.99976,d)*1.3);
	COLOR = sky_col;
}"""
const FILM := """
shader_type canvas_item;
uniform float clock;
uniform float interest;
void fragment() {
	vec3 src = texture(TEXTURE,UV).rgb;
	float grey = dot(src,vec3(.26,.62,.12));
	float grain = fract(52.982*fract(dot(floor(FRAGCOORD.xy) + clock,vec2(.06711056,.00583715))))-.5;
	vec2 d=(UV-vec2(.5,.47))*vec2(1.17,1.);
	float v=clamp((grey-.42)*1.20+.391-.44*dot(d,d)*grey+.028*grain,0.,1.);
	vec3 ink = mix(vec3(.02,.021,.023),vec3(1.,.969,.894),v);
	ink += sin(v*3.14159)*vec3(.059,.014,-.037);
	float trace = smoothstep(.04,.14,min(src.g-src.r,src.b-src.r));
	COLOR=vec4(mix(ink,vec3(v*.65,v*1.06,v*1.04),trace*interest),1.);
}"""
var camera := Camera3D.new()
var boat := Boat.new()
var shore := Shore.new()
var water := Water.new()
var bridge := Bridge.new()
var _glass: Camera3D
var _mirror: SubViewport
var _grade: ShaderMaterial
var _still := false
var _birds: Array[Node3D] = []
var _ribbons: Array[MeshInstance3D] = []
var _materials := {}


func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


func build(screen: SubViewportContainer, still: bool, quality: int) -> void:
	_still = still
	_grade = _shader(FILM)
	_grade.set_shader_parameter("interest",1.0 if GameState.flag("strong_items") else 0.65)
	screen.material = _grade
	camera.near = 0.04
	camera.far = 180
	add_child(camera)
	camera.current = true
	_light(quality)
	for element: Node3D in [shore,bridge,boat,water]:
		add_child(element)
	shore.build(still,quality)
	bridge.build(quality)
	boat.build(quality)
	water.build(still,quality)
	_fishing_box()
	_geese()
	_mist()
	if quality>0 and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()!="gl_compatibility":
		_reflection(quality)


func _light(quality: int) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _shader(HAZE)
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8d3df")
	env.ambient_light_energy = 0.61
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.93
	env.tonemap_white = 3.0
	env.fog_enabled = true
	env.fog_light_color = Color("c7c3b8")
	env.fog_light_energy = 0.72
	env.fog_sun_scatter = 0.18
	env.fog_density = 0.014
	env.fog_sky_affect = 0.24
	env.fog_height = 1.0
	env.fog_height_density = 0.009
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe2b7")
	sun.light_energy = 2.16
	sun.shadow_enabled = quality>0
	sun.shadow_bias = 0.027
	sun.shadow_normal_bias = 0.9
	sun.directional_shadow_max_distance = 44
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.9
	add_child(sun)
	sun.look_at(Vector3(0.38,-0.235,1.0))


func _reflection(quality: int) -> void:
	# Render the mirrored eye in the same world. Layer 2 (including the
	# water itself) is never sampled recursively. Fog obscures the horizon.
	_mirror = SubViewport.new()
	_mirror.size = Vector2i(960,540) if quality>=2 else Vector2i(640,360)
	_mirror.gui_disable_input = true
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_mirror)
	_glass = Camera3D.new()
	_glass.cull_mask = camera.cull_mask & ~2
	_glass.near = camera.near
	_glass.far = camera.far
	_mirror.add_child(_glass)
	_glass.current = true
	water.set_reflection(_mirror.get_texture())


func frame(eye: Vector3, target: Vector3, field: float, roll := 0.0) -> void:
	camera.position = eye
	camera.look_at(target,Vector3.UP)
	if roll!=0:
		camera.rotate_object_local(Vector3.BACK,roll)
	camera.fov = field
	camera.reset_physics_interpolation()
	if _glass:
		var mirror := Vector3(1,-1,1)
		_glass.position = eye*mirror
		_glass.look_at(target*mirror,-camera.basis.y*mirror)
		_glass.fov = field
		_glass.reset_physics_interpolation()


func sample(t: float, p: Vector3, yaw: float, speed: float, phase: float, effort: float) -> void:
	var u := 0.0 if _still else t
	boat.position = p+Vector3.UP*(0.014*sin(u*2.28)+0.009*sin(3.87*u))
	var heel := 0.017*sin(u*1.87)+0.009*sin(u*2.93)
	var pitch := 0.005*sin(1.92*u)
	if not _still:
		pitch += 0.010*effort*sin(phase*TAU)
	boat.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,heel)
	boat.sample(t,phase,effort,_still)
	shore.sample(t)
	water.sample(t,boat.transform,speed,phase,effort)
	_grade.set_shader_parameter("clock",floorf(u*17.0))
	for i in _birds.size():
		var v := _birds[i]
		var wing := sin(u*5.8+i*0.83)*0.47+0.18
		v.position = Vector3(fposmod(35+u*3.27,93.0)-43-1.54*i,6.5+0.63*sin(i*1.2+u*0.5),-35-1.05*i)
		for j in 2:
			(v.get_child(j) as Node3D).rotation.x = wing*(1-j*2)
	for i in _ribbons.size():
		_ribbons[i].position.x = -10.0 + sin(u*.065+i*2.8)*14


func _mesh(parent: Node3D, form: Mesh, p: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		if tint==Color("946e49") or (tint.r>tint.g and tint.r<.66):
			mat.albedo_texture = preload("res://assets/textures/procedural/road_albedo.png")
			mat.albedo_color = tint*2.5
			mat.albedo_color.a = 1.
		mat.roughness = 0.84
		_materials[tint] = mat
	var m := MeshInstance3D.new()
	m.mesh = form
	m.material_override = _materials[tint]
	m.position = p
	parent.add_child(m)
	return m


func _board(parent: Node3D, p: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var form := BoxMesh.new()
	form.size = size
	return _mesh(parent,form,p,tint)


func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, tint: Color, top := -1.0) -> void:
	var form := CylinderMesh.new()
	form.bottom_radius = r
	form.top_radius = r if top<0.0 else top
	form.height = a.distance_to(b)
	form.radial_segments = 10
	var m := _mesh(parent,form,(a+b)*0.5,tint)
	m.basis = Basis(Quaternion(Vector3.UP,a.direction_to(b)))


func _geese() -> void:
	for i in 6:
		var bird := Node3D.new()
		add_child(bird)
		_birds.append(bird)
		var dark := Color("302e2c")
		for side: int in [-1,1]:
			var wing := Node3D.new()
			bird.add_child(wing)
			_rod(wing,Vector3.ZERO,Vector3(-.035,.11,.35*side),.065,dark,.046)
			_rod(wing,Vector3(-.035,.11,.35*side),Vector3(-.26,.09,.67*side),.05,dark,.002)
		_rod(bird,Vector3(-.24,0,0),Vector3(.28,-.01,0),.06,dark,.02)


func _mist() -> void:
	var mat := _shader("""
shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never;
void fragment(){
	float v=clamp(1.-abs(UV.y*2.-1.+.23*sin(UV.x*26.)+.15*sin(UV.x*53.)),0.,1.);
	ALBEDO=vec3(.72,.71,.66);
	ALPHA=.14*smoothstep(2.0,12.0,-VERTEX.z)*v*v*(1.-pow(abs(UV.x*2.-1.),3.));
}""")
	for i in 6:
		var q := QuadMesh.new()
		q.size = Vector2(52+i*2,1.35+(i%3)*0.77)
		var layer := _mesh(self,q,Vector3(0,.6,-5-i*4.0),Color.WHITE)
		layer.material_override = mat
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.layers = 2
		_ribbons.append(layer)


func _fishing_box() -> void:
	# A child's recollection. The quill is the only painted object in the box.
	var root := Node3D.new()
	add_child(root)
	root.position = BOX
	root.position.y = Shore.height_at(BOX.x,BOX.z)
	root.rotation.y = -0.13
	var brass := Color("907141")
	var iron := Color("302e27")
	var dark := Color("4f3729")
	var light := Color("946e49")
	for i in 5:
		_board(root,Vector3(0,.037+i*.065,0),Vector3(.624,.064,.434),light.lerp(dark,(i%3)*.28))
	for x in [-.26,.26]:
		for side in [-1,1]:
			_board(root,Vector3(x,.17,.218*side),Vector3(.044,.33,.008),iron)
			for y in [.033,.285]:
				_rod(root,Vector3(x,y,.221),Vector3(x,y,.226),.006,brass)
		_board(root,Vector3(x,.332,0),Vector3(.044,.01,.439),iron)
	_board(root,Vector3(0,.307,.224),Vector3(.045,.06,.012),brass)
	_board(root,Vector3(0,.30,.231),Vector3(.009,.02,.003),iron)
	for i in 3:
		_board(root,Vector3(0,.335,(i-1)*.138),Vector3(.61,.018,.136),light.lerp(dark,.26+i*.13))
	# The long lid has fallen open behind the tackle.
	var lid := Node3D.new()
	root.add_child(lid)
	lid.position = Vector3(0,.333,-.213)
	lid.rotation.x = -0.29
	for i in 4:
		_board(lid,Vector3(0,.055+i*.105,0),Vector3(.619,.103,.023),light.lerp(dark,.1+(i%2)*.24))
	for x in [-.264,.264]:
		_board(lid,Vector3(x,.205,.024),Vector3(.043,.416,.035),dark)
		_board(lid,Vector3(x,.05,.045),Vector3(.026,.089,.008),brass)
	for x in [-.124,.058,.216]:
		_board(root,Vector3(x,.361,-.088),Vector3(.011,.044,.209),dark)
	_board(root,Vector3(0,.36,.017),Vector3(.605,.043,.012),dark)
	Props.rest(root,"spool",Vector3(-.202,.346,-.096),.5)
	Props.rest(root,"mug",Vector3(.146,.346,-.087),-.37)
	Props.rest(root,"bottle",Vector3(-.447,.006,-.05),-.5)
	_rod(root,Vector3(-.43,.011,.09),Vector3(-.67,2.41,-.25),.018,light,.005)
	_rod(root,Vector3(-.67,2.41,-.25),Vector3(-.71,3.57,-.4),.0054,dark,.001)
	_rod(root,Vector3(-.71,3.57,-.4),Vector3(-.5,.43,.106),.001,Color("b9a991"))
	var quill := Node3D.new()
	root.add_child(quill)
	quill.position = Vector3(0,.364,.105)
	quill.rotation.z = -PI*.5
	quill.rotation.y = .19
	var white := Color("f1e4c8")
	var enamel := Color("3caeaf")
	_rod(quill,Vector3(0,-.201,0),Vector3(0,.20,0),.006,white,.004)
	_rod(quill,Vector3(0,-.090,0),Vector3(0,-.031,0),.006,dark,.019)
	_rod(quill,Vector3(0,-.031,0),Vector3(0,.024,0),.019,white,.018)
	_rod(quill,Vector3(0,.024,0),Vector3(0,.096,0),.018,enamel,.005)
	for i in 7:
		var a := -.163 + i*.006
		_rod(quill,Vector3(0,a,0),Vector3(0,a+.0048,0),.0074,iron)
	_rod(quill,Vector3(0,.139,0),Vector3(0,.203,0),.005,enamel,.0044)
	for i in 6:
		var loop := TorusMesh.new()
		loop.inner_radius = .081+i*.002
		loop.outer_radius = loop.inner_radius+.002
		loop.rings = 48
		loop.ring_segments = 5
		var line := _mesh(root,loop,Vector3(-.051,.346+i*.001,-.087),Color("c4ad8f"))
		line.scale.z = .71
		line.rotation.y = .3*i
	var warm := OmniLight3D.new()
	root.add_child(warm)
	warm.position = Vector3(.27,1.24,.61)
	warm.light_color = Color("ffe0bb")
	warm.light_energy = .89
	warm.omni_range = 2.65
