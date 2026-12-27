extends Node3D
## Kolya's hazel switch. All state is sampled, including the current,
## so a repeated cast and the viewer use the same rig.
const Hand := preload("res://src/player/hand_rig.gd")
const Water := preload("res://src/rendering/ferry_water.gd")
const LAND := Vector3(.46,0,-3.95)
const CATCH := Vector3(.24,.075,-.58)
const WHITE := Color("f1e4c8")
const ENAMEL := Color("3caeaf")
const TWINE := Color("49372c")
const CARP := """
shader_type spatial;
render_mode cull_disabled;
uniform float beat;
uniform float flex;
void vertex() {
	float u = clamp((VERTEX.x+.069)*4.0,0.,1.);
	float bend = flex*u*u*sin(beat-6.4*u);
	VERTEX.z += .063*bend;
	VERTEX.y += .012*bend;
	NORMAL.x -= NORMAL.z*flex*u*(.5*sin(beat-6.4*u)-1.61*u*cos(beat-6.4*u));
	NORMAL = normalize(NORMAL);
}
void fragment() {
	vec3 skin = COLOR.rgb;
	float sheen = 0.;
	if (UV.x > .0 && UV.y > .0) {
		// Alternating rows of overlapping, crescent-edged scales.
		vec2 g = UV*vec2(26.,34.);
		g.x += .5*mod(floor(g.y),2.);
		vec2 q = fract(g)-.5;
		float arc = fract(g.x + .65*q.y*q.y);
		float edge = smoothstep(.83,.99,arc);
		float row = smoothstep(.41,.5,abs(q.y));
		float faint = smoothstep(.19,.3,UV.x)*(1.-smoothstep(.86,.99,UV.x));
		float scatter = fract(sin(dot(floor(g),vec2(7.21,38.4)))*517.3);
		skin *= 1.+faint*(.24*scatter+.21*arc-.36*edge-.13*row);
		sheen = faint*(.38*edge+.07*scatter);
	}
	ALBEDO = skin;
	ROUGHNESS = .35-sheen*.39;
	METALLIC = .19+sheen;
	SPECULAR = .68;
	EMISSION = .048*skin;
}"""
const RINGS := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, world_vertex_coords;
uniform float impact;
""" + Water.SWELL + """
void vertex() {
	VERTEX.y = swell(VERTEX.xz)+.009;
}
void fragment() {
	vec2 off = (UV-.5)*2.;
	float r = length(off);
	float w = sin(7.*off.x+9.*off.y+seconds*2.);
	float a = fract(r*3.5-seconds*1.48+.054*w);
	float crest = pow(max(0.,1.-abs(a-.42)*5.),2.);
	float trough = pow(max(0.,1.-abs(a-.63)*5.),2.);
	ALBEDO = mix(vec3(.04,.035,.03),vec3(.97,.96,.83),crest);
	ALPHA = (crest+.39*trough)*smoothstep(.02,.13,r)*(1.-smoothstep(.15,.99,r))*impact;
}"""
var _hand := Hand.new()
var _grip := Node3D.new()
var _float := Node3D.new()
var _fish := Node3D.new()
var _skin := ShaderMaterial.new()
var _line: Array[MeshInstance3D] = []
var _pole: Array[MeshInstance3D] = []
var _pools: Array[MeshInstance3D] = []
var _drops: Array[MeshInstance3D] = []
var _tip := Vector3.ZERO
var _tones := {}
var _rich := false


func bobber() -> Vector3:
	return _float.global_position


func fish_point() -> Vector3:
	return _fish.global_position


func rod_tip() -> Vector3:
	return to_global(_tip)


func _mesh(parent: Node3D, form: Mesh, p: Vector3, tint: Color) -> MeshInstance3D:
	if not _tones.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = .69
		_tones[tint] = mat
	var obj := MeshInstance3D.new()
	obj.mesh = form
	obj.material_override = _tones[tint]
	obj.position = p
	parent.add_child(obj)
	return obj


func _bead(parent: Node3D, p: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var sph := SphereMesh.new()
	sph.radius = 1.
	sph.height = 2.
	sph.radial_segments = 16
	sph.rings = 8
	var obj := _mesh(parent,sph,p,tint)
	obj.scale = size
	return obj


func _link(obj: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var v := b-a
	var l := v.length()
	obj.visible = l>.00001
	if not obj.visible:
		return
	var axes := Basis(Quaternion(Vector3.UP,v/l))
	axes.y *= l
	obj.transform = Transform3D(axes,(a+b)*.5)


func _pin(parent: Node3D, a: Vector3, b: Vector3, r: float, tint: Color, top := -1.) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.radial_segments = 10 if _rich else 7
	tube.rings = 0
	tube.height = 1.
	tube.bottom_radius = r
	tube.top_radius = r if top<0. else top
	var obj := _mesh(parent,tube,Vector3.ZERO,tint)
	_link(obj,a,b)
	return obj


func _stick(parent: Node3D, lo: float, hi: float, r: float, tint: Color, top := -1.) -> void:
	_pin(parent,Vector3.UP*lo,Vector3.UP*hi,r,tint,top)


func build(quality: int) -> void:
	_rich = quality>0
	for obj: Node3D in [_grip,_float,_fish]:
		add_child(obj)
	_hand.mount(self)
	_hand.pose(Vector4(.79,.83,.80,.67),0.,.03)
	# Close the thumb around the near side, keeping the rigid hazel
	# shaft outside each phalanx. Targets are in the wrist's frame.
	var p: Vector3 = Hand.BASE[4]*.001
	var parent := Basis.IDENTITY
	var tips := [Vector3(-.031,-.031,-.038),Vector3(-.025,-.052,-.045),Vector3(-.010,-.064,-.051)]
	for i in 3:
		var direction := p.direction_to(tips[i])
		var next := Basis.looking_at(direction,Vector3.UP)
		_hand.wrist.set_bone_pose_rotation(13+i,(parent.inverse()*next).get_rotation_quaternion())
		parent = next
		p += direction*Hand.LENGTH[4][i]*.001
	_hand.clasp(Vector3(.0,-.0295,-.0605),Vector2(.0134,.0134),1.,.0,false)
	_stick(_grip,-.206,.148,.014,Color("705336"),.012)
	for i in 15:
		var h := -.123+i*.0057
		_stick(_grip,h,h+.0049,.0146,TWINE if i%4 else Color("927c5a"))
	for i in 4:
		_stick(_grip,.088+i*.009,.095+i*.009,.0135,TWINE)
	_stick(_grip,-.212,-.201,.015,Color("b58d5e"))
	var count := 21 if _rich else 13
	for i in count:
		var r := .012-.0097*i/count
		var tint := Color("967449").lerp(Color("654728"),.42+.35*sin(i*6.79))
		_pole.append(_pin(self,Vector3.ZERO,Vector3.UP,r,tint,r-.0097/count))
	for i in 13:
		var obj := _pin(self,Vector3.ZERO,Vector3.UP,.00118,Color("a39979"))
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_line.append(obj)
	# Same goose quill as the one in the box, including the seven turns.
	_stick(_float,-.201,.20,.006,WHITE,.004)
	_stick(_float,-.090,-.031,.006,Color("4f3729"),.019)
	_stick(_float,-.031,.024,.019,WHITE,.018)
	_stick(_float,.024,.096,.018,ENAMEL,.005)
	for i in 7:
		var a := -.163+i*.006
		_stick(_float,a,a+.0048,.0074,Color("302e27"))
	_stick(_float,.139,.203,.005,ENAMEL,.0044)
	_bead(_float,Vector3(0,.203,0),Vector3.ONE*.0045,ENAMEL)
	_carp()
	_waves()
	sample(0,0,0,0,0,false)


func _waves() -> void:
	var shader := Shader.new()
	shader.code = RINGS
	for i in 2:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		plane.subdivide_depth = 14
		plane.subdivide_width = 14
		var pool := _mesh(self,plane,Vector3.ZERO,WHITE)
		pool.layers = 2
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.material_override = mat
		_pools.append(pool)
	var drop := SphereMesh.new()
	drop.radial_segments = 7
	drop.rings = 3
	drop.radius = .0074
	drop.height = .021
	for i in (22 if _rich else 10):
		var bead := _mesh(self,drop,Vector3.ZERO,Color("e9e6db"))
		bead.layers = 2
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drops.append(bead)

# Profiles from the upper lip through the gill cover to the caudal peduncle.
# x, belly, back, half-thickness in mm.
const RIBS := [
	Vector4(-144,-7,1,3),Vector4(-136,-13,10,10),Vector4(-119,-24,25,19),
	Vector4(-102,-34,39,24),Vector4(-77,-45,53,30),Vector4(-47,-52,61,34),
	Vector4(-15,-53,62,35),Vector4(22,-46,54,32),Vector4(54,-34,41,24),
	Vector4(82,-22,28,16),Vector4(107,-14,18,10),Vector4(123,-12,16,7),
	Vector4(130,-9,11,2)]
const SILVER := Color(.62,.63,.58)
const OLIVE := Color(.13,.147,.133)


func _carp() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 48 if _rich else 28
	for i in RIBS.size():
		var rib: Vector4 = RIBS[i]
		for j in sides+1:
			var theta := TAU*j/sides
			var v := sin(theta)
			var point := Vector3(rib.x,lerpf(rib.y,rib.z,.5+.5*v),rib.w*cos(theta))
			var colour := SILVER.lerp(OLIVE,smoothstep(-.1,1.,v))
			colour = colour.lerp(Color(.89,.864,.75),smoothstep(.5,1.,-v))
			if absf(v-.063)<.071:
				colour *= .71
			st.set_color(colour)
			st.set_uv(Vector2((rib.x+144.)/274.,float(j)/sides))
			st.add_vertex(point*.001)
	for i in RIBS.size()-1:
		for j in sides:
			var a := i*(sides+1)+j
			var b := a+sides+1
			for index: int in [a,a+1,b,b,a+1,b+1]:
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	var body := _mesh(_fish,st.commit(),Vector3.ZERO,WHITE)
	var shader := Shader.new()
	shader.code = CARP
	_skin.shader = shader
	body.material_override = _skin
	var fins := SurfaceTool.new()
	fins.begin(Mesh.PRIMITIVE_TRIANGLES)
	_fan(fins,Vector3(.104,.012,0),Vector3(.104,-.010,0),[
			Vector3(.182,.052,.002),Vector3(.168,.032,.003),Vector3(.154,.006,.003),
			Vector3(.154,-.004,.004),Vector3(.171,-.027,.004),Vector3(.181,-.042,.004)])
	_fan(fins,Vector3(-.054,.056,0),Vector3(.083,.021,0),[
			Vector3(-.044,.085,0),Vector3(-.028,.082,0),Vector3(.027,.066,0),
			Vector3(.069,.047,0),Vector3(.087,.036,0)])
	_fan(fins,Vector3(.044,-.033,0),Vector3(.079,-.015,0),[
			Vector3(.083,-.057,0),Vector3(.097,-.041,0),Vector3(.103,-.032,0)])
	for sign_z: int in [-1,1]:
		var gill := Vector3(-.080,.032,.014*sign_z)
		for i in 12:
			var v := i/11.
			var p := Vector3(-.077+.009*sin(v*PI),.035-.057*v,(.019+.010*sin(v*PI))*sign_z)
			_pin(_fish,gill,p,.0015,Color("716952"))
			gill = p
		_fan(fins,Vector3(-.075,-.012,.028*sign_z),Vector3(-.067,-.024,.022*sign_z),[
				Vector3(-.020,-.023,.062*sign_z),Vector3(-.024,-.038,.058*sign_z),
				Vector3(-.035,-.045,.045*sign_z)])
		_fan(fins,Vector3(-.017,-.045,.010*sign_z),Vector3(.007,-.044,.010*sign_z),[
				Vector3(.011,-.068,.022*sign_z),Vector3(.023,-.064,.025*sign_z),
				Vector3(.033,-.055,.021*sign_z)])
		var eye := Vector3(-.109,.011,.0205*sign_z)
		_bead(_fish,eye,Vector3(.012,.012,.004),Color("4b4c42"))
		_bead(_fish,eye+Vector3.BACK*.002*sign_z,Vector3(.010,.010,.004),Color("d2b980"))
		_bead(_fish,eye+Vector3.BACK*.004*sign_z,Vector3(.0068,.0068,.003),Color("151617"))
		_bead(_fish,eye+Vector3(-.002,.003,.007*sign_z),Vector3.ONE*.0018,WHITE)
	_bead(_fish,Vector3(-.143,-.004,0),Vector3(.003,.004,.007),Color("80604f"))
	_bead(_fish,Vector3(-.146,-.003,0),Vector3(.001,.0018,.005),Color("44362f"))
	fins.generate_normals()
	var fins_mesh := _mesh(_fish,fins.commit(),Vector3.ZERO,WHITE)
	fins_mesh.material_override = _skin


func _fan(st: SurfaceTool, a: Vector3, b: Vector3, edge: Array) -> void:
	var rays := (edge.size()-1)*6
	for i in rays:
		var u := i%6
		var j := floori(i/6.)
		var c: Vector3 = edge[j].lerp(edge[j+1],u/6.)
		var d: Vector3 = edge[j].lerp(edge[j+1],(u+1)/6.)
		var root_a := a.lerp(b,float(i)/rays)
		var root_b := a.lerp(b,float(i+1)/rays)
		st.set_color(Color("625d4b") if i%2==0 else Color("90836a"))
		for pt: Vector3 in [root_a,c,root_b,c,d,root_b]:
			st.set_uv(Vector2.ZERO)
			st.add_vertex(pt)


func _swell(p: Vector3, t: float) -> float:
	return .008*sin(1.37*p.x+2.25*p.z-1.52*t)+.005*sin(2.94*p.x-2.36*p.z-2.85*t)+.004*sin(.61*p.x+4.35*p.z+1.19*t)


func _carp_path(t: float, pull: float, release: float) -> Vector3:
	var s := smoothstep(0.,1.,pull)
	var surf := smoothstep(.01,.25,pull)
	var fighting := surf*(1.-smoothstep(.66,1.,pull))
	var p := (LAND+Vector3(.15,-.66,0)).lerp(CATCH,s)
	p.y = lerpf(-.66,.03,surf)+.045*smoothstep(.67,1.,pull)
	p.y += fighting*(.093*sin(pull*31.)-.022)
	p.x += .34*fighting*sin(pull*16.)
	p.z += .11*fighting*sin(pull*23.+1.)
	p.y += .007*sin(t*8.2)
	p.z += .009*sin(t*7.4)
	var run := smoothstep(.05,.95,release)
	p += Vector3(-1.32*run,-.69*run+.079*sin(minf(release*4.,1.)*PI),-1.56*run*run)
	return p


func _pole_pose(grasp: Vector3, target: Vector3, stress: float, t: float) -> void:
	# The lightly bowed rod is a circular arc of fixed length. Solve the
	# elevation from the chord, the leader knot and the length of line.
	var curve := .083+.43*stress
	var chord := 2.86*sin(curve)/curve
	var line_length := 2.197+.075*stress
	var delta := target-grasp
	var d := delta.length()
	var horizontal := Vector3(delta.x,0,delta.z).normalized()
	var elevation := asin(delta.y/d)+acos(clampf((chord*chord+d*d-line_length*line_length)/(2.*chord*d),-1.,1.))
	var first := horizontal*cos(elevation+curve)+Vector3.UP*sin(elevation+curve)
	_grip.position = grasp
	_grip.basis = Basis(Quaternion(Vector3.UP,first))
	var start := grasp
	var n := _pole.size()
	for i in n:
		var a := elevation+curve*(1.-(2.*i+1.)/n)
		var end := start+(horizontal*cos(a)+Vector3.UP*sin(a))*(2.86/n)
		_link(_pole[i],start,end)
		start = end
	_tip = start
	var side := horizontal.cross(Vector3.UP)
	_hand.wrist.basis = Basis(-first,side,(-first).cross(side))
	_hand.wrist.position = grasp+_hand.wrist.basis*Vector3(0,.0295,.0605)
	_hand.aim_sleeve(Vector3(.35,.83,1.51))
	var slack := maxf(.0,2.24-line_length)
	start = _tip
	for i in 12:
		var u := (i+1)/12.
		var end := _tip.lerp(target,u)+Vector3(.009*sin(t*2.3),-slack,0)*sin(PI*u)
		_link(_line[i],start,end)
		start = end


func _water(t: float, cast: float, dip: float, pull: float, release: float, still: bool) -> void:
	var idle := smoothstep(.94,1.,cast)*(1.-smoothstep(.02,.19,pull))
	var surf := smoothstep(.15,.23,pull)*(1.-smoothstep(.09,.62,release))
	for i in 2:
		var pool := _pools[i]
		var size := (1.08+.86*dip) if i==0 else (1.52+.55*release)
		pool.scale = Vector3(size,1,size)
		var p := _float.position if i==0 else _fish.position
		pool.position = Vector3(p.x,0,p.z)
		var mat := pool.material_override as ShaderMaterial
		var active_release := smoothstep(.02,.1,release)*(1.-smoothstep(.1,.36,release))
		var effect := idle*(.26+.31*dip) if i==0 else surf*lerpf(.46,.13,smoothstep(.8,1.,pull))+.26*active_release
		pool.visible = effect>.001
		mat.set_shader_parameter("seconds",t)
		mat.set_shader_parameter("impact",effect)
	var active := (surf*(1.-smoothstep(.87,1.,pull))+.85*smoothstep(.02,.1,release)*(1.-smoothstep(.23,.37,release)))
	for i in _drops.size():
		var bead := _drops[i]
		bead.visible = not still and active>.015
		if not bead.visible:
			continue
		var age := fposmod(t*.94+i*.583,1.)
		var turn := i*2.3998
		var v := Vector3(cos(turn),0,sin(turn))
		var dist := .075+age*(.22+.09*cos(7.*turn))
		bead.position = Vector3(_fish.position.x,.003,_fish.position.z)+v*dist
		bead.position.y += 4.*age*(1.-age)*active*(.16+.071*cos(turn*2.))
		bead.scale = Vector3.ONE*(.36+.52*sin(age*PI))*active
		bead.rotation.z = .85*(age-.5)*v.x


func sample(t: float, cast: float, dip: float, pull: float, release: float, still: bool) -> void:
	var tick := 0.0 if still else t
	var take := smoothstep(0.,.26,cast)
	var flight := smoothstep(.19,1.,cast)
	var pluck := smoothstep(.0,.135,pull)
	var leap := sin(PI*flight)
	var test := dip*(1.-pluck)
	var stress := pluck*(1.-smoothstep(.0,.33,release))
	_fish.visible = pull>.125 and release<.73
	_fish.position = _carp_path(tick,pull,release)
	_fish.rotation = Vector3(.23*sin(11.7*tick),.17*sin(tick*6.)-1.07*smoothstep(0.,.58,release),
			-.21-.20*cos(12.2*tick)+.61*smoothstep(.06,.43,release))
	_skin.set_shader_parameter("beat",tick*18.1+2.*sin(6.*tick))
	_skin.set_shader_parameter("flex",.73+.24*sin(tick*9.41))
	var lip := _fish.transform*Vector3(-.144,-.004,0)
	var poised := Vector3(.39,.49,-1.27)+Vector3(.07,.61,.38)*take
	var quill := poised.lerp(LAND,flight)
	var drift := Vector3(.028*sin(1.31*tick),0,.022*cos(tick*1.49))
	quill += drift
	quill.y += 1.19*leap+flight*(_swell(quill,tick)-.181*test)
	quill += Vector3(.061*test,0,.021*test)
	var rising := lip+Vector3(.04,.594,-.08)
	var freed := CATCH+Vector3(-.113,.652,-.136)
	var spring := .11*sin(PI*release*4.)*exp(-release*2.9)
	freed.x += spring+.016*sin(tick*2.45)
	quill = quill.lerp(rising.lerp(freed,smoothstep(.0,.19,release)),pluck)
	_float.position = quill
	_float.rotation.x = .16*test+leap*.51+.078*sin(tick*2.7)
	_float.rotation.z = .081*sin(2.*tick)+.36*test+.12*stress
	var grasp := Vector3(.269,.989,.878)
	grasp += Vector3(.012,.097,.058)*(take-flight)
	grasp += Vector3(.009,.112,.014)*pluck
	grasp += Vector3(.004*sin(tick*1.91),.004*sin(tick*2.65),0)
	_pole_pose(grasp,_float.transform*Vector3(0,-.132,0),stress,tick)
	# The fine leader parts from the fish as it turns back into the river.
	var anchor := _float.transform*Vector3(0,-.198,0)
	_link(_line[12],anchor,lip.lerp(anchor+Vector3.DOWN*.47,smoothstep(.0,.15,release)))
	_line[12].visible = _fish.visible and release<.23
	_water(tick,cast,dip,pull,release,still)
