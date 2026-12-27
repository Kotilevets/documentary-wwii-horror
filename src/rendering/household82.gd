extends RefCounted
## Set dressing only. Keep the lid, door swing, mirror, clock, window apertures
## and the stove's crumbling northwest edge clear. One static mesh per room.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const OAK := Color(.16,.089,.047,.21)
const PINE := Color(.396,.236,.127,.21)
const LIGHT := Color(.517,.345,.19,.25)
const LIME := Color(.563,.479,.341,.88)
const SOOT := Color(.014,.009,.006,.81)
const CHAR := Color(.044,.027,.019,.78)
const IRON := Color(.113,.094,.084,.51)
const TIN := Color(.369,.328,.271,.48)
const CLAY := Color(.36,.121,.046,.82)
const CORD := Color(.451,.331,.181,.64)
const FLAX := Color(.693,.608,.456,.65)
const RED := Color(.426,.032,.016,.65)
const INK := Color(.037,.022,.016,.65)
const INDIGO := Color(.068,.095,.113,.64)
const FELT := Color(.156,.123,.093,.65)
const HEMP := Color(.318,.278,.18,.65)

static var _sets := {}
var _j := Joinery.new()


func place(parent: Node3D, key: String, origin := Vector3.ZERO) -> void:
	var quality := GameState.graphics_quality()
	var entry := key+str(quality>0)
	var part := MeshInstance3D.new()
	if not _sets.has(entry):
		_j.prepare(quality)
		_j.begin()
		match key:
			"FamilyTowel":
				_towel(Vector3(-.224,.0036,-.185),Basis(Vector3.RIGHT,-PI*.5),.224,.433,true)
			"Household":
				_inside_logs()
				_hearth()
				_shelf()
				_mat()
			"BrokenPots": _ashes()
			"ForestShelf": _camp()
			"TiedBedding": _luggage()
			"FirstLesson": _lesson()
		_sets[entry] = _j.surface.commit()
	part.mesh = _sets[entry]
	part.position = origin
	part.name = key
	if key=="BrokenPots":
		part.visibility_range_end = 48.
	elif key in ["Household","ForestShelf"]:
		part.visibility_range_end = 19.
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(part)


# Paired birds and a sprig between them. The dark crosses pick out the feet,
# eyes and leaf edges. The design is original; see docs/IZBA_82.md.
const PAIR := [
	"..............r..............",
	".....r........r........r.....",
	"....rrr.....r.r.r.....rrr....",
	"rr..rkrk....krrrk....krkr..rr",
	".rr..rr......rrr......rr..rr.",
	"..rr.rr.......k.......rr.rr..",
	".r.rrrrr...r..k..r...rrrrr.r.",
	"r.rrkkrr..rrr.k.rrr..rrkkrr.r",
	"..rrrkrk...krrkrrk...krkrrr..",
	".r.rrrr.....kk.kk.....rrrr.r.",
	"....k.k.......k.......k.k....",
	"...kk.kk.....rrr.....kk.kk..."
]


func _fold(u: float, v: float, w: float, h: float, flat: bool) -> Vector3:
	var d := sin(u*14.+.34*v)+.73*sin(23.*u+v)+.26*cos(58.*u-.65*v)
	var rise := .0011 if flat else .013*smoothstep(.0,.25,v)
	return Vector3((u-.5)*w,-h*v+(0. if flat else .009*v*d),rise*d)


func _towel(top: Vector3, axes: Basis, w: float, h: float, flat := false) -> void:
	var rows := [0.,.049,.059,.067,.083,.32,.494,.514,.52,.535]
	for i in 12:
		rows.append(.535+(i+1)*.025)
	rows.append_array([.863,.896,.913,.93,.941,1.])
	for i in 29:
		var u := i/29.
		var v := (i+1)/29.
		for j in rows.size()-1:
			var tint := FLAX
			if j in [1,3,6,21,24]:
				tint = RED
			if j in [8,23]:
				tint = INK
			if j>=9 and j<21:
				match PAIR[j-9][i]:
					"r": tint = RED
					"k": tint = INK
			var a := top+axes*_fold(u,rows[j],w,h,flat)
			var b := top+axes*_fold(v,rows[j],w,h,flat)
			var c := top+axes*_fold(v,rows[j+1],w,h,flat)
			var d := top+axes*_fold(u,rows[j+1],w,h,flat)
			_j.face(a,d,c,b,tint.darkened(.038*(i%3)))
		var edge := top+axes*_fold(u,1.,w,h,flat)
		var thread := axes*Vector3(.003*sin(i),-w*(.059+.014*sin(i*3.4)),0)
		_j.tube(edge,edge+thread,w*.008,FLAX,w*.0045,5)


