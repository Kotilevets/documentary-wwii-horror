extends Node3D
## Small linen knapsack. All stages use these same possessions and the same
## pair of hands. The bottom of the bag is the origin, its pocket faces +Z.
const Hand := preload("res://src/player/hand_rig.gd")
const Props := preload("res://src/rendering/study_props.gd")
const Tin := preload("res://src/rendering/tin_cup.gd")
const Garden := preload("res://src/rendering/plant_hands.gd")
const ON_BACK := Transform3D(Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD),Vector3(0,-.024,-.206))
const SHAWL := Vector3(-.315,.054,.048)
const MUG := Vector3(.252,.003,.043)
const SLATE := Color(.029,.234,.222)
const STRAP := Color(.107,.069,.04)
const HEMP := Color(.53,.391,.213)
const WOOD := Color(.227,.124,.051)
const SEAM := Color(.461,.328,.197)
const CANVAS := """
shader_type spatial;
render_mode cull_disabled;
uniform float pinch;
varying float band;
void vertex(){
	// The flat mouth gathers into twelve folds at the cord.
	VERTEX = mix(VERTEX,vec3(UV2.x,COLOR.r*.5,UV2.y),pinch);
	band = COLOR.g;
}
void fragment(){
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	NORMAL = n*sign(dot(n,VIEW));
	vec2 grain = UV*vec2(382.,139.);
	float yarn = cos(grain.y*6.283)*sin(grain.x*6.283);
	float dye = sin(UV.x*43.98+sin(13.*UV.y))+sin(UV.y*32.+UV.x*6.283);
	float rough = fract(52.982*fract(dot(floor(grain),vec2(.06711,.00583))))-.5;
	float stitch = step(.27,fract(UV.x*86.))*(1.-smoothstep(.002,.006,abs(UV.y-.825)));
	float cuff = smoothstep(.80,.822,UV.y)*(1.-smoothstep(.868,.882,UV.y));
	vec3 sack = mix(vec3(.232,.181,.102),vec3(.094,.062,.029),cuff);
	ALBEDO = sack*band*(1.+.08*yarn+.171*rough+.039*dye)+vec3(.18,.147,.107)*stitch;
	ROUGHNESS = .94;
}"""
const WOOL := """
shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 q = UV*vec2(88.,128.);
	float pile = sin(q.x*6.283+.9*cos(q.y*3.141))*cos(q.y*3.141);
	float thread = .88+.081*pile+.076*sin(31.416*UV.x+cos(UV.y*6.283));
	float hem = min(UV.x,1.-UV.x);
	float selvedge = step(.051,hem)*step(hem,.073)+step(.11,hem)*step(hem,.192);
	float diamond = abs(fract(UV.y*17.)-.5)+abs(hem-.151)*10.;
	selvedge *= smoothstep(.179,.22,diamond);
	vec3 tint = mix(vec3(.68,.563,.396),vec3(.029,.265,.249),selvedge);
	float band = step(.279,hem)*step(hem,.292)+step(.314,hem)*step(hem,.33);
	ALBEDO = mix(tint,vec3(.287,.128,.046),band)*thread;
	ROUGHNESS = 1.;
}"""
var _body := ShaderMaterial.new()
var _shawl := Node3D.new()
var _cup := Node3D.new()
var _loose := Node3D.new()
var _worn := Node3D.new()
var _toggle := Node3D.new()
var _right := Hand.new()
var _left := Hand.new()
var _mirror := Node3D.new()
var _cords: Array[Node3D] = []
var _pins: Array[Node3D] = []
var _materials := {}
var _last_tie := -1.
var _on_back := false


func _ready() -> void:
	for parent: Node3D in [_shawl,_cup,_loose,_worn,_toggle,_mirror]:
		add_child(parent)
	_mirror.scale.x = -1.
	_right.mount(self)
	_left.mount(_mirror,_right)
	for arm: Hand in [_right,_left]:
		arm.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		arm.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_canvas()
	_straps()
	_drawstrings()
	_roll()
	_enamel()
	wear(false)
	sample(0.,0.,0.,false)


