extends Node3D
## A fictional bivouac. K. S. Tikhonenkov recalls a woman in a faded shawl,
## a girl of eight and the forest shelters around Vorki in October 1942.
## No one here is a target, a source of noise or a new piece of cover.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const Studies := preload("res://src/rendering/study_props.gd")
const FOCUS := Vector3(17.68, 1.01, -137.92)
const BARK := Color(.115,.093,.069,.22)
const SPLIT := Color(.359,.294,.206,.28)
const SACK := Color(.303,.241,.179,.62)
const CORD := Color(.432,.31,.217,.65)
const THREAD := Color(.162,.091,.069,.64)
const POT := Color(.124,.115,.103,.51)
const LAMP := Vector3(-.72,.24,.71)
var _tools := Joinery.new()
var _seed := RandomNumberGenerator.new()
var _pair := Travellers.new()
var _glow := OmniLight3D.new()


func attach(level: Node3D) -> void:
	name = "RoadRefuge"
	position = Vector3(18,0,-138)
	rotation.y = atan2(-4.,1.)
	level.add_child(self)
	var quality := GameState.graphics_quality()
	_seed.seed = 721110
	_tools.prepare(quality)
	_tools.begin()
	_shelter()
	_belongings()
	_tools.end(self,"PolesAndParcels")
	_brush(quality)
	_pair.name = "Travellers"
	add_child(_pair)
	_pair.sit(quality)
	_light()
	Studies.contact(self,"BeddedGrass",Vector3(.0,.004,-.33),Vector2(3.13,3.54))
	Studies.contact(self,"Feet",Vector3(.0,.004,.358),Vector2(1.13,.91))
	for piece in find_children("*","MeshInstance3D",true,false):
		piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		piece.visibility_range_end = 63.
		piece.visibility_range_end_margin = 3.
	pose(0.)


var _mouth_clock := .0


func pose(seconds: float, alarm := 0., exchange := -1.) -> void:
	_mouth_clock = seconds
	_pair.listen(seconds,alarm,exchange)
	preload("res://src/rendering/performance84.gd").stage(_pair._eyes,seconds,-.16,.41+.52*alarm,.52,.57)
	preload("res://src/rendering/performance84.gd").stage(_pair._skin,seconds,-.09,.48+.41*alarm,.72,1.71)
	_glow.light_energy = .46+.022*sin(seconds*2.7)+.009*sin(seconds*6.79)


func talk(girl: float, mother: float) -> void:
	_pair._eyes.set_shader_parameter("speech",clampf(girl,.0,1.))
	_pair._skin.set_shader_parameter("speech",clampf(mother,.0,1.))
	preload("res://src/rendering/performance84.gd").shape(self,_pair._eyes,girl,&"speech",_mouth_clock)
	preload("res://src/rendering/performance84.gd").shape(self,_pair._skin,mother,&"speech",_mouth_clock)


func _rand(a: float,b: float) -> float:
	return _seed.randf_range(a,b)


func _stick(a: Vector3,b: Vector3,r: float) -> void:
	var mid := a.lerp(b,.55)+Vector3(_rand(-.045,.045),.029,_rand(-.034,.034))
	_tools.tube(a,mid,r,BARK,.86*r,9)
	_tools.tube(mid,b,.89*r,BARK,.69*r,9)
	for j in 3:
		var root := mid.lerp(b,_rand(.11,.87))
		var end := root+Vector3(_rand(-.08,.08),_rand(.03,.125),_rand(-.043,.056))
		_tools.tube(root,end,.43*r,BARK,r*.18,6)
		_tools.tube(end,end+Vector3.UP*.003,r*.18,SPLIT,-1.,6)


func _shelter() -> void:
	# Two forked uprights, a ridge pole and a bed of branches on either side.
	for i in 2:
		var foot := Vector3(.026-.103*i,-.058,-1.99+2.32*i)
		if i==0:
			_stick(foot,foot+Vector3(.1,2.1,0),.087)
			_stick(foot+Vector3(.066,1.58,.015),foot+Vector3(-.162,2.165,.04),.048)
		else:
			for side: float in [-1,1]:
				_stick(Vector3(side*1.64,-.025,.49),Vector3(-.165*side,2.104,.32+.04*side),.073)
		for j in 7:
			var to := Vector3(0,1.836+.017*j,foot.z)
			_tools.tube(to+Vector3(-.125,.03,.096),to+Vector3(.132,.01,.095),.012,CORD,.012,6)
	_stick(Vector3(.023,1.84,-2.31),Vector3(.0,1.97,.794),.073)
	for side: float in [-1,1]:
		for i in 7:
			var z := -1.96+.356*i
			var foot := Vector3(side*_rand(1.43,1.89),-.025,z)
			_stick(foot,Vector3(_rand(-.07,.05),1.868+.018*i,z+.02),_rand(.024,.043))
		for j in 5:
			var f := j*.2+.032
			_stick(Vector3((1.-f)*side*1.66,1.87*f,-2.16),Vector3((1.-f)*side*1.79,1.91*f,.61),.028)
	for i in 12:
		var x := _rand(-1.5,1.5)
		_stick(Vector3(x,0,-2.1),Vector3(.03,1.79,-2.),.031)
	# A fallen trunk propped on scraps of wood makes a low seat.
	for x in [-.53,.52]:
		var base := Vector3(x,.086,-.072)
		_tools.tube(base-Vector3.BACK*.23,base+Vector3.BACK*.208,.086,BARK)
	_tools.tube(Vector3(-.81,.294,-.055),Vector3(.784,.294,-.055),.138,BARK,.126,25)
	for i in 20:
		var a := i*TAU/20.
		var r := Vector3(.0,.128*sin(a),.128*cos(a))
		_tools.tube(Vector3(-.81,.294,-.055)+r,Vector3(.784,.294,-.055)+r*.942,
				.013,BARK.lightened(.009*(i%4)),.009,6)


