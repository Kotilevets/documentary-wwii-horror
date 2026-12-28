extends Node3D
## Bottom-centre origin in metres. The server, both wrists and the child's
## spoon all use this one dish, whether or not the Dust mesh is installed.
const Hand := preload("res://src/player/hand_rig.gd")
const Props := preload("res://src/rendering/study_props.gd")
const LIP := .065
const FOOD := .054
const BUTTER := Vector2(-.014,-.009)
const ENAMEL := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p = VERTEX;}
void fragment(){
	float tooth = sin(2351.*p.x+314.*p.z)*sin(1950.*p.y+1082.*p.x);
	float rim = smoothstep(.0547,.0553,p.y);
	float stripe = 1.-smoothstep(.0016,.0023,abs(p.y-.046));
	float nick = length((p-vec3(-.021,.056,.1))*vec3(.65,1.,1.));
	nick = min(nick,length(p-vec3(.071,.062,-.073)));
	nick = min(nick,length(p-vec3(.058,.044,.072))*1.57);
	float steel = 1.-smoothstep(.0031,.0037,nick+.00044*tooth);
	float scuff = (1.-smoothstep(.004,.005,nick+.00047*tooth))*(1.-steel);
	float fade = .84+.16*smoothstep(.01,.054,p.y);
	vec3 ivory = vec3(.615,.58,.475)*fade;
	vec3 band = mix(vec3(.018,.072,.07),vec3(.035,.15,.147),rim);
	vec3 paint = mix(ivory,band,max(stripe,rim));
	ALBEDO = mix(paint,vec3(.034,.03,.027),steel)+.1*scuff+.008*tooth;
	METALLIC = .048+.68*steel;
	ROUGHNESS = .38-.11*rim+.27*steel+.04*tooth;
	EMISSION = ALBEDO*.11;
}"""
const STEAM := """
shader_type spatial;
render_mode blend_mix,unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform float clock;
uniform float warmth;
varying float age;
varying float seed;
void vertex(){
	seed = INSTANCE_CUSTOM.x;
	age = fract(seed+clock*(.56+INSTANCE_CUSTOM.y*.21));
	vec3 p = MODEL_MATRIX[3].xyz;
	p.x += sin(seed*17.+age*4.)*.014*age+age*age*.045;
	p.y += age*.195;
	p.z += cos(7.*seed+age*5.)*.015*age;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(p,1.));
	VERTEX.xy *= vec2(.43+1.25*age,.57+.5*age);
}
void fragment(){
	float phase = seed*41.+clock*1.17;
	float x = UV.x-.5+.089*sin(8.*UV.y+phase)+.035*cos(13.*UV.y-1.35*phase);
	float w = .128+.065*cos(8.*UV.y-.96*phase);
	float edge = sin(3.141593*UV.y)*smoothstep(0.,.16,min(UV.x,1.-UV.x));
	ALPHA = warmth*.105*sin(3.141593*age)*edge*edge*exp(-.5*x*x/(w*w));
	ALBEDO = vec3(.97,.94,.88);
}"""
var _left := Hand.new()
var _right := Hand.new()
var _arms := Node3D.new()
var _vapour := MultiMeshInstance3D.new()
var _mist := ShaderMaterial.new()
var _previous := -1.
var _last_load := -1.


func _ready() -> void:
	var enamel := ShaderMaterial.new()
	enamel.shader = Shader.new()
	enamel.shader.code = ENAMEL
	var shell := Props.load_mesh("bowl")
	if shell==null:
		shell = _fallback()
	_part(shell,enamel,"Enamel")
	_food()
	_steam()
	var mirror := Node3D.new()
	add_child(_arms)
	_arms.add_child(mirror)
	mirror.scale.x = -1.
	_right.mount(_arms)
	_left.mount(mirror,_right)
	_arms.hide()


func _part(mesh: Mesh, material: Material, title: String) -> void:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.material_override = material
	add_child(item)


func _join(s: SurfaceTool, i: int, width: int) -> void:
	for index in [i-width-1,i-width,i,i,i-1,i-width-1]:
		s.add_index(index)


func _fallback() -> ArrayMesh:
	var path := [Vector2(0.,.003),Vector2(.046,0.),Vector2(.05,.006),Vector2(.063,.012),
			Vector2(.082,.029),Vector2(.101,.055),Vector2(.105,.06),Vector2(.103,.064),
			Vector2(.101,LIP),Vector2(.096,.063),Vector2(.096,.058),Vector2(.076,.028),
			Vector2(.044,.008),Vector2(0.,.008)]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in path.size():
		var p: Vector2 = path[path.size()-j-1]
		for i in 73:
			var a := TAU*i/72.
			s.add_vertex(Vector3(cos(a)*p.x,p.y,sin(a)*p.x))
			if i and j:
				_join(s,j*73+i,73)
	s.generate_normals()
	return s.commit()


func _oats(p: Vector2) -> float:
	var base := FOOD-.003*pow(p.length()/.092,3.)
	var d := (p-BUTTER)*Vector2(.74,1.)
	var pool := 1.-smoothstep(.011,.021,d.length()+.002*sin(p.x*352.)+.0014*sin(p.y*410.))
	return base+.001*sin(119.*p.x)*cos(213.*p.y)-.0017*pool


func _food() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5441
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Porridge dips around the melted pat. A continuous surface underneath
	# the flakes also closes their silhouette at grazing angles.
	for j in 36:
		for i in 81:
			var a := TAU*i/80.
			var p := Vector2(cos(a),sin(a))*(j/35.*.093)
			var h := _oats(p)
			var v := .344-.108*pow(j/35.,3.)
			s.set_color(Color(v,v*.85,v*.61))
			s.add_vertex(Vector3(p.x,h,p.y))
			if i and j:
				_join(s,j*81+i,81)
	s.generate_normals()
	var cream := ShaderMaterial.new()
	cream.shader = Shader.new()
	cream.shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec2 position;
void vertex(){position=VERTEX.xz;}
float noise(vec2 p){
	vec3 v=fract(p.xyx*.1217);
	v+=dot(v,v.yzx+22.13);
	return fract((v.x+v.y)*v.z);
}
void fragment(){
	// Smaller flecks between the grains and the dark ring of contact
	// against the enamel.
	vec2 cell = position*vec2(311.,432.);
	vec2 offset = floor(cell);
	float tint = noise(offset);
	float inward = length(fract(cell)-vec2(.32,.5)+.27*vec2(tint,noise(offset+4.)));
	float flake = smoothstep(.15,.45,inward);
	float dark = smoothstep(.073,.094,length(position))*.51;
	ALBEDO = COLOR.rgb*(.83+.18*noise(floor(cell*3.))+.45*flake*tint-dark);
	ROUGHNESS = mix(.39,.68,tint);
}"""
	_part(s.commit(),cream,"Porridge")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .52
	var oats := MultiMesh.new()
	oats.transform_format = MultiMesh.TRANSFORM_3D
	oats.use_colors = true
	var kernel := SphereMesh.new()
	kernel.radius = 1.
	kernel.height = 2.
	kernel.radial_segments = 6
	kernel.rings = 3
	oats.mesh = kernel
	oats.instance_count = 1128 if GameState.graphics_quality()>0 else 504
	for i in oats.instance_count:
		var p := Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*.089
		var pool := smoothstep(.012,.024,((p-BUTTER)*Vector2(.74,1.)).length())
		var size := Vector3(.0021,.00165,.00365)*rng.randf_range(.72,1.24)
		var turn := Basis(Vector3.UP,rng.randf()*PI)*Basis(Vector3.RIGHT,rng.randf_range(-.34,.34))
		var h := _oats(p)+rng.randf_range(-.001,.001)-.002*(1.-pool)
		oats.set_instance_transform(i,Transform3D(turn.scaled_local(size),Vector3(p.x,h,p.y)))
		var v := rng.randf_range(.29,.68)
		oats.set_instance_color(i,Color(v,v*.83,v*.57))
	var grains := MultiMeshInstance3D.new()
	grains.multimesh = oats
	grains.material_override = mat
	grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grains)
	_butter()