func _plain(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .91
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[color] = mat
	return _materials[color]


func _part(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	parent.add_child(m)
	return m


func _oval(parent: Node3D, pos: Vector3, radii: Vector3, color: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = 16
	sphere.rings = 8
	_part(parent,sphere,_plain(color),pos).scale = radii


func _stick(parent: Node3D, a: Vector3, b: Vector3, r: float, color: Color) -> Node3D:
	var tube := CylinderMesh.new()
	tube.radial_segments = 8
	tube.rings = 0
	tube.top_radius = r
	tube.bottom_radius = r
	tube.height = 1.
	var link := _part(parent,tube,_plain(color))
	_span(link,a,b)
	return link


func _span(link: Node3D, a: Vector3, b: Vector3) -> void:
	link.position = .5*(a+b)
	link.basis = Basis(Quaternion(Vector3.UP,a.direction_to(b))).scaled_local(
			Vector3(1.,.001+a.distance_to(b),1.))


func _join(s: SurfaceTool, i: int, width: int) -> void:
	for d: int in [-width-1,-1,0,0,-width,-width-1]:
		s.add_index(i+d)


func _canvas() -> void:
	# Profiles run up the outer shell, across the hem and down the lining.
	# Each ring stores both the original and the fully gathered cross section.
	var rings := [
		[.001,.001,.001,.001,.001,.001,.0,.36],
		[.118,.005,.093,.118,.005,.093,.029,.59],
		[.135,.017,.105,.135,.017,.105,.078,.66],
		[.143,.056,.111,.143,.056,.111,.21,.94],
		[.149,.118,.12,.149,.118,.12,.41,1.],
		[.146,.161,.117,.145,.165,.117,.56,.95],
		[.145,.19,.119,.124,.212,.092,.68,.99],
		[.15,.214,.126,.087,.247,.056,.769,.98],
		[.152,.221,.128,.05,.263,.032,.80,.85],
		[.156,.224,.131,.039,.267,.026,.817,1.],
		[.158,.231,.132,.026,.274,.02,.838,1.],
		[.158,.237,.131,.023,.281,.02,.858,1.],
		[.157,.24,.129,.025,.286,.021,.874,.91],
		[.154,.246,.129,.034,.296,.029,.903,.97],
		[.157,.266,.134,.051,.321,.046,.978,.91],
		[.156,.271,.136,.052,.327,.048,.992,.79],
		[.152,.271,.132,.048,.328,.044,1.,1.],
		[.15,.268,.129,.046,.324,.042,.991,.74],
		[.149,.246,.124,.028,.296,.024,.903,.63],
		[.148,.231,.123,.009,.274,.006,.838,.61],
		[.144,.208,.119,.073,.236,.046,.755,.52],
		[.14,.162,.112,.138,.165,.107,.56,.36],
		[.141,.11,.111,.14,.11,.11,.42,.3],
		[.127,.028,.092,.127,.028,.092,.12,.24],
		[.001,.014,.001,.001,.014,.001,.01,.18]]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COUNT := 96
	for j in rings.size():
		var q: Array = rings[j]
		var u: float = q[6]
		for i in COUNT+1:
			var a := TAU*i/COUNT
			var seam := .003*cos(5.*a+3.*u)+.002*sin(9.*a-6.*u)+.0014*sin(21.*a+u)
			var pleat := .013*sin(12.*a+u*3.)+.004*cos(7.*a-4.*u)
			var drape := .009*sin(5.*a+.5)-.013*cos(a)+.004*cos(13.*a)
			var edge := smoothstep(.55,1.,u)
			var radial := Vector2(sin(a),cos(a))
			var loose := Vector2(q[0],q[2])+Vector2.ONE*seam*minf(1.,q[0]*40.)
			var tight := Vector2(q[3],q[5])+Vector2.ONE*(seam+edge*pleat)*minf(1.,q[3]*40.)
			var high: float = q[4]+edge*(.005*cos(a*7.)+.004*sin(13.*a))
			s.set_color(Color(high*2.,q[7],0.))
			s.set_uv(Vector2(float(i)/COUNT,u))
			s.set_uv2(radial*tight)
			s.add_vertex(Vector3(radial.x*loose.x,q[1]+edge*drape,radial.y*loose.y))
			if i and j:
				_join(s,j*(COUNT+1)+i,COUNT+1)
	s.generate_normals()
	_body.shader = Shader.new()
	_body.shader.code = CANVAS
	var cloth := _part(self,s.commit(),_body)
	cloth.name = "GatheredCanvas"
	cloth.custom_aabb = AABB(Vector3(-.176,-.01,-.155),Vector3(.352,.37,.31))
	_pocket()


func _pocket() -> void:
	# A small sewn-on repair. The stitches follow the belly of the bag.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8:
		for i in 19:
			var x := (i-9)*.007
			var y := .061+.012*j
			var z := .127-2.8*pow(x,2.)-2.*pow(y-.116,2.)
			if j==6:
				z += .007
			s.add_vertex(Vector3(x,y,z))
			if i and j:
				_join(s,j*19+i,19)
	s.generate_normals()
	_part(self,s.commit(),_plain(Color(.143,.101,.058)))
	for i in 11:
		var x := (i-5)*.01
		var z := .134-2.8*x*x
		_stick(self,Vector3(x-.003,.132,z),Vector3(x+.003,.132,z),.00091,SEAM)
		_stick(self,Vector3(x-.003,.069,z-.009),Vector3(x+.003,.069,z-.009),.00091,SEAM)
	_oval(self,Vector3(0,.118,.131),Vector3(.012,.012,.004),WOOD)
	for side: float in [-1.,1.]:
		_oval(self,Vector3(.0038*side,.118,.135),Vector3(.002,.002,.001),STRAP)


func _straps() -> void:
	# Worn webbing follows the shoulders of the boy in his coat. When the
	# knapsack rests upright, both straps have fallen behind the bag.
	for side: float in [-1.,1.]:
		var x := .106*side
		_ribbon(_worn,[Vector3(x*.41,.242,-.076),Vector3(x*.68,.31,-.124),
				Vector3(x*.89,.354,-.159),Vector3(x*.93,.373,-.205),
				Vector3(x*.94,.358,-.263),Vector3(x*.97,.316,-.301),
				Vector3(x*.92,.231,-.303),Vector3(x,.166,-.285),
				Vector3(x*1.53,.127,-.23),Vector3(x*1.61,.092,-.174),
				Vector3(x*1.36,.059,-.107),Vector3(x*.96,.039,-.066)])
		_ribbon(_loose,[Vector3(x*.49,.188,-.091),Vector3(x*.74,.162,-.126),
				Vector3(x*.89,.096,-.141),Vector3(x*1.11,.023,-.143),
				Vector3(x*1.22,.006,-.118),Vector3(x*1.32,.011,-.085),
				Vector3(x,.042,-.063)])


func _ribbon(parent: Node3D, path: Array) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size():
		var p: Vector3 = path[i]
		var wide := Vector3.RIGHT
		if p.y<.2 and parent==_worn and p.z>-.269:
			wide = Vector3.UP
		for j in 4:
			var stripe := .21 if j in [0,3] else .063
			s.set_color(Color(stripe,stripe*.73,stripe*.44))
			s.add_vertex(p+wide*float([-.013,-.011,.011,.013][j]))
			if i and j:
				_join(s,i*4+j,4)
	s.generate_normals()
	var belt := StandardMaterial3D.new()
	belt.vertex_color_use_as_albedo = true
	belt.roughness = 1.
	belt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(parent,s.commit(),belt)


func _drawstrings() -> void:
	_oval(_toggle,Vector3.ZERO,Vector3(.037,.013,.015),WOOD)
	for side: float in [-1.,1.]:
		var pull := Node3D.new()
		_pins.append(pull)
		add_child(pull)
		_oval(pull,Vector3.ZERO,Vector3(.009,.014,.011),HEMP)
		for j in 4:
			_stick(pull,Vector3(.003*(j-1.5),0.,0.),Vector3(.007*(j-1.5),-.028,.006),.0021,HEMP)
		_oval(_toggle,Vector3(side*.018,.001,.012),Vector3(.006,.005,.005),STRAP)
		for j in 12:
			_cords.append(_stick(self,Vector3.ZERO,Vector3.UP,.0032,HEMP))


func _pull(t: float) -> void:
	if _last_tie==t:
		return
	_last_tie = t
	var pinch := smoothstep(.24,.58,t)
	_body.set_shader_parameter("pinch",pinch)
	var lock := smoothstep(.63,.755,t)
	_toggle.position = Vector3(0.,.221+.049*pinch,.145-.047*pinch-.042*lock)
	_toggle.rotation.z = -.13+.17*pinch-.26*lock
	var relax := smoothstep(.61,.77,t)
	var fall := smoothstep(.75,.87,t)
	for i in 2:
		var side := 2.*i-1.
		var start := _toggle.transform*Vector3(.018*side,0,.015)
		var end := Vector3(side*.067,.159,.165)
		end = end.lerp(Vector3(side*.242,.272,.211),pinch)
		end = end.lerp(Vector3(side*.07,.237,.128),relax)
		end = end.lerp(Vector3(side*.091,.078,.134),fall)
		_pins[i].position = end
		var last := start
		for j in 12:
			var u := (j+1.)/12.
			var p := start.lerp(end,u)
			# Cord falls forward over the shoulder of the pouch on release.
			var sag := Vector3(side*.071*relax,-.014+.076*(-relax+fall),.087*relax)
			p += sin(PI*u)*sag
			_span(_cords[i*12+j],last,p)
			last = p


func _roll() -> void:
	# A short, tightly rolled child's shawl with a woven diamond border.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 41:
		var u := i/40.
		for j in 41:
			var a := TAU*j/40.
			var r := .052+.002*cos(5.*a+2.*u)+.0011*sin(11.*a+8.*u)-.0018*cos(4.*PI*u)
			var x := .164*(u-.5)+.0016*sin(7.*a+u)
			s.set_uv(Vector2(u,float(j)/40.))
			s.add_vertex(Vector3(x,r*cos(a),r*sin(a)))
			if i and j:
				_join(s,i*41+j,41)
	s.generate_normals()
	var fabric := ShaderMaterial.new()
	fabric.shader = Shader.new()
	fabric.shader.code = WOOL
	_part(_shawl,s.commit(),fabric)
	for side: float in [-1.,1.]:
		var layers := SurfaceTool.new()
		layers.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 177:
			var a := j*TAU/32.
			var r := .00865*j/32.
			var base := Vector3(.081*side,0,0)
			for k in 3:
				var d := r+.005*k
				var c := .27 if k!=1 else .61
				layers.set_color(Color(c,c*.82,c*.56))
				layers.add_vertex(base+Vector3(.003*side*(k%2),d*cos(a),d*sin(a)))
				if k and j:
					_join(layers,j*3+k,3)
		layers.generate_normals()
		var spiral := StandardMaterial3D.new()
		spiral.vertex_color_use_as_albedo = true
		spiral.roughness = 1.
		spiral.cull_mode = BaseMaterial3D.CULL_DISABLED
		_part(_shawl,layers.commit(),spiral)
	for j in 22:
		var x := (j-10.5)*.0073
		var col := SLATE if j in [2,3,18,19] else SEAM
		_stick(_shawl,Vector3(x,.017,.047),Vector3(x+.002*sin(j),-.016+.006*sin(j*5.),.061),
				.0025,col)


func _enamel() -> void:
	var mug := Props.place(_cup,"mug",Vector3(.0025,0,-.0026),-PI*.5)
	if mug==null:
		var maker := Tin.Ware.new()
		maker._place(_cup,"StockCup",Vector3.ZERO,16.,maker.tin)
		mug = _cup.get_node("StockCup")
		mug.scale = Vector3.ONE*.818
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = Garden.ENAMEL
	mug.material_override = paint
	mug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func wear(on: bool) -> void:
	_on_back = on
	_worn.visible = on
	_loose.visible = not on
	if on:
		_hands(false,false)
		_cup.hide()
		_shawl.hide()


func _hands(left: bool, right: bool) -> void:
	_mirror.visible = left
	_right.wrist.visible = right
	_right.sleeve.visible = right


var _response108 := .0


func sample(blanket: float, cup: float, tie: float, still: bool) -> void:
	_response108=.0 if still else .006
	_pull(tie)
	var inside := tie>=.69 or _on_back
	_shawl.visible = not inside
	_cup.visible = not inside
	if inside and (_on_back or tie>=1.):
		_hands(false,false)
		return
	var rolling := blanket>0. and blanket<1.
	var taking := cup>0. and cup<1.
	var tying := tie>0. and tie<1.
	_hands(rolling or tying,rolling or taking or tying)
	_pack_shawl(blanket,rolling,still)
	_pack_cup(cup,taking,still)
	if tying:
		_draw(tie)
	if rolling or tying:
		Hand.pair109(_left,_right)


func _arc(t: float, still: bool) -> float:
	if still:
		return t
	return t*t


func _pack_shawl(t: float, rolling: bool, still: bool) -> void:
	var lift := smoothstep(.22,.411,t)
	var over := smoothstep(.374,.558,t)
	var dip := smoothstep(.553,.632,t)
	var release := smoothstep(.583,.712,t)
	var drop := _arc(clampf((t-.635)/.062,0.,1.),still)
	var roll := SHAWL.lerp(Vector3(0.,SHAWL.y,0.),over)
	roll.y += .286*lift-.053*dip
	_shawl.position = roll-Vector3.UP*(.221*drop)
	_shawl.scale.y = 1.-.12*smoothstep(.645,.711,t)
	if not still:
		_shawl.rotation.x = -.15*sin(over*PI)
		_shawl.position.y += .007*sin(PI*smoothstep(.697,.766,t))
	if rolling:
		var retreat := 1.-Hand.lag108(t,.0,.206,_response108)+Hand.lag108(t,.711,1.,_response108)
		var open := 1.-smoothstep(.122,.224,t)+release
		_cradle(_right,roll,retreat,open)
		_cradle(_left,Vector3(-roll.x,roll.y,roll.z),retreat,open)


func _cradle(arm: Hand, center: Vector3, retreat: float, open: float) -> void:
	# Work in right-hand coordinates. Each joint points around the rolled
	# edge, using the native length of the child's finger rather than scaling.
	var wrist := arm.wrist
	wrist.basis = Basis(Vector3.BACK,-PI*.5+.29*open)
	var offset := Vector3(.038,.032,.012)*open+Vector3(.191,-.043,.576)*retreat
	offset.y += .071*sin(PI*retreat)
	wrist.position = center+offset+Vector3(.096,0.,.074)
	for digit in 5:
		var axis := wrist.basis
		var p: Vector3 = wrist.position-center-offset+axis*(Hand.BASE[digit]*.001)
		for j in 3:
			var goal: Vector3
			var normal: Vector3
			if digit==4:
				goal = [Vector3(.078,.043,.039),Vector3(.055,.052,.031),Vector3(.036,.057,.02)][j]
				goal += Vector3(0.,.052,.019)*open
				normal = Vector3(.38,1.,.17)
			else:
				var height := .026-.017*digit
				goal = [Vector3(.09,height,-.025),Vector3(.076,height,-.051),
						Vector3(.055,height,-.058)][j]
				goal += Vector3(.058,.019,0.)*open
				normal = Vector3(1.,height*6.,-.48)
			var look := p.direction_to(goal)
			var aim := Basis.looking_at(look,normal)
			wrist.set_bone_pose_rotation(1+digit*3+j,(axis.inverse()*aim).get_rotation_quaternion())
			axis = aim
			p += look*Hand.LENGTH[digit][j]*.001
	# The rolled shawl is 164 mm across. Use a rounded contact at
	# this end, keeping the soft roll independent of the cord grip.
	var local := wrist.transform.affine_inverse()
	var rim := center+Vector3(.044,_shawl.position.y-center.y,.0)
	arm.touch_body109(local*rim,Vector3(.041,.052*_shawl.scale.y,.052),
			1.-open,true,local.basis)
	arm.aim_sleeve(wrist.position+Vector3(.156,-.095,.497))


func _pack_cup(t: float, taking: bool, still: bool) -> void:
	var rise := smoothstep(.22,.396,t)
	var over := smoothstep(.35,.557,t)
	var dip := smoothstep(.539,.647,t)
	var drop := _arc(clampf((t-.635)/.048,0.,1.),still)
	var grip := MUG.lerp(Vector3(-.02,MUG.y,.01),over)
	grip.y += .326*rise-.103*dip
	_cup.position = grip-Vector3.UP*(.119*drop)
	if not still:
		_cup.rotation.z = .077*sin(over*PI)-.041*sin(PI*smoothstep(.683,.75,t))
	if taking:
		var retreat := 1.-Hand.lag108(t,.0,.185,_response108)+Hand.lag108(t,.7,.993,_response108)
		var release := 1.-smoothstep(.152,.226,t)+smoothstep(.589,.704,t)
		var approach := Vector3(.249,.005,.541)*retreat
		approach.y += .049*sin(PI*retreat)
		_grab(_right,grip+approach,_cup.basis,Vector3(.073,.044,0.),release)


func _grab(arm: Hand, at: Vector3, turn: Basis, local: Vector3, release: float) -> void:
	var wrist := arm.wrist
	wrist.basis = turn*Basis(Vector3.BACK,-PI*.5+.34*release)
	wrist.position = at+turn*(local+Vector3(.025,0.,.066))+Vector3(.045,.049,.052)*release
	arm.pose(Vector4(.89,.93,.92,.89)*(1.-.86*release),.43-.29*release,.39*release)
	arm.touch_axis(wrist.transform.affine_inverse()*(at+turn*local),
			wrist.basis.inverse()*turn.y,.006,1.-release)
	arm.aim_sleeve(wrist.position+Vector3(.153,-.072,.487))


func _draw(t: float) -> void:
	var retreat := 1.-Hand.lag108(t,.0,.21,_response108)+Hand.lag108(t,.792,1.,_response108)
	var release := 1.-smoothstep(.15,.24,t)+smoothstep(.732,.823,t)
	var hand := _pins[1].position
	# Release the two ends against the wooden stop and let them hang.
	if t>.757:
		hand = Vector3(.07,.237,.128)
	hand += Vector3(.29,-.036,.597)*retreat
	hand.y += .055*sin(PI*retreat)
	_grab(_right,hand,Basis.IDENTITY,Vector3.ZERO,release)
	_grab(_left,hand,Basis.IDENTITY,Vector3.ZERO,release)
