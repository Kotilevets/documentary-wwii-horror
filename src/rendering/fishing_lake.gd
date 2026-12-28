extends "res://src/rendering/ferry_world.gd"
## The same river, before the war. Keep the opposite shoreline in register
## with the crossing, but sit in the old fishing spot just beside the willow.
const Father := preload("res://src/rendering/fishing_father.gd")
const Tackle := preload("res://src/rendering/fishing_tackle.gd")
const OFFSET := Vector3(-5.45,0,0)
const GRADE := """
shader_type canvas_item;
uniform float clock;
uniform float cold;
uniform float interest;
void fragment() {
	vec3 src=texture(TEXTURE, UV).rgb;
	float y=dot(src,vec3(.26,.62,.12));
	vec2 q=(UV-vec2(.51,.48))*vec2(1.18,1.);
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+clock,vec2(.06711056,.00583715))))-.5;
	float v=clamp((y-.45)*1.18+.45-.35*dot(q,q)*y+.022*grain,0.,1.);
	vec3 summer=mix(vec3(.038,.024,.014),vec3(1.,.972,.86),v);
	summer+=sin(3.141593*v)*vec3(.065,.016,-.049);
	// Let the river, straw, skin and reeds keep some colour in the sun.
	summer+=.68*(src-vec3(y));
	vec3 grey=mix(vec3(.02,.02,.025),vec3(.80,.815,.83),v);
	float accent=smoothstep(.043,.145,min(src.b-src.r,src.g-src.r));
	vec3 teal=vec3(.38*v,.97*v,1.03*v);
	COLOR=vec4(mix(mix(summer,teal,interest*accent),grey,cold),1.);
}"""
var father := Father.new()
var gear := Tackle.new()
var _pads: Array[Node3D] = []
var _moving: Array[Node3D] = []
var _pollen: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()


func build(screen: SubViewportContainer, still: bool, quality: int) -> void:
	_rng.seed = 1851
	_still = still
	_grade = _shader(GRADE)
	_grade.set_shader_parameter("interest",1.0 if GameState.flag("strong_items") else .88)
	screen.material = _grade
	camera.near = .021
	camera.far = 175.
	add_child(camera)
	camera.current = true
	_light(quality)
	for child in get_children():
		if child is WorldEnvironment:
			var env: Environment = child.environment
			env.fog_density = .009
			env.fog_height_density = .0016
			env.ambient_light_energy = .59
			env.tonemap_exposure = .88
			env.fog_light_energy = .81
		if child is DirectionalLight3D:
			child.look_at(Vector3(.38,-.59,.91))
			child.light_energy = 2.28
			# Keep the boat and the brim of the cap in the first cascade.
			child.directional_shadow_split_1 = .089
			child.shadow_normal_bias = .52
			child.directional_shadow_blend_splits = quality>0
			child.light_angular_distance = .55 if quality>0 else 0.
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(.1,1.74,-.65)
	bounce.omni_range = 4.35
	bounce.light_energy = .72
	bounce.light_color = Color("ffdfb8")
	add_child(bounce)
	for n: Node3D in [shore,water,bridge,boat,father,gear]:
		add_child(n)
	shore.position = OFFSET
	bridge.position = OFFSET
	shore.build(still,quality)
	water.build(still,quality)
	_whole_bridge()
	boat.build(quality)
	for oar in ["Port","Starboard"]:
		boat.get_node(oar).hide()
	father.build(quality)
	gear.build(quality)
	_pads_and_flowers(quality)
	_basket()
	if quality>0:
		_swarm()
	if quality>0 and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()!="gl_compatibility":
		_reflection(quality)


func _whole_bridge() -> void:
	var m := Boat.Timber.new()
	for i in 134:
		var z := 2.83-.237*i
		var y := .654+.49*sin(i*PI/133.)
		m.beam(Vector3(-6.8,y,z),Vector3(-3.2,y,z),.23,.091,_rng.randf_range(.155,.31))
	for s: float in [-1,1]:
		var last := Vector3.ZERO
		for j in 15:
			var p := Vector3(-5+1.56*s,.654+.49*sin(j*PI/14.),2.83-2.25*j)
			m.beam(Vector3(p.x,-.34,p.z),p+Vector3.UP*.892,.143,.146,.16)
			if j>0:
				for h: float in [-.15,.46,.824]:
					m.beam(last+Vector3.UP*h,p+Vector3.UP*h,.105,.125,.25)
				m.beam(last-Vector3.UP*.18,p-Vector3.UP*.84,.104,.109,.13)
			last = p
	m.mount(bridge,"BeforeTheWar")


