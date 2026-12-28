extends "res://src/rendering/dugout_room.gd"
## Dawn in the same shelter. The cup has gone cold. The mantle lies over
## Kolya's knees between his eye and the near edge of the table.
const DAWN := """
shader_type canvas_item;
uniform float grain_clock;
uniform float heat;
void fragment(){
	vec3 src=texture(TEXTURE,UV).rgb;
	vec2 d=(UV-vec2(.493,.48))*vec2(1.23,1.);
	float y=dot(src,vec3(.29,.59,.12));
	float n=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+grain_clock,vec2(.06711056,.00583715))))-.5;
	float l=clamp((y-.34)*1.13+.34-.68*dot(d,d)*y+.022*n,0.,1.);
	vec3 cool=vec3(.016,.019,.024)+vec3(.80,.88,.97)*l;
	vec3 warm=vec3(.026,.022,.015)+vec3(.98,.95,.87)*l+sin(l*3.14159)*vec3(.066,.004,-.067);
	COLOR=vec4(mix(cool,warm,heat)+.24*(src-vec3(y)),1.);
}"""
const WOOL := """
shader_type spatial;
render_mode cull_disabled;
uniform float tone;
float fibre(vec2 p) {return fract(52.982*fract(dot(floor(p),vec2(.06711056,.00583715))));}
void fragment(){
	vec2 p=UV*1430.;
	float grain=fibre(p)+fibre(p*.39)*.57;
	float cord=sin(3.14159*(p.x+p.y*.792));
	float fine=1.-smoothstep(.46,1.45,fwidth(p.x)+fwidth(p.y));
	float rough=.78+.33*grain+.064*cord;
	ALBEDO=vec3(.125,.119,.101)*tone*mix(1.,rough,.24+.76*fine);
	ROUGHNESS=.93;
}"""
const MOTES := """
shader_type spatial;
render_mode blend_add,cull_disabled,depth_draw_never,unshaded;
uniform float drift;
void vertex(){
	float k=INSTANCE_CUSTOM.r;
	VERTEX.x+=.062*sin(1.7*k+.56*drift);
	VERTEX.y+=.083*sin(2.1*k+.73*drift);
}
void fragment(){
	ALBEDO=vec3(.97,.89,.76);
	ALPHA=.41*(1.-smoothstep(.04,.47,length(UV-vec2(.5))));
}"""
var coat := Node3D.new()
var morning: OmniLight3D
var dust: ShaderMaterial


func build(screen: SubViewportContainer) -> void:
	super.build(screen)
	_grade = _shader(DAWN)
	screen.material = _grade
	for wisp in steam:
		wisp.hide()
	if GameState.graphics_quality()>0:
		for child in get_children():
			if child is WorldEnvironment:
				var env: Environment = child.environment
				env.ssao_enabled = true
				env.ssao_radius = .14
				env.ssao_intensity = 2.6
				env.ssao_light_affect = .86
				env.ssao_detail = .82
	morning = _light(Vector3(.77,.84,-.47),1.36,2.45,Color("d2e3ff"))
	morning.shadow_enabled = GameState.graphics_quality()>0
	morning.shadow_bias = .022
	morning.shadow_normal_bias = .27
	morning.shadow_blur = 1.87
	morning.light_size = .105 if morning.shadow_enabled else 0.
	_light(Vector3(-.27,.56,.96),.32,1.12,Color("eadfd9"))
	add_child(coat)
	_fabric(false)
	_fabric(true)
	for v: float in [.056,.191,.326]:
		_button(v)
	for i in 57:
		var v := .008+i*.0067
		_stick(coat,_fold(.971,v,true)+Vector3.UP*.0008,
				_fold(.971,v+.0037,true)+Vector3.UP*.0008,.00064,.59)
	if GameState.graphics_quality()>0:
		_sunlight()


func _fold(u: float, v: float, flap: bool) -> Vector3:
	var x := -.51+u*(.593-.406*v) if flap else -.52+1.04*u
	var y := .071+.152*v+.021*sin(x*19.+v*6.)+.009*cos(x*54.-v*17.)
	y += .027*cos(v*15.+x*4.)+.011*sin((x+v)*38.)-.12*x*x
	if flap:
		y += .014+.036*exp(-absf(x+.071+.22*v)*21.)-.016*smoothstep(.977,1.,u)
	return Vector3(x,y,.546+v)


func _fabric(flap: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 79 if flap else 99
	for i in 42:
		for j in cols:
			var p := _fold(float(j)/(cols-1),.01*i,flap)
			st.set_uv(Vector2(p.x,p.z))
			st.add_vertex(p)
			if j>0 and i>0:
				var a := i*cols+j
				for index: int in [a-cols-1,a-cols,a,a-cols-1,a,a-1]:
					st.add_index(index)
	st.generate_normals()
	var cloth := _mesh(coat,st.commit(),Vector3.ZERO,1.)
	cloth.material_override = _shader(WOOL)
	cloth.material_override.set_shader_parameter("tone",1.13 if flap else .74)


func _button(v: float) -> void:
	var plate := Node3D.new()
	coat.add_child(plate)
	var p := _fold(.883,v,true)
	var a := (_fold(.901,v,true)-p).normalized()
	var b := (_fold(.883,v+.008,true)-p).normalized()
	plate.transform = Transform3D(Basis(a,b.cross(a),b).orthonormalized(),p+Vector3.UP*.0026)
	_cyl(plate,Vector3.ZERO,.014,.004,.20)
	_cyl(plate,Vector3.UP*.0025,.013,.0015,.46,"china")
	_ring(plate,Vector3.UP*.0036,.012,.0012,.57)
	_ring(plate,Vector3.UP*.0036,.0099,.00039,.27)
	var last := Vector3(0,.0041,-.0084)
	for i in range(1,11):
		var angle := PI*.2*i
		var radius := .0084 if i%2==0 else .0039
		var tip := Vector3(sin(angle)*radius,.0041,-cos(angle)*radius)
		_stick(plate,last,tip,.00084,.69)
		last = tip


func _sunlight() -> void:
	var swarm := MultiMeshInstance3D.new()
	var particles := MultiMesh.new()
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE*.0042
	particles.transform_format = MultiMesh.TRANSFORM_3D
	particles.use_custom_data = true
	particles.mesh = mote
	particles.instance_count = 132
	for i in particles.instance_count:
		var z := _rng.randf_range(-1.17,.31)
		var p := Vector3(.49-.54*z+_rng.randf_range(-.58,.55),.41-z*.33+_rng.randf_range(-.35,.32),z)
		particles.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		particles.set_instance_custom_data(i,Color(_rng.randf_range(0,26),0,0))
	swarm.multimesh = particles
	dust = _shader(MOTES)
	swarm.material_override = dust
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(swarm)


func sample(t: float, rise: float, heat: float, still: bool) -> void:
	animate_room(t,still)
	var u := 0. if still else t
	_grade.set_shader_parameter("heat",heat)
	key.light_energy *= .70
	morning.light_energy = 1.65-.39*heat
	if dust:
		dust.set_shader_parameter("drift",u)
	coat.position.y = .004*sin(u*2.12)-rise*.27
	coat.rotation.z = .007*sin(1.9*u)+rise*.17
	coat.visible = rise<.98
