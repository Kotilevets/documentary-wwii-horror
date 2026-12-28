extends Node3D
## Poses in the seed bed's local space. The left arm is mirrored; the
## right arm follows the tool, the enamel mug and finally the twig.
const Hand := preload("res://src/player/hand_rig.gd")
const Bed := preload("res://src/rendering/seed_bed.gd")
const Props := preload("res://src/rendering/study_props.gd")
const Tin := preload("res://src/rendering/tin_cup.gd")
const POUR := Vector3(.071,.247,-.012)
const RIM := Vector3(-.044,.082,0)
const ENAMEL := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p = VERTEX;}
void fragment(){
	float edge = smoothstep(.073,.075,p.y);
	float line = 1.-smoothstep(.0012,.0016,abs(p.y-.066));
	float nick = length((p-vec3(.034,.079,.034))*vec3(1.,.75,1.));
	float steel = 1.-smoothstep(.003,.004,nick+.0006*sin(1460.*p.y));
	vec3 glaze = mix(vec3(.55,.53,.45),vec3(.022,.115,.111),max(edge,line));
	ALBEDO = mix(glaze,vec3(.031,.029,.024),steel);
	METALLIC = .05+.68*steel;
	ROUGHNESS = .35+.03*cos(771.*p.y);
}"""
# Intersect the horizontal water plane with the inside wall as the cup tips.
const LEVEL := """
shader_type spatial;
render_mode cull_disabled;
uniform float slope;
uniform float air;
varying vec3 p;
void vertex(){
	VERTEX.y = .082-air-(.044+VERTEX.x)*slope;
	NORMAL = normalize(vec3(slope,1.,0.));
	p = VERTEX;
}
void fragment(){
	if (length(p.xz)>.041 || p.y<.006) discard;
	ALBEDO = vec3(.157,.24,.247);
	ROUGHNESS = .11;
}"""
# The outflow takes .06 of the action to fall. Its tail stays in the
# air after the last water leaves the rim and narrows as it accelerates.
const JET := """
shader_type spatial;
render_mode cull_disabled,shadows_disabled;
uniform float phase;
uniform float ripple;
void vertex(){
	float u = mix(max(0.,(phase-.62)/.06),min(1.,(phase-.32)/.06),.5-VERTEX.y);
	float volume = smoothstep(.32,.357,phase-u*.06)*(1.-smoothstep(.574,.62,phase-u*.06));
	float r = (.007-.003*u)*volume*(1.+.11*sin(u*21.-ripple*190.));
	vec3 path = vec3(-.071*u,-.011*u-.161*u*u,.012*u);
	vec3 axis = normalize(vec3(-.071,-.011-.322*u,.012));
	vec3 a = normalize(cross(axis,vec3(0.,0.,1.)));
	vec3 normal = a*VERTEX.x+cross(axis,a)*VERTEX.z;
	VERTEX = path+r*normal;
	NORMAL = normal;
}
void fragment(){
	float glint = pow(1.-abs(dot(NORMAL,VIEW)),2.);
	ALBEDO = vec3(.25,.48,.51)+vec3(.49)*glint;
	EMISSION = vec3(.08,.135,.14)+vec3(.35)*glint;
	ROUGHNESS = .1;
	ALPHA = .67+.28*glint;
}"""
var _left := Hand.new()
var _right := Hand.new()
var _mirror := Node3D.new()
var _chip := MeshInstance3D.new()
var _pips: Array[MeshInstance3D] = []
var _cup := Node3D.new()
var _jet := MeshInstance3D.new()
var _water := ShaderMaterial.new()
var _flow := ShaderMaterial.new()


func _ready() -> void:
	add_child(_mirror)
	_mirror.scale.x = -1.
	_right.mount(self)
	_left.mount(_mirror,_right)
	for arm: Hand in [_right,_left]:
		arm.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		arm.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_chip.mesh = _splinter()
	add_child(_chip)
	var kernel := Bed.pip_mesh()
	for i in Bed.DROP.size():
		var pip := MeshInstance3D.new()
		pip.mesh = kernel
		add_child(pip)
		_pips.append(pip)
	_make_cup()
	hide()


func _make_cup() -> void:
	add_child(_cup)
	# Move the Dust model's actual centre onto the pouring axis, handle to +X.
	var mug := Props.place(_cup,"mug",Vector3(.0025,0,-.0026),-PI*.5)
	if mug==null:
		var maker := Tin.Ware.new()
		maker._place(_cup,"StockCup",Vector3.ZERO,16.,maker.tin)
		mug = _cup.get_node("StockCup")
		mug.scale = Vector3.ONE*.818
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = ENAMEL
	mug.material_override = paint
	mug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var surface := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(.082,.082)
	surface.mesh = disc
	_water.shader = Shader.new()
	_water.shader.code = LEVEL
	surface.material_override = _water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.custom_aabb = AABB(Vector3(-.046,0,-.046),Vector3(.092,.084,.092))
	_cup.add_child(surface)
	var tube := CylinderMesh.new()
	tube.height = 1.
	tube.top_radius = 1.
	tube.bottom_radius = 1.
	tube.rings = 27
	tube.radial_segments = 10
	tube.cap_top = false
	tube.cap_bottom = false
	_jet.mesh = tube
	_jet.position = POUR
	_jet.custom_aabb = AABB(Vector3(-.092,-.18,-.02),Vector3(.12,.2,.05))
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flow.shader = Shader.new()
	_flow.shader.code = JET
	_jet.material_override = _flow
	add_child(_jet)


# Rough split wood with a thin, earth-stained edge, broad across Z.
func _splinter() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector3(.0,.001,.012),Vector3(.008,.003,.026),Vector3(.046,.008,.024),
			Vector3(.084,.01,.015),Vector3(.122,.012,.011),Vector3(.206,.012,.012),Vector3(.212,.001,.001)]
	for j in profile.size():
		var p: Vector3 = profile[j]
		for i in 25:
			var a := TAU*i/24.
			var v := (.43+.065*sin(a*7.)+.06*cos(a*9.))*(.5 if j<2 else 1.)
			s.set_color(Color(v,v*.74,v*.39))
			s.add_vertex(Vector3(p.y*cos(a),p.x+.002*cos(a*3.),p.z*sin(a)))
			if i and j:
				for k in [-26,-1,0,0,-25,-26]:
					s.add_index(j*25+i+k)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .89
	s.generate_normals()
	s.set_material(mat)
	return s.commit()


var _response108 := .0


func sample(action: String, t: float, still: bool) -> void:
	_response108=.0 if still else .006
	visible = action in ["dig","sow","cover","water","mark"]
	if not visible:
		return
	_chip.visible = action=="dig"
	_cup.visible = action=="water"
	_jet.visible = _cup.visible and t>.32 and t<.68
	_mirror.visible = action=="cover"
	_right.wrist.visible = not _mirror.visible
	_right.sleeve.visible = not _mirror.visible
	for i in _pips.size():
		_pips[i].visible = action=="sow" and t<Bed.DROP[i]
	match action:
		"dig":
			_dig(t)
		"sow":
			_sow(t)
		"cover":
			_cover(t)
		"water":
			_pour(t,still)
		"mark":
			_mark(t)


# Grip is in the object's frame, relative to the centre of its handle.
func _grip(at: Transform3D, release := 0.) -> void:
	var wrist := _right.wrist
	wrist.basis = at.basis*Basis(Vector3.BACK,-PI*.5+.34*release)
	wrist.position = at*Vector3(.025,.0,.066)+Vector3(.065,.019,.052)*release
	var curl := Vector4(.89,.93,.92,.89) if _cup.visible else Vector4(.83,.9,.85,.7)
	_right.pose(curl*(1.-.86*release),.43-.29*release,.39*release)
	if not _cup.visible:
		# The shaft continues above the index finger. Bring the thumb around
		# its near side instead of laying it across the top like the mug strap.
		var parent := at.basis.inverse()*wrist.basis
		var last: Vector3 = Vector3(.025,0,.066)+parent*(Hand.BASE[4]*.001)
		var arc := [Vector3(.002,.037,.022),Vector3(-.021,.037,.015),Vector3(-.033,.026,.004)]
		for i in 3:
			var direction := last.direction_to(arc[i])
			var aim := Basis.looking_at(direction,Vector3.UP)
			var joint := (parent.inverse()*aim).get_rotation_quaternion()
			wrist.set_bone_pose_rotation(13+i,joint.slerp(wrist.get_bone_pose_rotation(13+i),release))
			last += direction*Hand.LENGTH[4][i]*.001
			parent = aim
	var size := .012 if _chip.visible else (.006 if _cup.visible else .009)
	_right.clasp(Vector3(.0,-.025,-.066),Vector2.ONE*size,1.-release,.0,false)
	_right.aim_sleeve(wrist.position+Vector3(.13,-.09,.49))


func _dig(t: float) -> void:
	var away := 1.-Hand.lag108(t,.0,.2,_response108)+Hand.lag108(t,.69,1.,_response108)
	var return_stroke := smoothstep(.40,.48,t)
	var stroke := smoothstep(.20,.40,t)-return_stroke+smoothstep(.48,.68,t)
	var depth := .071-.038*return_stroke
	var tip := Vector3(.054-.21*stroke,depth+.093*pow(stroke,2.),-.023+.061*return_stroke)
	tip.y += .093*sin(PI*return_stroke)+.082*sin(PI*away)
	tip += Vector3(.48,.04,.62)*away
	_chip.position = tip
	_chip.basis = Basis(Vector3.BACK,-.37-.49*stroke)*Basis(Vector3.RIGHT,.29+.23*stroke)
	_grip(_chip.transform.translated_local(Vector3(0,.154,0)))


func _sow(t: float) -> void:
	# Open the palm in little pulses. Each pip slides down the actual middle
	# finger and leaves its tip at the very point where the bed takes over.
	var away := 1.-Hand.lag108(t,.0,.277,_response108)+Hand.lag108(t,.64,.99,_response108)
	var pulse := 0.
	for drop: float in Bed.DROP:
		pulse += smoothstep(drop-.087,drop,t)*(1.-smoothstep(drop,drop+.045,t))
	var wrist := _right.wrist
	_right.pose(Vector4(.15,.16,.18,.27)-Vector4.ONE*.12*pulse,.41-.23*pulse,.07)
	wrist.basis = Basis(Vector3.UP,1.05)*Basis(Vector3.RIGHT,-.21-.31*pulse+.39*away)*Basis(Vector3.BACK,PI)
	var tip := wrist.get_bone_global_pose(6)*Vector3(0,-.004,-.023)
	wrist.position = Vector3(0,.174,0)-wrist.basis*tip+Vector3(.32,.08,.51)*away
	_right.aim_sleeve(wrist.position+Vector3(.24,-.064,.41))
	var nearest := INF
	for i in _pips.size():
		if not _pips[i].visible:
			continue
		var slide := smoothstep(Bed.DROP[i]-.098,Bed.DROP[i],t)
		var home := Vector3(-.008+.012*i,-.02,-.067+.012*i)
		var mid := wrist.get_bone_global_pose(4)*Vector3(0,-.011,-.028)
		var pip := home.lerp(mid,clampf(slide*2.,0.,1.))
		pip = pip.lerp(tip,clampf(slide*2.-1.,0.,1.))
		_pips[i].position = wrist.transform*pip
		var distance := pip.distance_squared_to(tip)
		if distance<nearest:
			nearest = distance
			_right.touch_oval(pip,Vector3.ONE*.0032,1.-away)
		_pips[i].basis = wrist.basis*Basis(Vector3.UP,.82*i+PI*slide)


func _cover(t: float) -> void:
	var away := 1.-Hand.lag108(t,.0,.26,_response108)+Hand.lag108(t,.78,1.,_response108)
	var lift := smoothstep(.56,.61,t)
	var push := smoothstep(.26,.56,t)-lift+smoothstep(.61,.77,t)
	var wrist := _left.wrist
	_left.pose(Vector4(.11,.12,.15,.21),.26,.23)
	wrist.basis = Basis(Vector3.UP,1.07)*Basis(Vector3.RIGHT,-.14-.045*push-.035*sin(PI*push))
	wrist.position = Vector3(.324-.233*push,.127-.004*push+.038*sin(PI*lift),.083-.052*lift)
	wrist.position += Vector3(.35,.061,.49)*away
	_left.aim_sleeve(wrist.position+Vector3(.18,.005,.45))
	_left.touch_surface(wrist.transform.affine_inverse()*(Vector3.UP*.08),
			wrist.basis.inverse()*Vector3.UP,1.-away)


func _pour(t: float, still: bool) -> void:
	var away := 1.-Hand.lag108(t,.0,.31,_response108)+Hand.lag108(t,.71,1.,_response108)
	var tilt := (.235*smoothstep(.22,.32,t)+1.16*smoothstep(.32,.62,t))*(1.-smoothstep(.69,.85,t))
	_cup.basis = Basis(Vector3.BACK,tilt)
	_cup.position = POUR-_cup.basis*RIM+Vector3(.38,-.049,.5)*away
	_grip(_cup.transform.translated_local(Vector3(.073,.044,0)))
	_water.set_shader_parameter("slope",tan(tilt))
	_water.set_shader_parameter("air",.011*(1.-smoothstep(.22,.32,t))+.076*smoothstep(.62,.85,t))
	if _jet.visible:
		_flow.set_shader_parameter("phase",t)
		_flow.set_shader_parameter("ripple",0. if still else t)


func _mark(t: float) -> void:
	var at := Bed.stake_at(t).translated_local(Vector3(0,.18,0))
	var release := smoothstep(.62,.75,t)
	at.origin += Vector3(.34,-.03,.59)*smoothstep(.71,1.,t)
	_grip(at,release)