func _butter() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := [Vector2(0,.0044),Vector2(.0085,.0041),Vector2(.0105,.0034),Vector2(.012,.001),
			Vector2(.013,.0004),Vector2(.019,.0001),Vector2(.024,-.0012),Vector2(.025,-.004)]
	for j in path.size():
		for i in 57:
			var a := TAU*i/56.
			var v := Vector2.from_angle(a)
			if j>=4:
				v *= 1.+.106*sin(5.*a)+.12*cos(3.*a)
			else:
				v /= pow(pow(v.x,4.)+pow(v.y,4.),.25)
			var d: Vector2 = BUTTER+(v*Vector2(1.,.72)).rotated(-.36)*path[j].x
			var h: float = FOOD+path[j].y
			s.add_vertex(Vector3(d.x,h,d.y))
			if i and j:
				_join(s,j*57+i,57)
	s.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(.975,.867,.563)
	mat.roughness = .24
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(s.commit(),mat,"Butter")

func _steam() -> void:
	_mist.shader = Shader.new()
	_mist.shader.code = STEAM
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(.09,.139)
	batch.mesh = quad
	batch.instance_count = 9
	for i in batch.instance_count:
		var d := Vector2.from_angle(i*2.4)*(.018+.005*i)
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(d.x,.079,d.y)))
		batch.set_instance_custom_data(i,Color(i/9.,.5+.5*sin(i*7.),0.))
	_vapour.multimesh = batch
	_vapour.material_override = _mist
	_vapour.custom_aabb = AABB(Vector3(-.18,0,-.18),Vector3(.36,.42,.36))
	_vapour.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_vapour)