func _brush(quality: int) -> void:
	# Layer drooping spruce boughs over the crossed saplings. Each twig
	# below splits into sprays. The frayed edge is actual geometry.
	_tools.begin()
	var rows := 7 if quality>0 else 5
	var ranks := 11 if quality>0 else 8
	for side: float in [-1,1]:
		for i in ranks:
			for j in rows:
				var rank := (float(i)+_rand(-.42,.51))/ranks
				var z := lerpf(-2.024,.68,rank)
				var h := (float(j)+_rand(-.29,.19))/rows
				var x := (1.-h)*side*1.82
				var foot := Vector3(x,1.956*h,z)
				var start := foot+Vector3(-.41*side,.49,_rand(-.18,.18))
				var end := foot+Vector3(.36*side,-.41,_rand(-.04,.16))
				if j==rows-1:
					start.y -= .148
				_frond(start,end,Vector3.BACK)
	for i in ranks:
		for j in rows:
			var x := lerpf(-1.31,1.32,i/float(ranks-1))
			var a := Vector3(x,.342+j*.2,-2.093)
			a.x *= (1.-.45*a.y)
			_frond(a,a+Vector3(x*.23,-.683,.142),Vector3.RIGHT)
	for j in 24:
		var side := 1. if j%2==0 else -1.
		var start := Vector3(_rand(.91,1.47)*side,.013,_rand(-1.44,.2))
		_frond(start,start+Vector3(.067*side,.039,.672),Vector3.RIGHT)
	_tools.end(self,"Spruce")


func _frond(start: Vector3,end: Vector3,across: Vector3) -> void:
	var dark := Color(.084,.092,.063,.76).lightened(_rand(.0,.043))
	var fwd := end-start
	var splay := fwd.cross(across).normalized()
	_tools.tube(start,end,.014,BARK,.003,6)
	var stems := 9 if _tools.fine else 6
	for i in stems:
		var u := float(i)/stems
		var p := start+fwd*u
		for side: float in [-1.,1.]:
			var span := across*_rand(.17,.359)*side*sqrt(1.-u)
			var q := p+span+fwd*.195+splay*_rand(-.061,.079)-Vector3.UP*.044
			var d := fwd.normalized()*.065
			_tools.face(p,p+d,q+d*.27,q,dark)
			for k in 4:
				var root := p.lerp(q,k*.24)
				var tip := root+(q-p)*.49+d*_rand(.24,1.37)+splay*_rand(-.061,.044)
				_tools.face(root-d*.32,root+d*.45,tip+d*.12,tip-d*.07,
						dark.lightened(_rand(.0,.046)))

func _belongings() -> void:
	for i in 3:
		var c: Vector3 = [Vector3(.833,.166,.25),Vector3(-.72,.181,-.39),Vector3(.61,.2,-.63)][i]
		var r := Vector3(.247,.178,.232)
		var cloth := SACK.lightened(.052*i)
		_tools.egg(c,r,cloth)
		for j in 17:
			var a := j*TAU/17.
			var out := Vector3(sin(a),0,cos(a))
			var bottom := c+out*.208+Vector3.UP*.071
			var tie := c+out*.023+Vector3.UP*.246
			_tools.tube(bottom,tie,.052,cloth.darkened(.03*(j%3)),.016,7)
		_tools.egg(c+Vector3.UP*.236,Vector3(.065,.037,.052),THREAD)
		for side: float in [-1,1]:
			_tools.egg(c+Vector3(side*.067,.269,.004),Vector3(.087,.029,.036),cloth,Vector3(.0,.11,.5*side))
		for j in 2:
			var k := Vector3.ZERO
			for n in 14:
				var a := n*PI/13.
				var next := c+Vector3((2*j-1)*.063*cos(a),.25*cos(a),.238*sin(a))
				if n>0:
					_tools.tube(k,next,.007,THREAD,-1.,6)
				k = next
		Studies.contact(self,"Bundle",c*Vector3(1.,0.,1.),Vector2(.59,.55))
	var jar := Vector3(.53,.097,.638)
	_tools.egg(jar,Vector3(.13,.135,.13),POT)
	_tools.tube(jar+Vector3.UP*.095,jar+Vector3.UP*.132,.079,POT,.102)
	_tools.tube(jar+Vector3.UP*.132,jar+Vector3.UP*.133,.089,Color(.012,.009,.009))
	var spoon := jar+Vector3(-.12,.025,.113)
	_tools.egg(spoon,Vector3(.036,.024,.054),SPLIT,Vector3(.78,0,0))
	_tools.tube(spoon,spoon+Vector3(.01,-.11,.203),.007,SPLIT,.011)
	for i in 3:
		var at := LAMP+Vector3(-.093*i+.093,-.159,.0)
		_tools.tube(at-Vector3.BACK*.192,at+Vector3.BACK*.16,.081,BARK,.073)
	_tools.box(LAMP-Vector3.UP*.052,Vector3(.292,.078,.304),SPLIT)
	if Studies.enabled():
		Studies.place(self,"mug",Vector3(.253,.011,.64),.8)
		Studies.place(self,"bowl",Vector3(-.349,.01,.76),-.7)
		Studies.place(self,"can",Vector3(-1.064,.0,.20),.22,.81)


