extends Node3D
## Everything in a station is laid out about its local centre with
## the visitor standing on the positive Z side of the counter.
const FieldKitchen := preload("res://src/rendering/field_kitchen.gd")
const Worker := preload("res://src/rendering/camp_worker.gd")
const Props := preload("res://src/rendering/study_props.gd")
const DIAL_PLATE := Vector3(-.688,.998,.734)
const RECEIVER := Vector3(.462,.818,.51)
const LEAD := Vector3(.311,.926,.561)
const LINKS := 22
const DISH := Vector3(-.825,.778,1.083)
var plate := Transform3D()
var contact: Decal
var _workers: Array[Worker] = []
var _kettle := FieldKitchen.new()
var _wire := MultiMesh.new()
var _signals: Node3D
var _vapour: ShaderMaterial


func _ready() -> void:
	var maker := Joiner.new()
	var kitchen := _station("Kitchen",Vector3(-6,0,-.8),PI/2.,maker.scullery,maker)
	_kettle.position = Vector3(.61,0,-.401)
	kitchen.add_child(_kettle)
	_kettle.get_node("CookWagon").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_steam()
	Props.rest(kitchen,"mug",Vector3(-1.22,.778,.788),.17)
	plate = kitchen.global_transform*Transform3D(Basis.IDENTITY,DISH)
	contact = Props.contact(kitchen,"BowlContact",DISH,Vector2(.23,.23))
	Props.rest(kitchen,"messkit",Vector3(-.41,.778,.975),.37)
	Props.rest(kitchen,"can",Vector3(-1.67,0,.82),.21)
	_person(kitchen,Worker.Job.COOK,Vector3(-.78,0,.31),.27,1.041)
	var ward := _station("DressingTent",Vector3(4.95,0,-4.8),-.46,maker.ward,maker)
	Props.rest(ward,"bottle",Vector3(-1.415,.778,.873),.047)
	Props.rest(ward,"flask",Vector3(-1.19,.778,1.031),.22)
	Props.rest(ward,"case",Vector3(-.867,0,1.012),-.31)
	Props.rest(ward,"lantern",Vector3(.906,.448,.823),-.21)
	_person(ward,Worker.Job.NURSE,Vector3(.127,0,.627),-.133,.99)
	_signals = _station("Signals",Vector3(6.2,0,2.1),-PI/2.,maker.post,maker)
	maker._place(_signals,"SignalPanel",DIAL_PLATE,29,maker._panel)
	maker._place(_signals,"SignalScale",DIAL_PLATE,29,maker._scale)
	if not Props.rest(_signals,"phone",RECEIVER,.074):
		maker._place(_signals,"CampFieldPhone",RECEIVER,29,maker.handset_base)
	Props.rest(_signals,"mug",Vector3(.83,.818,.414),.46)
	Props.rest(_signals,"spool",Vector3(1.023,.818,.617),.12)
	Props.rest(_signals,"case",Vector3(.762,0,.819),-.13)
	_person(_signals,Worker.Job.RADIO,Vector3(-.04,0,.039),.04,1.)
	_cable()
	sample(0.,0,0.,true)


func _station(title: String, at: Vector3, yaw: float, shape: Callable, maker: Joiner) -> Node3D:
	var base := Node3D.new()
	base.name = title
	base.position = at
	base.rotation.y = yaw
	add_child(base)
	maker._place(base,"Camp"+title,Vector3.ZERO,30.,shape)
	base.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return base


func _person(parent: Node3D, job: Worker.Job, at: Vector3, yaw: float, height: float) -> void:
	var worker := Worker.new()
	parent.add_child(worker)
	worker.position = at
	worker.rotation.y = yaw
	worker.scale = Vector3.ONE*height
	worker.dress(job)
	_workers.append(worker)


func _steam() -> void:
	_vapour = ShaderMaterial.new()
	_vapour.shader = Shader.new()
	_vapour.shader.code = PLUME
	for at: Vector3 in [FieldKitchen.STEAM,FieldKitchen.FLUE]:
		var puff := MeshInstance3D.new()
		var chimney := at.y>2.
		var quad := QuadMesh.new()
		quad.size = Vector2(1.47,1.95) if chimney else Vector2(.979,1.071)
		puff.position = at+Vector3.UP*quad.size.y*.5
		puff.mesh = quad
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.material_override = _vapour
		_kettle.add_child(puff)
		puff.set_instance_shader_parameter(&"chimney",1. if chimney else 0.)