# Follow the flare of the bowl with the fingers, thumb above the lip.
# Aim each link toward its contact point while retaining its bone length.
func _pose(hand: Hand, grip: float, share: float) -> void:
	var wrist := hand.wrist
	var release := 1.-grip
	var spread := Vector3(.093,-.117,.335)*release
	spread.y += .087*sin(PI*release)
	wrist.position = Vector3(.112,.031,.082)+spread
	wrist.basis = Basis(Vector3.UP,.11+.13*release)*Basis(Vector3.BACK,-2.11+.33*release)
	for digit in 5:
		var last: Vector3 = wrist.transform*(Hand.BASE[digit]*.001)
		var parent := wrist.basis
		for j in 3:
			var goal: Vector3
			var up: Vector3
			if digit==4:
				goal = [Vector3(.093,.069,.064),Vector3(.073,.073,.074),Vector3(.054,.069,.081)][j]
				goal += Vector3(0.,.019,-.044)*release
				up = Vector3(.34,1.,.42)
			else:
				var r: float = [.105,.095,.084,.074][digit]
				var h: float = [.049,.034,.021,.013][digit]
				var a := -.19-j*.227+digit*.026
				goal = Vector3(r*cos(a),h,r*sin(a))
				goal.x += (.011+j*.007)*release
				up = Vector3(cos(a),-.52,sin(a))
			var direction := last.direction_to(goal+spread)
			var aim := Basis.looking_at(direction,up)
			wrist.set_bone_pose_rotation(1+digit*3+j,(parent.inverse()*aim).get_rotation_quaternion())
			parent = aim
			last += direction*Hand.LENGTH[digit][j]*.001
	hand.aim_sleeve(wrist.position+Vector3(.13,-.063,.355))
	var bowl := wrist.transform.affine_inverse()
	hand.touch_oval(bowl*Vector3.UP*.081,Vector3(.106,.082,.106),grip*(.32+.68*share),bowl.basis)


func sample(at: Transform3D, grip: float, warmth: float, clock: float, still: bool, share := 1.) -> void:
	global_transform = at
	_arms.visible = grip>0.
	if _arms.visible and (grip!=_previous or share!=_last_load):
		_pose(_left,grip,share)
		_pose(_right,grip,share)
	_last_load = share
	_previous = grip
	_vapour.visible = not still and warmth>0.
	if _vapour.visible:
		_mist.set_shader_parameter("warmth",clampf(warmth,0.,1.))
		_mist.set_shader_parameter("clock",clock)