func _light() -> void:
	# A stub of candle in a shallow tin, shielded on the road side.
	_tools.begin()
	_tools.tube(LAMP,LAMP+Vector3.UP*.051,.072,POT,.077,24)
	_tools.tube(LAMP+Vector3.UP*.045,LAMP+Vector3.UP*.105,.021,CORD)
	_tools.tube(LAMP+Vector3.UP*.103,LAMP+Vector3.UP*.12,.003,BARK)
	_tools.box(LAMP+Vector3(-.097,.114,.036),Vector3(.021,.263,.173),BARK,Basis(Vector3.UP,.27))
	_tools.box(LAMP+Vector3(-.068,.081,.099),Vector3(.081,.185,.021),BARK,Basis(Vector3.UP,-.31))
	_tools.end(self,"ScreenedTin")
	var wick := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = .013
	shape.height = .052
	var wax := StandardMaterial3D.new()
	wax.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wax.albedo_color = Color(1.,.817,.53)
	wick.mesh = shape
	wick.material_override = wax
	wick.position = LAMP+Vector3.UP*.143
	add_child(wick)
	_glow.position = LAMP+Vector3(.114,.242,-.019)
	_glow.omni_range = 2.28
	_glow.omni_attenuation = .79
	_glow.light_size = .086
	_glow.light_color = Color(.992,.824,.652)
	_glow.light_specular = .11
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 20.
	_glow.distance_fade_length = 7.
	add_child(_glow)