# The west and north window reveals retain their exact dimensions. Only
# the unbroken wall surfaces receive this thin relief over the CSG.
func _inside_logs() -> void:
	_courses(Vector3(0,0,2.3),Vector3.LEFT*5.6)
	_courses(Vector3(2.8,0,0),Vector3.BACK*4.6)
	_courses(Vector3(-2.8,0,-1.401),Vector3.FORWARD*1.798)
	_courses(Vector3(-2.8,0,1.401),Vector3.FORWARD*1.798)
	_courses(Vector3(-.1,0,-2.3),Vector3.RIGHT*1.72)


func _courses(at: Vector3, span: Vector3) -> void:
	var direction := span.normalized().cross(Vector3.UP)
	var profile := [Vector2(0,.004),Vector2(.016,.017),Vector2(.053,.022),
		Vector2(.121,.024),Vector2(.157,.017),Vector2(.179,.003)]
	for row in 15:
		var p := at+Vector3.UP*(.002+row*.18)
		var grain := .169+.078*exp(-row*.33)+.066*cos(row*4.81+at.z)
		var tone := PINE.darkened(grain)
		for step in profile.size()-1:
			var a: Vector3 = p+direction*profile[step].y+Vector3.UP*profile[step].x
			var b: Vector3 = p+direction*profile[step+1].y+Vector3.UP*profile[step+1].x
			var shade := tone.darkened(.41 if step in [0,4] else .0)
			_j.face(a-span*.5,a+span*.5,b+span*.5,b-span*.5,shade)
		var joint := p+direction*.004
		_j.rail(joint-span*.5,joint+span*.5,.007,.007,CHAR)


# The stove's CSG stays intact. A shallow soot-black recess and the broken
# arris have separate surfaces. The mouth faces the table, towards -X.
func _hearth() -> void:
	var crown := Vector3(1.19,1.038,1.012)
	var face := Vector3.LEFT*.063
	for side: float in [-1.,1.]:
		var start := crown + Vector3.BACK*side*.397
		_j.box(start+Vector3(-.017,-.119,0),Vector3(.103,.24,.125),LIME.darkened(.28))
		_j.box(start+Vector3(-.065,-.14,-side*.065),Vector3(.025,.226,.016),CHAR)
	_j.box(crown+Vector3(.0,-.118,0),Vector3(.021,.235,.687),SOOT)
	for i in 15:
		var a := PI*i/15.
		var b := PI*(i+1)/15.
		var d := Vector3(.0,.72*sin(a),cos(a))
		var e := Vector3(.0,.72*sin(b),cos(b))
		var u := crown+d*.34
		var v := crown+e*.34
		var tone := LIME.darkened(.25+.09*cos(i*3.1))
		_j.face(crown+Vector3.DOWN*.01,u,v,crown+Vector3.DOWN*.01,SOOT)
		_j.face(u,v,v+face,u+face,CHAR)
		_j.face(u+face,v+face,crown+face+e*.461,crown+face+d*.461,tone)
		_j.face(crown+face+d*.461,crown+face+e*.461,crown+e*.461,crown+d*.461,tone.darkened(.163))
		_j.rail(u+face,crown+face+d*.46,.003,.004,CHAR)
	_j.box(Vector3(1.119,.774,1.014),Vector3(.215,.062,1.07),LIME.darkened(.38))
	_j.box(Vector3(1.019,.747,1.013),Vector3(.028,.028,1.029),IRON)
	# Patched iron ash drawer and small pull.
	for z: float in [.815,1.205]:
		_j.box(Vector3(1.159,.44,z),Vector3(.037,.151,.021),TIN.darkened(.44))
		for y: float in [.39,.49]:
			_j.tube(Vector3(1.14,y,z),Vector3(1.134,y,z),.008,IRON)
	_j.wire([Vector3(1.125,.48,.96),Vector3(1.094,.455,.956),Vector3(1.094,.44,1.062),Vector3(1.125,.48,1.058)],.008,TIN)
	# Slender fork for gripping the cast-iron pot and a flat-ended poker.
	for i in 2:
		var base := Vector3(1.858+i*.328,.014,.141)
		var tip := Vector3(2.037+i*.303,1.214+i*.182,.251)
		_j.tube(base,tip,.019,PINE.darkened(.2*i),.016,10)
		_j.tube(tip-Vector3.UP*.081,tip+Vector3.UP*.069,.023,IRON,.016,10)
		if i==0:
			_j.rail(tip,tip+Vector3.UP*.165,.014,.013,IRON)
			_j.box(tip+Vector3(-.003,.168,-.046),Vector3(.031,.01,.101),TIN.darkened(.48))
		else:
			var p := tip+Vector3.UP*.049
			for side: float in [-1,1]:
				for k in 6:
					var alpha := k*.356
					var beta := (k+1)*.356
					var a := p+Vector3(side*.096*sin(alpha),.128*(1.-cos(alpha)),0.)
					var b := p+Vector3(side*.096*sin(beta),.128*(1.-cos(beta)),0.)
					_j.rail(a,b,.016,.018,IRON)
	_vessel(Vector3(1.117,.805,1.323),.61,IRON)
	_j.box(Vector3(1.928,1.825,1.07),Vector3(.774,.062,.76),LIME.darkened(.48))
	_j.box(Vector3(1.928,1.876,1.07),Vector3(.699,.05,.694),LIME.darkened(.33))


