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
	child.fit(Captives.PLACES[pattern][0], cloth, tier, _patterns[key])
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


func pose(time: float, action: float) -> void:
	var a := action
	var reach := smoothstep(.48,1.46,a)
	var peel := smoothstep(1.47,1.99,a)
	var free := smoothstep(2.,2.39,a)
	var fold := smoothstep(2.28,2.78,a)
	var close := smoothstep(2.75,3.1,a)
	var stow := smoothstep(3.,3.52,a)
	var done := smoothstep(3.56,4.58,a)
	var glance := smoothstep(.0,.48,a)*(1.-smoothstep(.53,1.1,a))
	var back := smoothstep(2.23,3.38,a)
	var puff := .009*sin(time*2.17)
	var turn := .91+.36*reach+.41*glance+1.22*back-.41*done
	var chin := -.16+.17*reach-.48*free+.56*stow+.032*sin(time*3.02)
	var direction := 1.15+1.22*glance+.32*reach+.71*back+1.284*stow-.56*done+.073*sin(time*1.47)
	direction = clampf(direction,turn-1.198,turn+1.198)
	var root := Vector3(-.033*reach+.038*back,.861+puff+.015*reach-.016*back,.067*back)
	_older.stand(root,-.057-.133*reach+.089*stow,turn,chin,direction)
	_younger.watch(time,a)
	_page.visible = a < 3.53
	var chest := _older.to_global(_older.hips+_older.spine*Vector3(-.031,.299,-.118))
	var tuck := to_local(chest)
	# Until both corners rip, the upper edge remains fixed to the wood.
	var tilt := Basis(Vector3.RIGHT,-.43*peel)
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
	var brace := lower.lerp(_older.to_local(left),smoothstep(.77,1.64,a))
	brace = brace.lerp(lapel,smoothstep(2.57,2.99,a))
	var grip := upper.lerp(_older.to_local(right),reach)
	grip = grip.lerp(_older.hips+_older.spine*Vector3(.027,.32,-.151),stow)
	_older.hold(1,grip.lerp(upper,done),reach*(1.-done))
	_older.hold(0,brace.lerp(_older.hips+_older.spine*Vector3(-.027,.256,-.182),done),reach*(1.-.31*done))


class Brother extends "res://src/rendering/road_captives.gd".Prisoner:
	# Primary axis is shoulder-relative when the boys turn toward the street.
	func hold(j: int, hand: Vector3, lift: float) -> void:
		var side := 2.*j-1.
		var shoulder := hips+spine*Vector3(.177*side,.484,0.)
		var axis := shoulder.direction_to(hand)
		var pole := spine*Vector3(.51*side,-1.,.19)
		var d := sqrt(maxf(.0006,.313*.313-.25*shoulder.distance_squared_to(hand)))
		var elbow := shoulder.lerp(hand,.5)+pole.slide(axis).normalized()*d
		_segment(3+j*2,shoulder,elbow,.31)
		_segment(4+j*2,elbow,hand,.327)
		var grip := Basis(Quaternion(Vector3.UP,elbow.direction_to(hand)))
		grip = grip.slerp(Basis(Vector3.FORWARD,-side*.25),lift)
		_joint(13+j,hand,grip)

	func stand(root: Vector3,lean: float,yaw: float,chin: float,direction: float) -> void:
		_body(root,lean,yaw,.025,chin,direction)
		for j in 2:
			var s := j*2.-1.
			var foot := Vector3(-.043*s,.081,-.154*s)
			var hip := hips+Basis(Vector3.UP,1.54)*Vector3(.088*s,0.,0.)
			_bend(7+3*j,hip,foot,Vector3(-1.,.1,-.18*s),.412)
			_joint(9+3*j,foot,Basis(Vector3.UP,1.54-.37*s))

	func watch(time: float,a: float) -> void:
		var wave := sin(time*1.47)
		var hush := smoothstep(.21,1.18,a)*(1.-smoothstep(1.7,2.68,a))
		var glance := smoothstep(1.46,2.33,a)*(1.-smoothstep(2.7,3.21,a))
		var step := smoothstep(3.11,4.22,a)
		var lean := .064*hush-.035*step
		var root := Vector3(lean, .826+.007*sin(time*2.91),.011*wave)
		_body(root,-.087-.025*wave, -3.09+.61*glance-.52*step, -.088,
				-.085+.189*glance+.047*wave,-3.83+1.78*glance+.29*wave+.74*step)
		for j in 2:
			var s := j*2.-1.
			var foot := Vector3(-.136*s,.081,.049*s)
			var hip := hips+Vector3(-.088*s,.0,.0)
			_bend(7+3*j,hip,foot,Vector3(-.22*s,.0,1.),.412)
			_joint(9+3*j,foot,Basis(Vector3.UP,PI-.25*s))
		var mouth := hips+spine*Vector3(0.,.672,-.034)+Basis(Vector3.UP,-3.83+1.78*glance+.29*wave+.74*step)*Vector3(.003,-.138,-.153)
		hold(0,(hips+spine*Vector3(.037,.176,-.212)).lerp(mouth,hush),hush)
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
		if actor!=1 or s>0.:
			super._hand(s)
			return
		# The lookout raises a single index finger to his lips.
		var skin := Family.SKIN
		egg(Vector3.ZERO, Vector3(.04,.043,.025), skin, Vector3.ZERO, 10)
		for j in 4:
			var p := Vector3(.026-.017*j,.018,.0)
			var upright := j==0
			var joint := p+Vector3(.0,.043 if upright else .026,.005)
			var tip := joint+Vector3(.002,.04 if upright else -.006,-.005 if upright else -.038)
			tube(p,joint,.011,skin,.01,8)
			tube(joint,tip,.01,skin,.008,8)
			egg(tip,Vector3(.008,.008,.008),skin,Vector3.ZERO,8)
		tube(Vector3(.028,-.01,.0),Vector3(.035,.028,-.026),.016,skin,.012,8)

	func _details() -> void:
		super._details()
		var felt := scarf.darkened(.23)
		for s: float in [-1.,1.]:
			egg(Vector3(.037*s,.009,-.133),Vector3(.009,.008,.004),_tone(.032), Vector3(.0,-s*.22,.0),8)
			egg(Vector3(.035*s,.012,-.136),Vector3(.0029,.0027,.002),_tone(.74), Vector3.ZERO,7)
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