# Reuse the game's animated portraits and textile construction. The pair
# sit on the same trunk. Both lean from the waist, leaving their feet still.
class Travellers extends "res://src/rendering/camp_mother.gd":
	# Keep hands and neck separate from the .32 headscarf binding in WEAVE.
	const SKIN := Color(.434,.288,.175,.12)
	const DRESS := Color(.362,.298,.188,.62)
	const WORK := Color(.23,.193,.162,.26)
	const PLAIN := Color(.415,.374,.296,.26)
	const WOOL := Color(.109,.098,.072,.35)
	const ADULT86 := [Vector4(.552,.151,.131,.03),Vector4(.471,.193,.25,.136),
			Vector4(.389,.193,.14,.334),Vector4(.308,.193,.134,.34),
			Vector4(.226,.192,.131,.344),Vector4(.145,.193,.107,.345)]
	const GIRL86 := [Vector4(.552,.11,.131,.066),Vector4(.496,.138,.162,.117),
			Vector4(.44,.141,.174,.151),Vector4(.383,.141,.139,.29),
			Vector4(.327,.14,.131,.299),Vector4(.271,.141,.107,.30)]
	const ROAD86 := [Vector4(.146,.167,.136,.004),Vector4(.104,.173,.147,.014),
			Vector4(.062,.178,.161,.024),Vector4(.02,.192,.179,.042),
			Vector4(-.022,.192,.216,.074),Vector4(-.064,.162,.213,.08)]
	var _child86 := Fabric86.new()
	var _small86 := ShaderMaterial.new()

	var _embrace := Node3D.new()
	var _clasp := Node3D.new()
	var _mother_hand106: ShaderMaterial
	var _upper_pads109 := PackedVector4Array()
	var _lower_pads109 := PackedVector4Array()
	const WRIST109 := Vector3(-.089,.125,.331)
	const COVER109 := Vector3(.081,.093,.313)
	const REST109 := Vector3(.347,.251,.123)
	const ARM109 := Vector3(.217,.275,.211)
	var _bows: Array[Node3D] = []
	var _locks: MeshInstance3D
	const ELBOW := Vector3(-.355,.159,.165)
	const NEAR_SHOULDER := Vector3(-.047,.434,-.009)
	var _near_seam := NEAR_SHOULDER

	func sit(quality: int) -> void:
		# Only the two face rigs are shared here, not the serving and
		# walking pivots allocated by the original camp performance.
		for unused in [_upper_sleeve,_forearm,_spoon,_food,_cuff,_hand,_travellers,_wave,_skirt]:
			unused.free()
		_fine = quality>0
		_thread.shader = Shader.new()
		_thread.shader.code = WEAVE
		add_child(_body)
		_body.add_child(_head)
		_body.add_child(_little)
		_face_mesh(_head,_skin,FACE_ADULT,0,"refuge_mother")
		_face_mesh(_little,_eyes,FACE,3,"refuge_daughter")
		_eyes.set_shader_parameter(&"growth100",.24)
		_kerchief()
		_braids()
		_begin()
		_legs(Vector3(-.176,0,.0),false)
		_end(self)
		var hems := Shader.new()
		hems.code = WEAVE.replace("/* panel uniforms */","""
uniform bool small86;
""").replace("/* panel deformation */","""
	if(abs(COLOR.a-(small86?.62:.27))<.005){
		vec2 at86=small86?vec2(.183,.30):vec2(-.176,.345);
		float z86=mix(at86.y,small86?.066:.03,smoothstep(.391,.54,VERTEX.y));
		float v86=(.552-VERTEX.y)/(small86?.281:.407);
		VERTEX+=skirt86(atan(VERTEX.x-at86.x,VERTEX.z-z86),v86);
		float w86=(small86?.141:.193)*.487*sign(VERTEX.x-at86.x);
		vec3 ankle86=vec3(at86.x+w86,small86?.182:.068,at86.y);
		vec3 knee86=vec3(ankle86.x,.349,at86.y);
		VERTEX+=contact86(VERTEX,ankle86,knee86,small86?.054:.072);
		if(!small86){
			vec3 leather86=ankle86+vec3(.0,.073,.034);
			VERTEX+=contact86(VERTEX,leather86,leather86,.095);
		}
	}
""")
		_wool.shader = hems
		(get_child(-1) as MeshInstance3D).material_override = _wool
		_begin()
		_legs(Vector3(.183,0,.036),true)
		_end(self)
		_small86.shader = hems
		_small86.set_shader_parameter(&"small86",true)
		(get_child(-1) as MeshInstance3D).material_override = _small86
		_begin()
		_jackets()
		_gesture()
		_end(_body)

	func _road_cloth(t: float, still: bool) -> void:
		for i in 2:
			var panel := _child86 if i else _dress86
			var mat := _small86 if i else _wool
			var x := .183 if i else -.176
			var z := .30 if i else .345
			panel.tube(GIRL86 if i else ADULT86,x)
			panel.clear_contacts()
			for s: float in [-1.,1.]:
				var leg := x+(.141 if i else .193)*.487*s
				panel.capsule(Vector3(leg,.182 if i else .068,z),Vector3(leg,.349,z),.055 if i else .072)
				if not i:
					var shoe := Vector3(leg,.141,z+.034)
					panel.capsule(shoe,shoe,.098)
			panel.advance(t,Transform3D(global_basis,_body.global_position),still,.78 if i else .61,.022)
			mat.set_shader_parameter(&"shell86",panel.shift)
		_coat86.tube(ROAD86,-.174)
		_coat86.clear_contacts()
		_coat86.capsule(Vector3(-.174,-.019,.003),Vector3(-.174,.149,.004),.133)
		_coat86.advance(t,_body.global_transform,still,.61,.018)
		_jacket.set_shader_parameter(&"shell86",_coat86.shift)
		_scarf86.strip(Vector3(-.356,.49,.096),Vector3(-.192,.49,.203),
				Vector3(-.283,.201,.159),Vector3(-.25,.201,.177),Vector3(-.005,0,.011))
		_scarf86.clear_contacts()
		_scarf86.capsule(Vector3(-.174,.171,.002),Vector3(-.174,.412,.004),.161)
		_scarf86.advance(t,_body.global_transform,still,1.38,.029)
		_jacket.set_shader_parameter(&"sash86",_scarf86.shift)

	func _legs(at: Vector3,small: bool) -> void:
		var width := .141 if small else .193
		var knee := .264 if small else .345
		var ankle := .143 if small else .017
		var c := DRESS if small else SKIRT
		_form([[ankle+.128,width,.107,knee],[ankle+.17,width*.99,.129,knee],
				[.393,width,.14,knee-.011],[.426,width,knee*.62,knee*.45],
				[.466,width,knee*.75,knee*.41],[.509,width*.97,knee*.53,knee*.26],
				[.552,width*.78,.131,.03]],c,1.52,46,at)
		for side: float in [-1,1]:
			var p := at+Vector3(side*width*.487,ankle,knee)
			var top := .209 if small else .316
			var r := .036 if small else .044
			_form([[.04,r,r,.021],[top*.33,r*.92,r,.017],[top*.5,r*1.04,r*1.1,.008],
					[top*.68,r*1.18,r*1.34,.0],[top*.86,r*1.24,r*1.27,-.004],
					[top,r*1.23,r*1.21,.002]],WOOL,.41,24,p)
			var shoe := Vector3(.047,.036,.087) if small else Vector3(.072,.058,.141)
			var sole := Basis(Vector3.UP,.14*side)
			_form([[.0,shoe.x*.9,shoe.z*.99,.064],[.011,shoe.x,shoe.z,.065],
					[.018,shoe.x,shoe.z,.065]],HAIR,0.,28,p,sole)
			_form([[.016,shoe.x*.94,shoe.z,.065],[.04,shoe.x*.96,shoe.z*.97,.063],
					[.06,shoe.x*.92,shoe.z*.9,.061],[.079,shoe.x*.82,shoe.z*.62,.039],
					[.114,shoe.x*.81,shoe.z*.53,.023],[.157,shoe.x*.856,shoe.z*.51,.012]],
					BOOT,.13,28,p,sole)
			if not small:
				var toe := p+Vector3(side*.025,.077,.188)
				_oval(toe,Vector3(.024,.014,.017),SEAM)
				for i in 4:
					_rod(toe+Vector3(i*.01-.018,.011,-.009),toe+Vector3(i*.01-.021,.001,.012),.0025,PLAIN)
				for i in 4:
					var v := p+Vector3(0,.118+i*.009,.091-i*.004)
					_rod(v+Vector3(-.032,0,0),v+Vector3(.032,.009,0),.003,WORK)

	func _braids() -> void:
		_locks = Hair.new().stage(_little,Hair.Style.ROAD,HAIR,_fine)
		for s: float in [-1.,1.]:
			var knot := Node3D.new()
			_little.add_child(knot)
			_bows.append(knot)
			_begin()
			_oval(Vector3(.095*s,-.202,-.113),Vector3(.023,.011,.032),PLAIN)
			_end(knot)

	func _jackets() -> void:
		# Quilted work jacket, unbuttoned at the neck. A split seam exposes
		# the pale batting near the elbow.
		var base := Vector3(-.174,0,0)
		_form([[-.064,.162,.213,.08],[-.032,.191,.225,.083],[.012,.196,.181,.045],
				[.052,.179,.162,.026],[.146,.167,.136,.004],[.255,.158,.138,.004],
				[.346,.161,.132,.014],[.439,.182,.128,.016],[.487,.169,.103,.015],
				[.542,.067,.067,.017]],WORK,1.42,48,base)
		for j in 12:
			var a := j*.275-1.511
			var top := base+Vector3(.177*sin(a),.456,.123*cos(a)+.012)
			var hem := base+Vector3(.181*sin(a),.066,.153*cos(a)+.022)
			_curved(hem,top,Vector3(-.003*sin(a),.0,-.003),.003,SEAM,.0026)
		for j in 5:
			var p := base+Vector3(.016,.076+.076*j,.182-.011*j)
			_oval(p,Vector3(.014,.014,.006),BOOT)
		_form([[.431,.073,.069,.014],[.498,.053,.054,.029],[.542,.031,.034,.033]],SKIN,0.,30,base)
		_oval(base+Vector3(0,.496,.031),Vector3(.178,.068,.15),SHAWL)
		# A faded woven point hangs below the knot. Thin concentric folds
		# keep the cloth close to the underlying quilted panels.
		var edge := base+Vector3(-.092,.0,.137)
		_form([[.216,.006,.003,.018],[.242,.039,.011,.029],[.333,.073,.018,.024],
				[.408,.087,.019,.015],[.474,.102,.018,.012],[.501,.092,.019,.012]],
				SHAWL,.91,38,edge,Basis(Vector3.UP,-.54))
		for j in 15:
			var u := (float(j)-7.)/7.
			var a := edge+Vector3(.07*u,.232+.094*absf(u),.037+.038*u)
			_curved(a,a+Vector3(.009,.007*sin(j)-.038,.001),Vector3(-.006,.002,.003),.003,SHAWL,.001,4)
		_oval(base+Vector3(-.112,.141,.132),Vector3(.056,.05,.008),JACKET,Vector3(.127,-.413,.3))
		for j in 12:
			var k := j*TAU/12.
			var seam := base+Vector3(-.112+.049*sin(k),.141+.042*cos(k),.142+.02*sin(k))
			_rod(seam,seam+Vector3(.006,.009,.004),.0014,PLAIN)
		var girl := Vector3(.185,0,.052)
		_form([[-.047,.139,.147,.085],[.056,.124,.113,.048],[.239,.119,.096,.018],
				[.319,.139,.107,.013],[.365,.126,.083,.0],[.416,.059,.059,.0]],DRESS,1.23,36,girl)
		_form([[-.024,.053,.054,.014],[.004,.036,.035,.02],[.025,.023,.024,.022]],SKIN,0.,24,girl+Vector3(0,.399,.0),Basis(Vector3.BACK,.173))
		_oval(girl+Vector3(-.013,.388,.023),Vector3(.128,.051,.118),PLAIN)
		for i in 3:
			_oval(girl+Vector3(-.015,.143+.066*i,.138-i*.005),Vector3(.011,.011,.005),BOOT)

	# Palm-local paths, +X on the thumb side of a right hand.
	# Follow the curve of the shoulder more closely than the hands below.
	static func resting_path93(i: int, side: float, shoulder: bool) -> Array:
		var wrap := 1. if shoulder else .0
		if i==4:
			return [Vector3(.021*side,0,.011),Vector3(.041*side,-.003,.034),
					Vector3(.052*side,-.012,.055),Vector3((.052-.004*wrap)*side,-.025-.004*wrap,.073)]
		var x := (1.5-i)*.017*side
		var root := Vector3(x,.001-.00042*i*i,.062-.001*i)
		var reach: float = [.077,.084,.077,.064][i]
		var fan := x*(.134-.048*wrap)
		var dip := .009+.002*i+.014*wrap
		return [root,root+Vector3(fan*.69,.003-.00044*i-.003*wrap,.45*reach),
				root+Vector3(fan,-.17*dip-.004*wrap,.764*reach),
				root+Vector3(fan*1.08,-dip,reach-.007*wrap)]

	static func sleeve107(side: float) -> RefCounted:
		# Opposite child forearm. The palm chart reverses the sleeve sign.
		var elbow := Vector3(.168+.116*side,.094,.142)
		var wrist := Vector3(.114+.041*side,.069+.014*side,.284)
		return preload("res://src/rendering/support107.gd").new(elbow,wrist+elbow.direction_to(wrist)*.002,.047)

	func _palm(p: Vector3,towards: Vector3,small: bool,side: float,shoulder := false) -> void:
		var d := p.direction_to(towards)
		var dorsal := Vector3(.66,.27,.68) if shoulder else Vector3.UP
		var x := dorsal.cross(d).normalized()
		var b := Basis(x,d.cross(x),d)
		var k := .77 if small else 1.
		# Same cross sections and winding as _form with a quarter turn.
		# +b.y is the back, +b.z toward the nails. Flip UV on left only.
		const ROWS := [Vector3(-.019,.024,.021),Vector3(.004,.032,.021),Vector3(.034,.039,.021),
				Vector3(.048,.041,.016)]
		var count := 24 if _fine else 17
		var rim := PackedVector3Array()
		_st.set_color(SKIN)
		for row: Vector3 in ROWS:
			_st.set_uv2(Vector2(inverse_lerp(ROWS[0].x,ROWS[-1].x,row.x),-1.))
			for i in count:
				var a := TAU*i/count
				var chart := Vector2(sin(a),-cos(a))
				_st.set_uv(Vector2(chart.x*side,chart.y))
				var local := Vector3(chart.x*row.y,chart.y*row.z,row.x)
				# The heel fills the arc between the wrist crease and
				# the first metacarpal, fading before the finger web.
				var saddle := smoothstep(.08,.83,chart.x*side)*(1.-smoothstep(.0,.54,chart.y))
				var belly := smoothstep(-.018,.012,row.x)*(1.-smoothstep(.032,.051,row.x))
				local+=Vector3(.0051*side,-.0046,.0014)*saddle*belly
				var point := p+b*local*k
				if row==ROWS[-1]: rim.append(point)
				_st.add_vertex(point)
			if row.x>ROWS[0].x:
				_skin_ring(count)
			_first+=count
		var support := sleeve107(side) if small else null
		var paths := []
		var widths := PackedFloat32Array()
		for i in 5:
			var path := resting_path93(i,side,shoulder)
			for j in path.size():
				path[j] = p+b*path[j]*k
			var radius := .012 if i==4 else .0098-i*.0004
			paths.append(path)
			widths.append(radius*k)
		var join := Costume.Body.seat108(paths,widths,support)
		if not shoulder and (not small or side<0.):
			# The child's upper hand is the one on camera right.
			var pads := PackedVector4Array()
			for i in 4:
				for j in [0,1,3]:
					var at: Vector3=paths[i][j]
					pads.append(Vector4(at.x,at.y,at.z,widths[i]*(1.-.091*j)))
			if small: _lower_pads109=pads
			else: _upper_pads109=pads
		var rim_at := _first-count
		_first+=Costume.Body.posed_hand108(_st,_first,paths,widths,b.y,b.x*side+.24*b.y,
				SKIN,_fine,side,support,join)
		for idx in Costume.Body.Knuckles.seam(rim,rim_at,join.roots,join.starts):
			_st.add_index(idx)

	static func shelter109() -> String:
		# Use the same coordinates on both sides of the cloth. The shell
		# has its own material, so other camp scenes pay no shader cost.
		return WEAVE.replace("/* panel uniforms */",
				'#include "res://src/rendering/shaders/refuge109.gdshaderinc"').replace(
				"weave_cover103=stage_contact103(VERTEX,NORMAL);","""
	shade109=.0;
#ifdef REFUGE_HANDS91
	if(abs(COLOR.a-.12)<.004 && abs(UV2.y)>.5) {
		if(adult109 && VERTEX.x>.143) shade109=shoulder109(VERTEX,NORMAL);
		else shade109=partner109(VERTEX,NORMAL);
	} else if(!adult109 && VERTEX.x>.15) shade109=cloth109(VERTEX);
#else
	if(VERTEX.x>.13) shade109=cloth109(VERTEX);
#endif
	weave_cover103=stage_contact103(VERTEX,NORMAL)+shade109;
""").replace("AO_LIGHT_AFFECT=.63;","AO_LIGHT_AFFECT=.63; ALBEDO*=1.-.34*shade109;")

	func _gesture() -> void:
		# The mother's left arm circles her daughter. Her other hand covers
		# the child's clasped hands, both lying on their knees.
		var shoulder := Vector3(-.317,.448,.026)
		var elbow := ELBOW
		var wrist := WRIST109
		# Both figures share the draw. Give each rib cage its own
		# centre and fit the sewn sleeve to the fixed hand contact.
		shoulder = Costume.Body.socket(Transform3D.IDENTITY,shoulder,wrist,.61,1.,null,-.174)
		_sleeve(shoulder,elbow,false)
		_end(_body)
		_jacket.shader = Shader.new()
		_jacket.shader.code = shelter109().replace("/* panel deformation */","""
	breath103(VERTEX,NORMAL);
	if(VERTEX.y<.146 && VERTEX.x<.028 && abs(COLOR.a-.26)<.006){
		VERTEX+=skirt86(atan(VERTEX.x+.174,VERTEX.z-.016),(.146-VERTEX.y)/.21);
	}else if(abs(COLOR.a-.56)<.006 && VERTEX.z>.085 && VERTEX.x<-.15 && VERTEX.y<.49){
		float d86=clamp((.49-VERTEX.y)/.29,.0,1.);
		vec2 u86=vec2(.5+(VERTEX.x+.269)/mix(.164,.033,d86),d86);
		VERTEX+=scarf86(u86,false);
		VERTEX+=contact86(VERTEX,vec3(-.174,.171,.002),vec3(-.174,.412,.004),.159);
	}
""")
		(_body.get_child(-1) as MeshInstance3D).material_override = _jacket
		_body.add_child(_clasp)
		_body.add_child(_embrace)
		# Only these last three surfaces need the atlas. Keep both of the
		# mother's sleeves on one material and reuse its maps for the child.
		_thread = ShaderMaterial.new()
		_thread.shader = Shader.new()
		_thread.shader.code = "#define REFUGE_HANDS91\n"+shelter109()
		preload("res://src/rendering/hand_maps91.gd").bind(_thread)
		_thread.set_shader_parameter(&"hand_age91",Portrait.AGE87[Portrait.Cast.MOTHER])
		_thread.set_shader_parameter(&"hand_seed91",float(Portrait.Cast.MOTHER))
		_mother_hand106 = _thread
		_begin()
		_st.set_uv(Vector2.ZERO)
		_sleeve(elbow,wrist,true)
		_palm(wrist,COVER109,false,1.)
		_oval(elbow+Vector3(-.032,.037,.054),Vector3(.024,.04,.019),SEAM)
		for j in 7:
			_oval(elbow+Vector3(-.033,.013+.008*j,.067),Vector3(.014,.008,.01),PLAIN)
		_end(_clasp)
		_begin()
		_st.set_uv(Vector2.ZERO)
		var left := Vector3(.393,.293,-.064)
		var grip := REST109
		_near_seam = Costume.Body.socket(Transform3D.IDENTITY,NEAR_SHOULDER,grip,.61,1.,null,-.174)
		_wrap_sleeve(_near_seam,left,grip-grip.direction_to(ARM109)*.011)
		_palm(grip,ARM109,false,-1.,true)
		_end(_embrace)
		_thread = _thread.duplicate()
		_thread.set_shader_parameter(&"hand_age91",Portrait.AGE87[Portrait.Cast.GIRL])
		_thread.set_shader_parameter(&"hand_seed91",float(Portrait.Cast.GIRL))
		_begin()
		_st.set_uv(Vector2.ZERO)
		for side: float in [-1.,1.]:
			var start := Vector3(.171+.103*side,.324,.09)
			var bend := Vector3(.168+.116*side,.094,.142)
			# Stack the girl's left hand on the right, with the mother's above.
			var end := Vector3(.114+.041*side,.069+.014*side,.284)
			start = Costume.Body.socket(Transform3D.IDENTITY,start,end,.42,1.,null,.185)
			_first += Costume.Bend.folded(_st,_first,start,bend,end,.046,PLAIN,_fine)
			_palm(end,Vector3(-.014,.072+.014*side,.331),true,-side)
		_mother_hand106.set_shader_parameter(&"adult109",true)
		_mother_hand106.set_shader_parameter(&"pads109",_lower_pads109)
		_thread.set_shader_parameter(&"pads109",_upper_pads109)

	func _turn_about(part: Node3D,pivot: Vector3,angles: Vector3) -> void:
		var rot := Basis.from_euler(angles)
		part.transform = Transform3D(rot,pivot-rot*pivot)

	func listen(t: float,alarm: float,exchange: float) -> void:
		alarm = Portrait.Acting.Mood.alarm(_skin,t,alarm)
		var strength := 0. if GameState.flag("reduce_motion") else 1.
		var lean := strength*sin(t*1.83)*(1.-alarm)
		var breath := Costume.Body.Air.breathe(_body,t,.71,.24+.61*alarm,.0,false,strength==.0,Costume.Body.Air.REFUGE)
		# Her mother turns away from the road, listens, then gives a small nod.
		var girl_air := Costume.Body.Air.breathe(_body,t,3.37,.23+.49*alarm,.0,true,strength==.0,Costume.Body.Air.DAUGHTER)
		var child := smoothstep(.0,.49,exchange)*(1.-smoothstep(4.67,6.36,exchange))
		var answer := smoothstep(.73,1.93,exchange)*(1.-smoothstep(5.38,6.78,exchange))
		var nod := smoothstep(3.03,3.47,exchange)*(1.-smoothstep(3.48,4.05,exchange))
		var pat := smoothstep(3.36,3.98,exchange)*(1.-smoothstep(4.1,5.48,exchange))
		var turn := maxf(maxf(.42-.42*cos(t*.617)*strength,answer),alarm)
		_body.position = Vector3(0,.49+.004*breath,.019)
		_body.rotation = Vector3(.145+.023*lean+.067*alarm,.022*turn,.018*lean)
		_head.position = Vector3(-.124+.021*alarm+.009*answer,.655+.003*breath-.018*alarm,.05)
		_head.rotation = Vector3(.062-.23*turn-.12*alarm-.099*nod,PI+.049+.41*turn+.21*answer,-.108+.031*lean-.1*alarm)
		_skin.set_shader_parameter("blink",maxf(_blink(t+.94,4.84),.71*alarm))
		Portrait.Acting.Mood.accent(_skin,t,-.13+.091*answer)
		var hear := (smoothstep(.49,.65,exchange)-smoothstep(.83,1.92,exchange))*strength
		var glance := Vector2(1.13-2.67*turn-.94*hear,.45-2.66*turn-.61*hear)
		_skin.set_shader_parameter("look",glance+Motion.fixation(t,.64)*.58*strength)
		_little.position = Vector3(.141-.027*alarm-.012*child,.511+.002*girl_air-.023*alarm,.112)
		# A short delayed response to the touch, after the mother nods.
		var relax := (smoothstep(3.88,4.49,exchange)-smoothstep(4.78,5.91,exchange))*strength
		# The mother eases her grip as she lifts her arm. The girl's
		# smaller hands relax later, in time with her head and shoulders.
		var hold := clampf(.41+.44*alarm-.25*pat,.0,1.)
		var cling := clampf(.32+.45*alarm-.22*relax,.0,1.)
		_mother_hand106.set_shader_parameter(&"rest_grip106",Vector3(.74,.87,1.)*hold)
		_thread.set_shader_parameter(&"rest_grip106",Vector3(.61,.79,.64)*cling)
		_little.rotation = Vector3(.042+.079*turn-.27*alarm+.17*child-.092*relax,
				PI-.26+.103*lean-.56*child,.174+.038*lean+.14*alarm+.058*relax)
		_little.scale = Vector3.ONE*.88
		Hair.move_locks(_head,t,false,.32)
		preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,null,Vector3(-.163,.512,.026),.057,.058,.068)
		Hair.move_locks(_little,t,false,.32)
		preload("res://src/rendering/throat97.gd").bind_pose(_eyes,_little,null,Vector3(.176,.386,.073),.045,.047,.059,true,&"_dependent104")
		var spring: Hair.Dynamics = _locks.get_meta(&"dynamics85")
		for i in 2:
			_bows[i].position = spring.tip[i]
		_eyes.set_shader_parameter("blink",maxf(_blink(t+.17,3.98),alarm))
		Portrait.Acting.Mood.accent(_eyes,t,-.15+.037*answer)
		_eyes.set_shader_parameter("look",Vector2(1.24*lean+1.89*child,-.53-.87*turn+2.47*child))
		# Pivot about the sewn seams. The forearm lifts just clear of
		# the smaller hands, then rests on them again.
		_turn_about(_clasp,ELBOW,Vector3(-.087*pat,.032*pat,.026*pat))
		_turn_about(_embrace,_near_seam,Vector3(.044*answer,-.067*alarm-.033*child,.09*alarm+.041*child))
		_mother_hand106.set_shader_parameter(&"wrap109",_embrace.transform)
		_mother_hand106.set_shader_parameter(&"clasp109",_clasp.transform)
		_thread.set_shader_parameter(&"clasp109",_clasp.transform.affine_inverse())
		for mat: ShaderMaterial in [_thread,_jacket]:
			mat.set_shader_parameter(&"wrap109",_embrace.transform.affine_inverse())
			mat.set_shader_parameter(&"hold109",hold)
		_mother_hand106.set_shader_parameter(&"hold109",hold)
		_drape(t,strength==.0,.0,true)
		_road_cloth(t,strength==.0)
