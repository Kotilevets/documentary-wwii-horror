extends Node3D
## Two fictional brothers, after the recollections of the Antonenkos
## from Starye Cheshuyki (https://old.archive-bryansk.ru/node/683).
## This is a visual encounter. The patrol and its line of sight are unchanged.
const FOCUS := Vector3(-6.29, 1.38, -62.)
const Family := preload("res://src/rendering/village_people.gd")
const Captives := preload("res://src/rendering/road_captives.gd")
const Boards := preload("res://src/rendering/camp_photographer.gd").Joinery
const PIN := Vector3(0., 1.592, .037)
const H := .188
const W := .141
const OLD := Color(.419,.379,.29,.67)
const IRON := Color(.077,.073,.06,.49)
const TIMBER := Color(.162,.116,.081,.28)
const PAPER := Color(.82,.765,.67,.67)
const INK := Color(.072,.059,.052,.68)
# Simplified letterpress heading. Body copy is broken ink, never a facsimile.
const TYPE := ["111101101101101", "111101111100100", "101101111111101",
		"101101110101101", "010101111101101", "110001010001110"]
var _older := Brother.new()
var _younger := Brother.new()
var _page := Node3D.new()
var _folds: Array[Node3D] = []
var _edge_shades: Array[ShaderMaterial] = []
const SHEET := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 fingers88;
varying vec3 paper88;
void vertex(){paper88=VERTEX*1000.;}
void fragment(){
	float grain=fract(52.982*fract(dot(floor(paper88*1.83),vec3(.06711,.00583,.12615))))-.5;
	vec3 paper=COLOR.rgb*(.94+.37*grain+.08*cos(4200.*UV.y)*sin(2940.*UV.x));
	vec2 p=(paper88.xy-fingers88.xy)/.928;
	float c=cos(fingers88.z),s=sin(fingers88.z);
	p=mat2(vec2(c,-s),vec2(s,c))*p;
	// Each grip belongs to one rigid quarter, even while the paper folds.
	float d=length(vec2(p.x*.74,p.y+4.));
	float shade=.24*(1.-smoothstep(8.,42.,d));
	for(int i=0;i<4;i++){
		float y=i==3?77.:i==1?109.:99.;
		float x=(float(i)-1.5)*(18.4+.032*p.y);
		vec2 q=vec2(p.x*sign(fingers88.z)-x,p.y-clamp(p.y,28.,y));
		shade=max(shade,.53*(1.-smoothstep(4.,15.,length(q))));
	}
	ALBEDO=paper*(1.-fingers88.w*shade);
	ROUGHNESS=.76;
}
"""
static var _patterns: Dictionary = {}


func attach(level: Node3D) -> void:
	name = "Leaflet"
	level.add_child(self)
	# The local positive X axis follows the road, Z comes out of the wall.
	position = Vector3(-6.433, 0., -62.)
	rotation.y = PI*.5
	var boards := Boards.new()
	boards.prepare(GameState.graphics_quality())
	_notice_board(boards)
	_page.name = "Order"
	add_child(_page)
	for quadrant in 4:
		_quarter(boards, quadrant)
	var cloth := Shader.new()
	cloth.code = Captives.CLOTH
	_fit(_older, 3, cloth)
	_fit(_younger, 1, cloth)
	_older.position = Vector3(.411, 0., .405)
	_younger.position = Vector3(-.738, 0., .443)
	pose(0., -1.)


func _fit(child: Brother, pattern: int, cloth: Shader) -> void:
	child.name = "Elder" if pattern == 3 else "Lookout"
	add_child(child)
	var tier := GameState.graphics_quality()
	var key := pattern + 10 * mini(1,tier)
	if not _patterns.has(key):
		_patterns[key] = Seamstress.new().cut(pattern, tier)
	child.fit(Captives.PLACES[pattern][0], cloth, tier, _patterns[key],"brother/"+str(pattern))
	if pattern==1:
		const Portrait94 := preload("res://src/rendering/portrait.gd")
		Portrait94.bind_skin(child.fabric,Portrait94.Cast.BOY,"brother/1")
	child.extend_rig()
	child.height = .928 if pattern == 3 else .762
	child.scale = Vector3.ONE * child.height
	child.reveal(1.)


func _notice_board(b: Boards) -> void:
	b.begin()
	for j in 6:
		var x := -.405 + .162*j
		b.box(Vector3(x,1.49,-.032), Vector3(.156,1.175,.082), TIMBER.lightened(.009*(j%4)))
		for y in [.974, 2.022]:
			b.tube(Vector3(x,y,.009),Vector3(x,y,.023),.012,IRON,.011,8)
	for y in [.855,2.142]:
		b.box(Vector3(0.,y,-.022),Vector3(1.026,.078,.124),TIMBER.darkened(.16))
	# Pieces of older notices trapped under nail heads, and a vacant frame.
	for i in 13:
		var x := (-1. if i%2 == 0 else 1.) * (.286+.083*sin(i*1.7))
		var y := 1.061+.071*i + sin(3.7*i)*.047
		var r := Basis(Vector3.BACK, .96*sin(i*3.42))
		var p := Vector3(x,y,.014+.00075*i)
		var edge := .031+.026*(1.+cos(3.4*i))
		b.face(p+r*Vector3(-edge,.044,0.),p+r*Vector3(edge,.052,0.),
			p+r*Vector3(edge*.63,-.047+.035*sin(i),.013),p+r*Vector3(-.061,-.047-.053*cos(i),.008),OLD.darkened(.075*(i%4)))
		b.tube(p,p+Vector3.BACK*.017,.008,IRON,.01,8)
	b.box(Vector3(.04,1.756,.016),Vector3(.47,.127,.003),OLD.darkened(.19),Basis(Vector3.BACK,.037))
	for i in 5:
		b.box(Vector3(.017,1.733+.013*i,.02), Vector3(.34,.004,.001),INK, Basis(Vector3.BACK,.037))
	for s: float in [-1.,1.]:
		var p := PIN+Vector3(.117*s,0.,.003)
		b.face(p+Vector3(-s*.071,.013,-.018),p+Vector3(.033*s,.008,-.018),
			p+Vector3(.015*s,-.044,-.009),p+Vector3(-s*.029,-.011,.002),PAPER)
		b.tube(p+Vector3.FORWARD*.039,p+Vector3.BACK*.009,.009,IRON,.011,8)
	b.end(self, "Splinters")


# Four rigid pieces hinged along both creases. The corners really fold
# against each other, so the sheet fits into a coat without changing size.
func _quarter(b: Boards, i: int) -> void:
	var panel := Node3D.new()
	_page.add_child(panel)
	_folds.append(panel)
	var side := 1. if i%2 == 1 else -1.
	var up := 1. if i < 2 else -1.
	b.begin()
	b.box(Vector3(side*W*.5,up*H*.5,0.),Vector3(W,H,.0014),PAPER.darkened(.014*i))
	if i < 2:
		for g in 3:
			var glyph: String = TYPE[g + (3 if side>0. else 0)]
			for bit in 15:
				if glyph[bit] == "1":
					var x := .041*side + (g-1)*.026+.006*(bit%3-1)
					b.box(Vector3(x,.146-.006*floorf(bit/3.),.0015),Vector3(.0061,.0061,.001),INK)
	for row in 13:
		if row in [5,10] or (i<2 and row>=9):
			continue
		for col in 4:
			if i>=2 and row<3 and i==2:
				continue
			var w := .02+.007*sin(col+i+row*6.7)
			var pos := Vector3(side*(.023+.028*col),up*(.012+.013*row),.0015)
			b.box(pos,Vector3(w,.0035,.001),INK.lightened(.12))
	b.end(panel, "Print")
	if i in [1,2]:
		var contact := ShaderMaterial.new()
		if _edge_shades.is_empty():
			contact.shader=Shader.new()
			contact.shader.code=SHEET
		else:
			contact.shader=_edge_shades[0].shader
		_edge_shades.append(contact)
		panel.get_child(0).material_override=contact


func pose(time: float, action: float, elder_speech := 0., younger_speech := 0.) -> void:
	var a := action
	var still := GameState.flag("reduce_motion")
	var reach := smoothstep(.48,1.46,a)
	var peel := smoothstep(1.47,1.99,a)
	var free := smoothstep(2.,2.39,a)
	var fold := smoothstep(2.28,2.78,a)
	var close := smoothstep(2.75,3.1,a)
	var stow := smoothstep(3.,3.52,a)
	var done := smoothstep(3.56,4.58,a)
	var glance := smoothstep(.0,.48,a)*(1.-smoothstep(.53,1.1,a))
	var back := smoothstep(2.23,3.38,a)
	# First the shoulders tense against the nail, then the weight shifts
	# onto the rear foot as the pinned edge gives at the sound of the tear.
	var tug := smoothstep(1.62,1.87,a)*(1.-smoothstep(1.87,2.04,a))
	var yield_back := smoothstep(1.87,2.08,a)*(1.-smoothstep(2.09,2.66,a))
	var puff := .005*_older.breathe103(time,1.71,.22+.56*tug,elder_speech,true,still,1.-.91*tug)
	var brace := smoothstep(1.43,1.67,a)-smoothstep(1.83,2.02,a)
	var recover := smoothstep(1.91,2.19,a)-smoothstep(2.24,2.57,a)
	var turn := .91+.36*reach+.41*glance+1.22*back-.41*done
	var chin := -.16+.17*reach-.48*free+.56*stow+.022*sin(time*3.02)+.054*yield_back-.058*recover
	var direction := 1.15+1.22*glance+.32*reach+.71*back+1.284*stow-.56*done+.073*sin(time*1.47)
	direction = clampf(direction,turn-1.198,turn+1.198)
	var shift := smoothstep(2.09,2.37,a)*(1.-smoothstep(2.61,3.14,a))
	var root := Vector3(-.048*reach+.063*back,.843+puff+.019*reach-.016*back,.057*back)
	root += Vector3(.046*yield_back-.021*brace,-.029*shift+.006*tug,-.052*shift+.041*yield_back)
	_older.stand(root,-.057-.121*reach+.089*stow-.044*tug+.082*yield_back,turn,chin,direction,a)
	_younger.watch(time,a,still,younger_speech)
	var look_to_fold := smoothstep(1.86,2.03,a)
	_older.expression(time,tug,Vector2(1.82*glance-1.18*stow,1.06*reach-2.61*look_to_fold+1.33*stow),INF,false)
	var check_road := smoothstep(1.31,1.46,a)*(1.-smoothstep(2.57,2.74,a))
	_younger.expression(time,yield_back,Vector2(-1.53+3.51*check_road,.15+1.27*check_road),INF,false)
	_older.fabric.set_shader_parameter("speech",elder_speech)
	_younger.fabric.set_shader_parameter("speech",younger_speech)
	Family.Head.Portrait.Acting.react(self,_older.fabric,time,elder_speech,-.16,.42+.45*yield_back,1.08)
	Family.Head.Portrait.Acting.react(self,_younger.fabric,time,younger_speech,-.1,.37+.51*yield_back,.11)
	_page.visible = a < 3.53
	var chest := _older.to_global(_older.hips+_older.spine*Vector3(-.031,.299,-.118))
	var tuck := to_local(chest)
	# Until both corners rip, the upper edge remains fixed to the wood.
	var tilt := Basis(Vector3.RIGHT,-.43*peel-.069*tug+.166*yield_back)
	var centre := PIN-tilt.y*H
	var at := centre.lerp(Vector3(.088,1.193,.306),free)
	at = at.lerp(Vector3(.146,1.13,.477),fold)
	at = at.lerp(tuck + Vector3(-.081,.098,.057),close)
	at = at.lerp(tuck,stow)
	var axes := Basis(Vector3.UP,-.69*close)*Basis(Vector3.BACK,.19*free-.44*stow)*tilt
	_page.transform = Transform3D(axes, at)
	var crease := Basis(Vector3.UP, 3.041*fold)
	var cross := Basis(Vector3.RIGHT, -3.081*close)
	for i in 4:
		_folds[i].basis = (cross if i>=2 else Basis.IDENTITY)*(crease if i%2==0 else Basis.IDENTITY)
	# Keep the hands at the same edges of the folded paper during the tuck.
	var right := _folds[1].to_global(Vector3(.1,.067,.026))
	var left := _folds[2].to_global(Vector3(-.085,-.077,.035))
	var lapel := _older.hips+_older.spine*Vector3(-.113,.389,-.161)
	var lower := _older.hips+_older.spine*Vector3(-.143,.103,-.194)
	var upper := _older.hips+_older.spine*Vector3(.135,.145,-.187)
	var support := lower.lerp(_older.to_local(left),smoothstep(.77,1.64,a))
	support = support.lerp(lapel,smoothstep(2.57,2.99,a))
	var grip := upper.lerp(_older.to_local(right),reach)
	grip = grip.lerp(_older.hips+_older.spine*Vector3(.027,.32,-.151),stow)
	_older.hold(1,grip.lerp(upper,done),reach*(1.-done))
	_older.hold(0,support.lerp(_older.hips+_older.spine*Vector3(-.027,.256,-.182),done),reach*(1.-.31*done))
	# Keep the fingertips on the two hinged quarters. Release the lower
	# corner as it folds away, and the upper one on entering the lapel.
	var upper_sheet := _folds[1].global_transform.translated_local(Vector3(.092,.066,.0212*.928))
	var lower_sheet := _folds[2].global_transform.translated_local(Vector3(-.093,-.133,.0212*.928))
	upper_sheet.basis*=Basis(Vector3.BACK,.145)
	lower_sheet.basis*=Basis(Vector3.BACK,-.127)
	var support87 := smoothstep(.77,1.63,a)*(1.-smoothstep(2.27,2.5,a))
	var upper_reach := reach*(1.-smoothstep(3.34,3.65,a))
	var top_load := smoothstep(1.21,1.48,a)*(1.-smoothstep(3.37,3.69,a))
	var low_load := smoothstep(1.43,1.72,a)*(1.-smoothstep(2.25,2.61,a))
	_older.contact(1,upper_sheet,upper_reach,top_load,time,still,false,true)
	_older.contact(0,lower_sheet,support87,low_load,time,still,false,true)
	_older.obstacle107(1,_folds[1].global_transform,_page.visible)
	_older.obstacle107(0,_folds[2].global_transform,_page.visible)
	_edge_shades[0].set_shader_parameter(&"fingers88",Vector4(92.,66.,.145,upper_reach*top_load))
	_edge_shades[1].set_shader_parameter(&"fingers88",Vector4(-93.,-133.,-.127,support87*low_load))
	_older.garment.dress(_older,_older.fabric,time,still)
	_younger.gesture105(1,time,.21+.17*reach,still,Captives.Palm.Form.REACH)
	_younger.garment.dress(_younger,_younger.fabric,time,still)


class Brother extends "res://src/rendering/road_captives.gd".Prisoner:
	# Primary axis is shoulder-relative when the boys turn toward the street.
	func hold(j: int, hand: Vector3, lift: float, toward := Basis.IDENTITY) -> void:
		var side := 2.*j-1.
		var shoulder := hips+spine*Vector3(.177*side,.484+.003*breath103.x,0.)
		var elbow := _elbow(j,shoulder,hand,spine*Vector3(.51*side,-1.,.19))
		var grip := Basis(Quaternion(Vector3.UP,elbow.direction_to(hand)))
		grip = grip.slerp(toward*Basis(Vector3.FORWARD,-side*.25),lift)
		_joint(13+j,hand,grip)

	func stand(root: Vector3,lean: float,yaw: float,chin: float,direction: float,a := -1.) -> void:
		_body(root,lean,yaw,.025,chin,direction)
		var turn := smoothstep(2.31,2.91,a)
		var settle := smoothstep(3.32,4.18,a)
		var belt := Basis(Vector3.UP,1.54+.72*turn-.22*settle)
		for j in 2:
			var s := j*2.-1.
			var foot := Vector3(-.043*s,.081,-.154*s)
			var hip := hips+belt*Vector3(.088*s,0.,0.)
			var angle := 1.54-.37*s
			if j==0:
				foot += Vector3(.085*turn,.079*sin(PI*turn),-.029*turn)
				angle += .68*turn
			else:
				# Pivot on the ball of the other foot; never twist through
				# the planted ankle while turning to the street.
				var toe := Vector3(0,-.079,-.136)
				var next := angle+.54*smoothstep(2.92,3.41,a)
				foot += Basis(Vector3.UP,angle)*toe-Basis(Vector3.UP,next)*toe
				angle = next
			_bend(7+3*j,hip,foot,belt*Vector3(.16*s,.0,-1.),.412)
			_joint(9+3*j,foot,Basis(Vector3.UP,angle))

	func watch(time: float,a: float,still: bool,speech := .0) -> void:
		var wave := breathe103(time,3.43,.34,speech,true,still)
		var hush := smoothstep(.21,1.18,a)*(1.-smoothstep(1.7,2.68,a))
		var glance := smoothstep(1.46,2.33,a)*(1.-smoothstep(2.7,3.21,a))
		var step := smoothstep(3.11,3.79,a)
		var brace := smoothstep(2.86,3.24,a)*(1.-smoothstep(3.32,3.98,a))
		var lean := .052*hush-.052*brace+.041*step
		var root := Vector3(lean, .821+.006*wave-.021*brace,.011*wave+.03*step)
		var look := -3.83+1.78*glance+.23*wave+.74*step
		_body(root,-.087-.025*wave-.047*brace, -3.09+.61*glance-.52*step, -.079+.068*brace,
				-.085+.189*glance+.047*wave,look)
		for j in 2:
			var s := j*2.-1.
			var foot := Vector3(-.136*s,.081,.049*s)
			if j==0:
				foot += Vector3(.071*step,.061*sin(PI*step),.081*step)
			var hip := hips+Vector3(-.088*s,.0,.0)
			_bend(7+3*j,hip,foot,Vector3(-.22*s,.0,1.),.412)
			_joint(9+3*j,foot,Basis(Vector3.UP,PI-.25*s-(.27*step if j==0 else .0)))
		# Place the raised fingertip at the lips, even during the glance.
		var head := get_bone_pose(1)
		var lips := head*Vector3(.0,-.069,-.141)
		# Present the side of the finger pad. Keep the existing aim
		# socket while the visible fingertips follow the fitted lip roll.
		var tilt := Basis(Vector3.FORWARD,.25)
		var upright := head.basis*tilt*Basis(Vector3.UP,-1.89)
		var palm := lips-upright*Vector3(.028,.101,.0)
		hold(0,(hips+spine*Vector3(.037,.176,-.212)).lerp(palm,hush),hush,upright*tilt.transposed())
		var tip := get_bone_pose(13)*Vector3(.028,.101,.0)
		var rim: Vector3=piece.mesh.get_meta(&"lip109")
		if rim.z>-.06: rim=Vector3(.0,-.056,-.128)
		var surface := head*Vector3(.0,rim.y,rim.z)
		var press := smoothstep(.83,1.,hush)
		fabric.set_shader_parameter(&"lip109",Vector4(surface.x,surface.y,surface.z,press))
		fabric.set_shader_parameter(&"index109",tip)
		var raised := get_bone_pose(13)
		raised.origin+=(surface-head.basis.z*.0067-tip)*press
		fabric.set_shader_parameter(&"rays_l108",Digits.rays108(Captives.Palm.Form.HUSH,
				-1.,true,raised,Vector3.ZERO,Vector3.ZERO))
		load105.x=.17+.49*press
		hold(1,hips+spine*Vector3(-.071,.219+.008*wave,-.213),.55)


class Seamstress extends "res://src/rendering/road_captives.gd".Tailor:
	func _repairs() -> void:
		super._repairs()
		# Patched lapels, scarf and a small loop of twine at the collar.
		var knit := _tone(.385 if actor==3 else .134)
		tube(Vector3.UP*.486,Vector3.UP*.564,.127,knit,.119,16)
		for k in 3:
			var y := .491+.022*k
			tube(Vector3.UP*y,Vector3.UP*(y+.009),.131,knit.darkened(.224),.13,14)
		var end := Vector3(-.061,.356,-.179)
		rail(Vector3(.046,.51,-.117),end,.068,.018,knit)
		rail(Vector3(-.046,.51,-.117),Vector3(.04,.384,-.176),.069,.018,knit.darkened(.18))
		for k in 6:
			var start := end+Vector3(.01*k-.021,.01,.0)
			tube(start,start+Vector3(.009,-.035-.008*sin(k*1.3),.009),.0029,knit,.0019,5)

	func _hand(s: float) -> void:
		var form := Captives.Palm.Form.PAPER if actor==3 else Captives.Palm.Form.HUSH if s<0. else Captives.Palm.Form.REACH
		Captives.Palm.build(self,s,Family.SKIN,form,not fine)

	func _details() -> void:
		super._details()
		var felt := scarf.darkened(.23)
		if actor==1:
			# Ear flaps distinguish the younger lookout in silhouette.
			egg(Vector3(.0,.136,.026),Vector3(.124,.097,.127),felt,Vector3.ZERO,14)
			for s: float in [-1.,1.]:
				egg(Vector3(s*.105,.011,.011),Vector3(.04,.104,.09),scarf,Vector3(.22,-s*.07,.11*s),12)
				rail(Vector3(.112*s,-.068,.0), Vector3(.116*s,-.16,-.033),.012,.016,felt.darkened(.3))
			return
		egg(Vector3(.0,.183,.01),Vector3(.017,.01,.017),felt,Vector3.ZERO,8)
		for i in 8:
			var angle := i*PI*.25
			var ring: Array[Vector3] = []
			for j in 7:
				var pitch := j*.23
				ring.append(Vector3(.134*sin(angle)*sin(pitch),.096+.088*cos(pitch),.018+.144*cos(angle)*sin(pitch)))
			wire(ring,.0026,felt)