func _cable() -> void:
	var section := CylinderMesh.new()
	section.height = 1.
	section.top_radius = .004
	section.bottom_radius = .004
	section.radial_segments = 7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("27231f")
	section.material = mat
	_wire.transform_format = MultiMesh.TRANSFORM_3D
	_wire.mesh = section
	_wire.instance_count = LINKS
	var strand := MultiMeshInstance3D.new()
	strand.multimesh = _wire
	strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_signals.add_child(strand)


func sample(clock: float, line: int, speech: float, still: bool) -> void:
	var t := 0. if still else clock
	_kettle.pose(t)
	_vapour.set_shader_parameter("elapsed",t)
	for worker in _workers:
		worker.work(t,line,speech,still)
	var end := _signals.to_local(_workers[Worker.Job.RADIO].cord_tip())
	var a := LEAD
	for i in LINKS:
		var u := float(i+1)/LINKS
		var b := LEAD.lerp(end,u)+Vector3(-.065,-.227,.134)*4.*u*(1.-u)
		var turn := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		turn.y *= a.distance_to(b)+.001
		_wire.set_instance_transform(i,Transform3D(turn,(a+b)*.5))
		a = b


const PLUME := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
instance uniform float chimney = 0.;
uniform float elapsed;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float y=1.-UV.y;
	float u=y-.31*elapsed;
	float x=UV.x-.5+.098*y*sin(13.*u)+.18*y*chimney;
	float p=x/(.056+.16*y+.053*sin(19.*u)+.055*(1.-chimney));
	float strength=exp(-2.*p*p)*(.61+.24*sin(12.*u+cos(x*31.-elapsed))+.15*sin(26.*u));
	ALBEDO=vec3(.91-.63*chimney,.858-.59*chimney,.775-.53*chimney);
	ALPHA=.44*strength*smoothstep(0.,.16,y)*(1.-smoothstep(.15,1.,y));
}"""


class Joiner extends "res://src/rendering/radio_case.gd":
	func _spar(a: Vector3, b: Vector3, width: float, tone := TIMBER) -> void:
		var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		_board((a+b)*.5,Vector3(width,a.distance_to(b)+.004,width),tone,axes)


	func _trestle(at: Vector3, width: float, depth: float, height: float) -> void:
		for side: float in [-1.,1.]:
			var foot := at+Vector3.RIGHT*side*(width*.5-.108)
			for s: float in [-1.,1.]:
				_spar(foot+Vector3.BACK*depth*.425*s,foot+Vector3(0,height-.059,-s*depth*.357),.066)
			_board(foot+Vector3.UP*(height-.074),Vector3(.071,.064,depth-.042),EDGE)
			_board(foot+Vector3(0,height*.47,depth*.5),Vector3(.023,.021,.019),IRON)
		_board(at+Vector3.UP*height*.47,Vector3(width-.091,.081,.061),TIMBER)
		for i in 4:
			_board(at+Vector3(0,height-.023,(i-1.5)*depth*.25),
					Vector3(width+.018*sin(i),.046,depth*.25-.004),.163+.017*(i%3))


	func scullery() -> void:
		_trestle(Vector3(-.854,0,.956),1.131,.536,.778)
		# Kindling split along its length and fresh bark at the ends.
		for j in 4:
			for i in 5-j:
				var centre := Vector3(1.04+.144*i+.067*j,.074+.139*j,.692+.054*sin(i+j*1.37))
				var turn := Basis.from_euler(Vector3(PI/2.,.12*sin(i),.13*cos(i+j)))
				_turn_profile(centre,PackedVector2Array([Vector2(.072,-.347),Vector2(.073,.341),
						Vector2(.063,.343),Vector2(.051,.344),Vector2(.048,.345),Vector2(.001,.346)]),
						PackedFloat32Array([.273,.418,.892,.703,.864]),1.,.386+.024*(j%3),turn)
		_spar(Vector3(-1.62,.001,-.52),Vector3(-1.57,2.22,-.534),.071)
		_spar(Vector3(-1.91,2.134,-.554),Vector3(-.91,2.137,-.524),.042)
		_spar(Vector3(-1.59,1.75,-.54),Vector3(-1.19,2.113,-.536),.032)
		for j in 3:
			var p := Vector3(-1.827+j*.221,2.141,-.483)
			_spar(p,p-Vector3.UP*(.324+.06*j),.017,IRON)
			_turn_profile(p-Vector3.UP*(.361+.06*j),
					PackedVector2Array([Vector2(.004,0),Vector2(.077,.047),Vector2(.079,.043),Vector2(.004,.006)]),
					PackedFloat32Array([.71,1.,.47]),1.,.279,Basis(Vector3.RIGHT,PI/2.))


	# Sewn canvas between four corner pins. The ridge, hems and eyelets
	# stay under tension while the middle hangs in shallow catenaries.
	func _cloth(a: Vector3,b: Vector3,c: Vector3,d: Vector3,bow: Vector3,tone: float) -> void:
		var previous: Array[Vector3] = []
		for j in 13:
			var v := j/12.
			var p := a.lerp(d,v)
			var q := b.lerp(c,v)
			var strip: Array[Vector3] = []
			for i in 25:
				var u := i/24.
				var fold := .25*sin(27.*u+v*4.)+.172*sin(49.*u-2.6*v)
				var sag := 4.*u*(1.-u)*(.69+.31*sin(PI*v)+fold)
				var point := p.lerp(q,u)+bow*sag
				strip.append(point)
				if i>0 and j>0:
					var shade := tone*(.935+.078*fold+.024*cos(.379*i+.31*j))
					if i%12==1 or j==1:
						shade *= .856
					_quad(previous[i-1],previous[i],point,strip[i-1],shade)
				if i>0 and (j==0 or j==12):
					_spar(point,strip[i-1],.012,tone*.68)
			previous = strip


	func _tent() -> void:
		var top := Vector3(0,2.413,.687)
		var rear := Vector3(0,0,-1.933)
		var peak := Vector3(0,1.823,.687)
		_spar(top+rear,top, .061)
		_spar(top+rear,Vector3(0,0,-1.246),.072)
		for s: float in [-1.,1.]:
			var eave := Vector3(1.512*s,1.458,.687)
			var pin := Vector3(1.716*s,.036,.687)
			var jamb := Vector3(.531*s,1.823,.687)
			var foot := Vector3(.531*s,.02,.687)
			var edge := Vector3(1.512*s,1.458,.687)
			_cloth(top,eave,eave+rear,top+rear,Vector3(.045*s,-.107,0),.361)
			_cloth(eave,eave+rear,pin+rear,pin,Vector3(.068*s,-.02,0),.327)
			_cloth(foot,pin,eave,jamb,Vector3(0,-.027,.103),.37)
			_cloth(foot+rear,pin+rear,eave+rear,jamb+rear,Vector3(0,0,-.08),.276)
			_triangle(top,jamb,edge,.341)
			_triangle(top+rear,jamb+rear,edge+rear,.274)
			_spar(eave,eave+rear,.034)
			_spar(foot,jamb,.048)
			for shift: Vector3 in [Vector3.ZERO,rear]:
				_spar(eave+shift,pin+shift,.041)
				_spar(eave+shift,top+shift,.028,.19)
				var peg := Vector3(1.997*s,.037,.825+shift.z)
				_spar(peg,eave+shift,.011,.277)
				_spar(peg,peg+Vector3(s*.042,.122,0),.032)
				_spar(peg,eave+shift+Vector3(0,-.074,-.135),.008,.256)
			# Tied flaps right and left of the open entrance.
			var knot := Vector3(.584*s,1.021,.791)
			for i in 7:
				var turn := Vector3(.054*cos(i),0,.05*sin(i))
				_spar(jamb+Vector3(-.041*s*i,0,.016),knot+.57*turn,.051,.38+.023*(i%3))
				_spar(knot+.57*turn,foot+Vector3(.036*i*s,.152,.051),.052,.324+.019*(i%4))
			_board(knot,Vector3(.162,.047,.166),.123)
		_face(Vector3(0,.92,-1.246),Vector3.RIGHT*.536,Vector3.UP*.922,.212)
		for offset: Vector3 in [Vector3.ZERO,rear]:
			_triangle(top+offset,peak+offset+Vector3.LEFT*.532,peak+offset+Vector3.RIGHT*.532,.353)
		_spar(peak+Vector3.LEFT*.539,peak+Vector3.RIGHT*.539,.046)
		# Sewn tonal patch at the right of the opening.
		var patch := Vector3(1.107,1.169,.826)
		_board(patch,Vector3(.5,.51,.008),.721)
		_board(patch+Vector3.BACK*.009,Vector3(.387,.132,.011),.06)
		_board(patch+Vector3.BACK*.014,Vector3(.132,.381,.01),.06)


	func ward() -> void:
		_tent()
		_trestle(Vector3(-1.122,0,1.034),1.172,.534,.778)
		_trestle(Vector3(1.182,0,.706),1.034,.476,.448)
		for i in 4:
			_board(Vector3(1.344,.48+.067*i,.706),Vector3(.512,.068,.352),
					.43+.08*(i%3),Basis(Vector3.UP,.084*sin(i*3.7)))
		# Stacked rolls with their hollow cores facing the trail.
		for j in 3:
			for i in 4-j:
				var p := Vector3(-1.03+.113*i+.053*j,.834+j*.096,1.004+.025*sin(i*3.4))
				_turn_profile(p,PackedVector2Array([Vector2(.052,-.108),Vector2(.056,.102),
						Vector2(.052,.11),Vector2(.017,.11),Vector2(.013,.051)]),
						PackedFloat32Array([.856,1.,.88,.31]),1.,.68,Basis(Vector3.RIGHT,PI/2.))
		# The foot of a cot visible through the gap.
		_trestle(Vector3(0,0,-.377),.714,1.462,.399)
		for j in 8:
			_board(Vector3(0,.447,-1.044+.183*j),Vector3(.697,.1+.022*sin(j),.191),.18+.024*(j%2))
		_board(Vector3(0,.539,-.851),Vector3(.562,.115,.317),.549)


	func handset_base() -> void:
		_board(Vector3(0,.061,0),Vector3(.309,.122,.147),.075)
		for side: float in [-1.,1.]:
			_board(Vector3(side*.11,.142,0),Vector3(.017,.049,.068),.163)
			_board(Vector3(side*.083,.071,.079),Vector3(.011,.021,.008),.319)
		_board(Vector3(0,.078,.076),Vector3(.093,.023,.006),.457)


	func post() -> void:
		_trestle(Vector3(0,0,.561),2.401,.721,.818)
		# Low asymmetric fly with a dry back wall and open sides.
		var left := Vector3(-1.466,2.143,.891)
		var right := Vector3(1.469,2.031,.891)
		var drop := Vector3(0,-.524,-1.956)
		var low := Vector3(0,0,-1.065)
		_cloth(left,right,right+drop,left+drop,Vector3(.041,-.174,0),.183)
		_cloth(left+drop,right+drop,low+Vector3.RIGHT*1.469,low+Vector3.LEFT*1.466,
				Vector3(0,-.05,-.113),.139)
		for p: Vector3 in [left,right]:
			_spar(p+Vector3.UP*.078,p*Vector3(1,0,1),.076)
			_spar(p,p+drop,.064)
			_spar(p+drop,p*Vector3.RIGHT+low,.052)
			_spar(p,Vector3(1.764*signf(p.x),0,1.11),.009,.249)
			for j in 4:
				_board(p+Vector3.UP*(.009*j-.029),Vector3(.093,.007,.091),.286)
		# Field receiver under the fly. Use the same brass scale,
		# speaker grille and tuning wheel as the set at the mill.
		var p := DIAL_PLATE
		_board(p+Vector3.FORWARD*.183,Vector3(.927,.36,.384),.052)
		_knob(p+Vector3(0,.019,.059),.047)
		_line(p+Vector3(-.078,.012,.055),p+Vector3(-.112,.094,.055),.005,IRON)
		for s: float in [-1,1]:
			_board(p+Vector3(.398*s,.18,-.167),Vector3(.053,.018,.38),.194)
		_board(Vector3(-.066,.823,.512),Vector3(.281,.004,.321),.516,Basis(Vector3.UP,.132))
		_spar(Vector3(.072,.832,.465),Vector3(.163,.832,.604),.011)
		# Wooden aerial, insulators, crossbar and sagging wires.
		var crown := Vector3(1.694,3.74,-.596)
		_spar(crown,crown*Vector3(1,0,1),.049)
		_board(crown,Vector3(.063,.055,1.011),.093)
		for s: float in [-1,1]:
			var eye := crown+Vector3(0,.052,.396*s)
			for j in 3:
				_board(eye+Vector3.UP*.023*j,Vector3(.083,.017,.083),.38)
			var a := eye
			for i in 22:
				var u := float(i+1)/22.
				var q := left+Vector3(0,.162,-1.+.34*s)
				var b := eye.lerp(q,u)+Vector3.DOWN*.391*sin(PI*u)
				_spar(a,b,.005,IRON)
				a = b
			_spar(a,Vector3(left.x,1.79,a.z),.024)
		_spar(Vector3(-1.466,2.305,-.449),p+Vector3(-.39,.17,-.152),.007,CHAR)