func _vessel(at: Vector3, size: float, tone: Color) -> void:
	var rings := [Vector2(.065,0),Vector2(.068,.014),Vector2(.107,.12),Vector2(.106,.154),
		Vector2(.065,.211),Vector2(.046,.226),Vector2(.053,.277),Vector2(.068,.287),Vector2(.067,.297)]
	for i in rings.size()-1:
		var a: Vector2 = rings[i]*size
		var b: Vector2 = rings[i+1]*size
		var band := tone.darkened(.158 if i in [0,5,7] else .0)
		_j.tube(at+Vector3.UP*a.y,at+Vector3.UP*b.y,a.x,band,b.x,19)
	_j.tube(at+Vector3.UP*.297*size,at+Vector3.UP*.298*size,.054*size,SOOT,-1.,19)
	if tone!=IRON:
		for h: float in [.123,.132,.155]:
			_j.tube(at+Vector3.UP*h*size,at+Vector3.UP*(h+.004)*size,.108*size,LIME.darkened(.3),-1.,19)


func _shelf() -> void:
	# Beneath the beam. Leave the space by the mirror and clock untouched.
	var wall := Vector3(.202,1.882,2.158)
	_j.box(wall,Vector3(1.664,.059,.279),PINE)
	_j.box(wall+Vector3(0,-.045,-.107),Vector3(1.72,.05,.066),OAK)
	for x: float in [-.507,.884]:
		_j.rail(Vector3(x,1.58,2.276),Vector3(x,1.834,2.078),.066,.058,OAK)
		_j.box(Vector3(x,1.722,2.26),Vector3(.122,.321,.054),PINE.darkened(.11))
	_j.tube(Vector3(-.575,1.762,2.064),Vector3(.957,1.762,2.064),.021,LIGHT,.021,12)
	_towel(Vector3(.549,1.785,2.033),Basis(Vector3.UP,PI),.411,.803)
	_j.box(Vector3(.549,1.783,2.059),Vector3(.413,.005,.056),FLAX)
	for i in 4:
		var centre := Vector3(-.312+.131*i,1.771,2.037)
		var edge := centre+Vector3(.022*sin(i*2.),-.254-.023*i,-.023)
		_j.tube(centre,edge,.013,PINE,.009,9)
		_j.egg(edge,Vector3(.046,.066,.013),LIGHT,Vector3(.0,.1,.042*i),10)
		_j.egg(edge+Vector3.FORWARD*.006,Vector3(.037,.056,.009),OAK,Vector3(.0,.1,.042*i),10)
		_j.tube(centre+Vector3.LEFT*.03,centre+Vector3(.03,0,.0),.005,CORD)
	_vessel(Vector3(-.403,1.912,2.154),1.079,CLAY)
	_vessel(Vector3(-.115,1.912,2.154),.892,OAK)
	_vessel(Vector3(.106,1.912,2.167),.71,CLAY)
	for i in 5:
		var p := Vector3(.604,1.912+.034*i,2.151)
		_j.tube(p,p+Vector3.UP*.049,.072,LIGHT.darkened(.238*(i%2)),.119,22)
		_j.tube(p+Vector3.UP*.049,p+Vector3.UP*.054,.121,OAK,.124,22)
		_j.tube(p+Vector3.UP*.054,p+Vector3.UP*.055,.112,PINE.darkened(.37),-1.,22)