func _pads_and_flowers(quality: int) -> void:
	var patch := SurfaceTool.new()
	patch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 27:
		var a := .106+j*(TAU-.22)/27.
		var b := .106+(j+1)*(TAU-.22)/27.
		var p := Vector3(cos(a),.032+.043*sin(a*3.),sin(a))
		var q := Vector3(cos(b),.032+.043*sin(b*3.),sin(b))
		for v: Vector3 in [Vector3.ZERO,p,q]:
			patch.set_normal(Vector3.UP)
			patch.add_vertex(v)
	var disk := patch.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("3b3923")
	mat.roughness = .34
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in (64 if quality>0 else 36):
		var centre: Vector3 = [Vector3(1.43,0,-4.38),Vector3(-.59,0,-4.82),Vector3(1.51,0,-1.87),
				Vector3(-1.34,0,-2.67),Vector3(3.51,0,-6.2),Vector3(-3.76,0,-6.1)][i%6]
		var p := centre+Vector3(_rng.randf_range(-.51,.51),0,_rng.randf_range(-.57,.57))
		if p.distance_to(Vector3(.46,0,-3.95))<.55:
			continue
		var pad := Node3D.new()
		add_child(pad)
		pad.position = p
		pad.rotation.y = _rng.randf_range(0,TAU)
		_pads.append(pad)
		var leaf := _mesh(pad,disk,Vector3.ZERO,Color.WHITE)
		leaf.material_override = mat
		leaf.scale = Vector3.ONE*_rng.randf_range(.062,.162)
		if i in [0,1,2,9,12,16,19]:
			_flower(pad)
	# Wing pairs on a fine body, skimming the pads.
	for i in 3:
		var fly := Node3D.new()
		add_child(fly)
		_moving.append(fly)
		_rod(fly,Vector3(0,0,-.037),Vector3(0,0,.047),.004,Color("483c28"),.0016)
		for side: float in [-1,1]:
			for z: float in [-.013,.01]:
				_rod(fly,Vector3(0,0,z),Vector3(side*.041,.009,z+.008),.003,Color("dccdb0"),.001)


func _flower(pad: Node3D) -> void:
	var petal := SphereMesh.new()
	petal.height = .028
	petal.radius = .015
	petal.radial_segments = 8
	petal.rings = 4
	for layer in 2:
		for i in 9:
			var a := i*TAU/9.+layer*.34
			var v := Vector3(sin(a),0,cos(a))
			var at := v*(.032-layer*.014)+Vector3.UP*(.016+.013*layer)
			var m := _mesh(pad,petal,at,Color("f5eee0"))
			m.rotation = Vector3(-.39-.49*layer,a,0)
			m.scale = Vector3(.76,.30,2.13-layer*.55)
	_rod(pad,Vector3.UP*.025,Vector3.UP*.041,.011,Color("dca549"))


func _basket() -> void:
	var base := Vector3(-.69,Shore.height_at(-.69-OFFSET.x,1.08),1.08)
	var m := Boat.Timber.new()
	for i in 18:
		var y := i*.012
		var radius := .127+.052*sin(i*.149)
		m.cord(base+Vector3.UP*y,Vector2(radius,radius*.81),.007,.225+.044*(i%3),0.,29)
	for i in 20:
		var dx := Vector3(cos(i*TAU/20.),0,.81*sin(i*TAU/20.))
		m.rod(base+dx*.13,base+dx*.186+Vector3.UP*.107,.006,.145)
		m.rod(base+dx*.186+Vector3.UP*.107,base+dx*.16+Vector3.UP*.222,.006,.145)
	m.mount(self,"WillowCreel")
	Props.rest(self,"flask",base+Vector3(-.23,.04,.23),-.44)
	Props.rest(self,"bottle",base+Vector3(.23,-.035,-.09),.15)


func _swarm() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*.006
	batch.mesh = quad
	batch.instance_count = 143
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(
				_rng.randf_range(-5,5),_rng.randf_range(.42,3.3),_rng.randf_range(-4.3,1.58))))
	_pollen = MultiMeshInstance3D.new()
	_pollen.multimesh = batch
	_pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pollen.material_override = _shader("""
shader_type spatial;
render_mode blend_add,unshaded,depth_draw_never,cull_disabled;
uniform float clock;
void vertex(){
	vec3 v=MODEL_MATRIX[3].xyz;
	v+=vec3(.23*sin(clock*.68+v.y*13.),.19*cos(clock*1.15+v.x),.13*sin(clock+v.z));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(v,1.));
}
void fragment(){
	ALBEDO=vec3(1.,.87,.52);
	ALPHA=.55*max(0.,1.-2.*length(UV-.5));
}""")
	add_child(_pollen)


func summer(t: float, cold: float) -> void:
	sample(t,Vector3(4.92,0,-1.52),PI*.52,0.,0.,0.)
	_grade.set_shader_parameter("cold",cold)
	var u := 0. if _still else t
	if _pollen:
		(_pollen.material_override as ShaderMaterial).set_shader_parameter("clock",u)
	for pad in _pads:
		var p := Vector2(pad.position.x,pad.position.z)
		pad.position.y = .012+.008*sin(p.dot(Vector2(1.37,2.25))-u*1.52)+.005*sin(p.dot(Vector2(2.94,-2.36))-u*2.85)
	for i in _moving.size():
		var v := _moving[i]
		var a := u*(1.21+i*.1)+2.1*i
		v.position = Vector3(1.27+.39*cos(a),.12+.05*sin(a*3.),-4.4+sin(a)*.34)
		v.rotation = Vector3(.13*sin(a*9.),-a,.22*sin(a*6.))