func _mat() -> void:
	var bands := [INDIGO,HEMP,INK,RED,FLAX,FELT,HEMP,RED,INDIGO,INK,HEMP]
	for i in 78:
		var z := .352+.021*i
		var tint: Color = bands[(i*3/4)%bands.size()]
		_j.box(Vector3(.145+.002*sin(i),.013,z),Vector3(.692+.004*cos(i),.01,.021),tint.darkened(.278))
	for i in 60:
		var x := -.196+.01144*i
		for z: float in [.345,1.974]:
			var d := -.037 if z<1. else .037
			_j.tube(Vector3(x,.013,z),Vector3(x+.006*cos(i),.009,z+d+.007*sin(i)),.0024,CORD,.001,4)


func _ashes() -> void:
	# Two northern hearths. The east third stove bears the child's marker,
	# and the west second already carries the bread. Leave both untouched.
	for side: float in [-1.,1.]:
		var centre := Vector3(side*8.3,1.1,-17.4)
		var pot := centre+Vector3(-side*.287,.0,-.449)
		# Two bands of the same pot shape, now fractured above the shoulder.
		for i in 20:
			var a := i*TAU/20.
			var b := (i+1)*TAU/20.
			var u := Vector3(sin(a),0,cos(a))
			var v := Vector3(sin(b),0,cos(b))
			var h := .068+.077*maxf(0.,sin(a*2.7))+.024*sin(i*1.6)
			var low := u*.073
			var edge := u*.105+Vector3.UP*h
			var tint := CHAR if side>0 else CLAY.darkened(.49)
			_j.face(pot+low,pot+v*.073,pot+v*.105+Vector3.UP*h,pot+edge,tint)
			_j.rail(pot+edge,pot+v*.105+Vector3.UP*h,.008,.008,PINE)
		_j.tube(pot,pot+Vector3.UP*.009,.069,SOOT)
		for j in 17:
			var p := centre+Vector3(-side*(.4+.22*cos(j*1.7)),.007,.048+.548*sin(j))
			_j.box(p,Vector3(.023+.009*cos(j),.014,.055),CHAR.lightened(.064*(j%3)),Basis(Vector3.UP,j*.64))


func _camp() -> void:
	# The shelf runs along the log wall above the bunk. Nothing hangs in
	# front of the commander's face or over the route to his map.
	var p := Vector3(-2.374,1.669,.326)
	_j.box(p,Vector3(.298,.051,1.82),PINE.darkened(.24))
	for z: float in [-.366,1.032]:
		_j.rail(Vector3(-2.492,1.393,z),Vector3(-2.264,1.653,z),.052,.049,OAK)
		_j.tube(Vector3(-2.349,1.658,z),Vector3(-2.349,1.693,z),.007,IRON)
	_bundle(p+Vector3(.034,.151,-.324),.83,Basis(Vector3.UP,PI*.5))
	for j in 3:
		var can := p+Vector3(-.013,.028,.186+.212*j)
		_j.tube(can,can+Vector3.UP*.125,.079,IRON,.081,14)
		for y: float in [.012,.119]:
			_j.tube(can+Vector3.UP*y,can+Vector3.UP*(y+.008),.084,TIN,.084,14)
		_j.tube(can+Vector3.UP*.127,can+Vector3.UP*.13,.071,CHAR)
		var a := can + Vector3(.012,.107,.079)
		_j.wire([a,a+Vector3(0,.0,.044),a+Vector3(0,-.063,.044),a+Vector3(0,-.069,0)],.006,IRON)


func _bundle(p: Vector3, scale: float, axes: Basis) -> void:
	# A cinched bedroll. The winding bands follow the cloth's exact profile.
	for i in 24:
		var a := -1.+i/12.
		var b := a+1./12.
		var r := .15-.024*exp(-pow((absf(a)-.539)*12.,2.))-.018*pow(absf(a),7.)
		var t := .15-.024*exp(-pow((absf(b)-.539)*12.,2.))-.018*pow(absf(b),7.)
		var c := HEMP
		if i in [1,3,4,19,20,22]:
			c = INDIGO if i in [3,20] else FLAX
		if i in [5,18]:
			c = CORD.lightened(.18)
			r += .006
			t += .006
		_j.tube(p+axes.x*.364*a*scale,p+axes.x*.364*b*scale,r*scale,c,t*scale,21)
	for side: float in [-1.,1.]:
		var centre := p+axes.x*.3641*scale*side
		for i in 6:
			var height := axes.x*.00054*scale*side
			_j.tube(centre,centre+height,(.117-.02*i)*scale,HEMP.darkened(.421 if i%2 else .038),-1.,19)
			centre += height
		var tie := p+axes*Vector3(.197*side,.138,.0)*scale
		_j.egg(tie,Vector3(.03,.017,.024)*scale,CORD,Vector3.ZERO,10)
		_j.wire([tie,tie+axes*Vector3(.062,.014,.025)*scale,tie+axes*Vector3(.103,-.026,.091)*scale],.006*scale,CORD)


func _luggage() -> void:
	# Navlya and Bryansk, 1943. Rolled bedding, one cloth folded into
	# another and a crossed cord on top. The cart stays out on the road.
	var p := Vector3(-.554,.445,-.097)
	_bundle(p,.957,Basis(Vector3.UP,-.128))
	# A square, soft bundle with two ends of the wrapper tied overhead.
	var bag := Vector3(.475,.164,-.333)
	for j in 3:
		var cloth := [INDIGO,FELT,HEMP]
		_j.egg(bag+Vector3(.013*cos(j),-.044+.071*j,.016*sin(j)),Vector3(.306-.013*j,.101,.202),cloth[j],Vector3(.0,.09*j,.04),14)
	for i: float in [-1.,1.]:
		var a := bag+Vector3(i*.11,-.121,.017)
		var pts: Array[Vector3] = []
		for j in 19:
			var t := j*TAU/18.
			var h := .127+.16*signf(cos(t))*sqrt(absf(cos(t)))
			pts.append(a+Vector3(.017*sin(t),h,.194*signf(sin(t))*sqrt(absf(sin(t)))))
		_j.wire(pts,.007,CORD)
	_j.wire([bag+Vector3(-.132,.161,.0),bag+Vector3(.0,.224,.014),bag+Vector3(.122,.161,.0)],.012,CORD)


func _lesson() -> void:
	# A counting frame on the teacher's table. Leave the slate and the
	# pupil's writing area free, including the final name animation.
	var basis := Basis(Vector3.RIGHT,-.27)
	var p := Vector3(-1.178,.997,-1.842)
	for x: float in [-.195,.195]:
		var joint := p+basis.x*x
		_j.box(joint,Vector3(.029,.438,.037),OAK,basis)
		_j.rail(joint+basis.y*.148,Vector3(joint.x,.791,-2.023),.022,.025,PINE)
	for y: float in [-.203,.203]:
		_j.box(p+basis.y*y,Vector3(.379,.029,.037),PINE.darkened(.152),basis)
	for row in 9:
		var axis := p+basis.y*(.16-.04*row)
		_j.tube(axis-Vector3.RIGHT*.181,axis+Vector3.RIGHT*.181,.0031,TIN,-1.,8)
		for bead in 10:
			var crossed := row>=5 and bead<=row-4
			var x := -.164+.027*bead if crossed else .164-.027*(9-bead)
			var tint := INK if bead in [4,5] else LIGHT
			_j.egg(axis+Vector3.RIGHT*x,Vector3(.012,.016,.016),tint,Vector3.ZERO,8)
	# Two worn cloth school bags on the old coat pegs of the bathhouse.
	for i in 2:
		var hook := Vector3(2.506,1.738,-2.71+.371*(i*2+1))
		var low := hook+Vector3(.021,-.446,.035)
		var tint := HEMP if i==0 else INDIGO
		for side: float in [-1.,1.]:
			_j.rail(hook,low+Vector3(.0,.157,.114*side),.021,.031,tint)
		_j.box(low,Vector3(.102,.328,.271),tint)
		_j.box(low+Vector3(-.054,.083,.0),Vector3(.017,.162,.277),tint.lightened(.037))
		_j.box(low+Vector3(-.064,-.009,.0),Vector3(.011,.097,.034),OAK)
		_j.tube(low+Vector3.LEFT*.071,low+Vector3.LEFT*.08,.013,TIN,.014,9)
