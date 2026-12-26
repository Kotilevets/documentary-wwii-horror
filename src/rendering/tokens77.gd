extends Node3D
## Small, non-blocking still lifes. All geometry is local to the support.
## The two-stack shelter has its own, fixed external dimensions.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const WOOD := Color(.248,.162,.09,.19)
const OAK := Color(.105,.068,.036,.19)
const ASH := Color(.367,.264,.155,.19)
const BARK := Color(.084,.06,.044,.19)
const STEEL := Color(.279,.284,.272,.52)
const IRON := Color(.063,.066,.059,.52)
const BRASS := Color(.526,.344,.107,.52)
const INK := Color(.021,.017,.013)
const PAPER := Color(.727,.647,.489)
const FLAX := Color(.404,.289,.151,.647)
const LINEN := Color(.646,.577,.449,.647)
const INDIGO := Color(.087,.139,.166,.647)
const MOSS := Color(.116,.149,.106,.647)
const RED := Color(.318,.062,.032,.647)
const HEIGHT := {"paper":.801,"bucket":.601,"cloth":.64,"ball":.718,
	"plank":.652,"clock":.68,"doll":.592}
var _j: Joinery
var _cut := 0
var _piece: MeshInstance3D


func build(role: String, variant: int) -> void:
	if _piece:
		_piece.free()
	_cut = posmod(variant,3)
	_j = Joinery.new()
	_j.prepare(1)
	_j.begin()
	if role=="cover":
		for row in 2:
			for col in 2:
				var p := Vector3((col-.5)*1.4,.775*row,.0)
				_case(p,1.4,.775,1.2,posmod(row+2*col+_cut,3))
	else:
		var y: float = HEIGHT.get(role,.801)
		var top := Vector3.UP*y
		var support := posmod(_cut+HEIGHT.keys().find(role),3)
		if role=="plank" and support==1:
			support = 2
		match support:
			0:
				_case(Vector3.ZERO,.814,y,.64,_cut)
			1:
				_stump(y)
			2:
				_bench(y)
		match role:
			"bucket": _bucket(top)
			"cloth": _clothes(top)
			"ball": _ball(top)
			"plank": _boards(top)
			"clock": _clock(top)
			"doll": _doll(top)
			_: _paper(top)
	_j.end(self,"StillLife")
	_piece = get_child(-1) as MeshInstance3D
	_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_j = null


# Box edges sit flush with the limits used by the patrol's occlusion test.
func _case(p: Vector3, w: float, h: float, d: float, style: int) -> void:
	var r := .036
	var plank := WOOD.darkened(.16*style)
	_j.box(p+Vector3.UP*(.5*h),Vector3(w-2.*r-.012,h-.014,d-2.*r-.012),OAK)
	for i in 6:
		var at := p+Vector3(.0,h*(i+.5)/6.,.0)
		_j.box(at,Vector3(w-.056,h/6.-.006,d-2.*r),plank.darkened(.076*(i%3)+.09))
	for s: float in [-1.,1.]:
		for t: float in [-1.,1.]:
			_j.box(p+Vector3(.5*s*(w-.083),.5*h,.5*t*(d-r)),
					Vector3(.083,h,r),OAK.lightened(.023*style))
		for y: float in [.045,h-.045]:
			_j.box(p+Vector3(.0,y,.5*s*(d-r)),Vector3(w-.166,.09,r),plank)
			_j.box(p+Vector3(.5*s*(w-r),y,.0),Vector3(r,.09,d-2.*r),plank)
		var x := (.5*w-.129)*(1. if style==1 else -1.)
		var brace := Vector3(2.*x,h-.26,.0)
		var slash := p+Vector3(.0,h*.5,.5*s*(d-r))
		_j.box(slash,Vector3(brace.length(),.073,r-.007),ASH.darkened(.17*style),
				Basis(Vector3.BACK,atan2(brace.y,brace.x)))
		for t: float in [-1.,1.]:
			var pin := slash+brace*.455*t+Vector3(.0,.0,.013*s)
			_j.tube(pin,pin+Vector3(.0,.0,.005*s),.013,IRON,.012,6)
	for i in 5:
		_j.box(p+Vector3(.0,h-.018,(i-2.)*(d-.073)/5.),
				Vector3(w-.076,.036,(d-.073)/5.-.004),plank.darkened(.024*i))


func _bench(y: float) -> void:
	for s: float in [-1.,1.]:
		for t: float in [-1.,1.]:
			var foot := Vector3(s*.416,.006,t*.239)
			var joint := Vector3(s*.376,y-.048,t*.185)
			_j.rail(foot,joint,.069,.076,OAK)
		_j.box(Vector3(s*.375,y-.091,.0),Vector3(.084,.081,.51),WOOD)
		_j.box(Vector3(s*.396,y*.379,.0),Vector3(.067,.064,.435),WOOD)
	_j.box(Vector3(.0,y*.379,.0),Vector3(.82,.049,.081),OAK)
	for i in 3:
		_j.box(Vector3(.0,y-.026,(i-1)*.177),Vector3(1.071,.052,.171),WOOD.darkened(.069*i))
		for s: float in [-1.,1.]:
			var p := Vector3(s*.374,y,(i-1)*.177)
			_j.tube(p,p+.002*Vector3.UP,.006,IRON,.006,6)


func _stump(y: float) -> void:
	_j.tube(Vector3.ZERO,Vector3.UP*(y-.007),.346,BARK,.281,20)
	for i in 20:
		var a := i*TAU/20.
		var dir := Vector3(sin(a),.0,cos(a))
		var low := dir*(.323+.129*absf(sin(i*3.721)))+Vector3.UP*.075
		var high := dir*(.265+.009*sin(.717*i))+Vector3.UP*(y-.044-.048*absf(cos(i)))
		_j.tube(low,high,.073,BARK.lightened(.017*(i%3)),.038,6)
	_j.tube(Vector3.UP*(y-.008),Vector3.UP*y,.28,ASH,.278,22)
	for i in 7:
		var inner := .024+i*.036
		_j.tube(Vector3.UP*(y-.001),Vector3.UP*(y+.0018-.00024*i),inner,
				WOOD.lightened(.071*(i%2)),inner,23)


func _paper(p: Vector3) -> void:
	# Several folded sheets, a sealed triangle and an unpainted pencil.
	for i in 4:
		var rot := Basis(Vector3.UP,.32*sin(i*2.7+.51*_cut))
		_j.box(p+Vector3(.0,.004+.006*i,.0),Vector3(.315,.006,.374),
				PAPER.darkened(.151-.041*i),rot)
	var a := p+Vector3(-.133,.026,-.175)
	var b := p+Vector3(.14,.026,-.175)
	var c := p+Vector3(.14,.08,.008)
	var d := p+Vector3(-.133,.08,.008)
	_j.face(a,b,c,d,PAPER)
	_j.face(d,c,p+Vector3(.14,.032,.18),p+Vector3(-.133,.032,.18),PAPER.darkened(.045))
	for i in 9:
		var at := a.lerp(d,.13+i*.093)+Vector3(.025,.002,.0)
		_j.box(at+Vector3(.089,.0,.0),Vector3(.199-.063*(i%3),.002,.003),
				INK.lightened(.054*(i%4)),Basis(Vector3.RIGHT,-.285))
	var out := p+Vector3(.0,.041,.177)
	_j.face(d,c,out,out,PAPER.lightened(.064))
	_j.rail(d,out,.004,.004,WOOD)
	_j.rail(c,out,.004,.004,WOOD)
	_j.tube(out+Vector3(.0,.003,-.043),out+Vector3(.0,.018,-.043),.023,RED,.02,11)
	_pencil(p+Vector3(-.204,.013,.022))


func _pencil(p: Vector3) -> void:
	var dir := Vector3(.32,.0,1.).normalized()
	_j.tube(p-.11*dir,p+.09*dir,.011,RED,.011,6)
	_j.tube(p+.09*dir,p+.115*dir,.011,ASH,.003,6)
	_j.tube(p+.115*dir,p+.122*dir,.003,INK,.001,6)


func _bucket(p: Vector3) -> void:
	var n := 28
	var metal := STEEL.darkened(.043*_cut)
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		var u := Vector3(sin(a),.0,cos(a))
		var v := Vector3(sin(b),.0,cos(b))
		var top := p+Vector3.UP*.317
		_j.face(p+.126*u,p+.126*v,top+.182*v,top+.182*u,metal.darkened(.058*(i%2)))
		for shift: float in [.012,.265,.317]:
			var r := .129+.177*shift
			var h := p+Vector3.UP*shift
			_j.face(h+r*u,h+r*v,h+r*v+Vector3.UP*.014,h+r*u+Vector3.UP*.014,IRON)
	_j.tube(p,p+Vector3.UP*.009,.124,IRON,.124,26)
	_j.tube(p+Vector3.UP*.204,p+Vector3.UP*.206,.159,Color(.044,.109,.147,.55),.159,28)
	var last := p+Vector3(.186,.287,.0)
	for i in range(1,21):
		var theta := PI*i/20.
		var next := p+Vector3(.186*cos(theta),.287+.219*sin(theta),-.03*sin(theta))
		_j.tube(last,next,.005,IRON,.005,6)
		last = next
	_j.tube(p+Vector3(-.061,.5,-.029),p+Vector3(.061,.5,-.029),.017,WOOD,.017,10)
	for side: float in [-1.,1.]:
		_j.egg(p+Vector3(.178*side,.289,.0),Vector3(.019,.023,.022),IRON,Vector3.ZERO,8)


func _clothes(p: Vector3) -> void:
	var palette := [MOSS,LINEN,INDIGO,RED]
	for i in 4:
		var swatch: Color = palette[(i+_cut)%palette.size()]
		var offset := Vector3(.012*cos(i*3.),.041+.078*i,.0)
		var rot := Basis(Vector3.UP,.115*sin(i*1.72))
		var radius := .23-.017*i
		_j.box(p+offset,Vector3(radius*2.,.078,.258),swatch,rot)
		for s: float in [-1.,1.]:
			var edge := p+offset+rot*Vector3(.0,.0,.129*s)
			_j.tube(edge-rot.x*radius,edge+rot.x*radius,.0375,swatch,.0375,14)
			if s<.0:
				_j.rail(edge-rot.x*radius-rot.z*.035,edge+rot.x*radius-rot.z*.035,
						.007,.009,swatch.darkened(.41))
	# Parcel cord with a tied bow. Follow the narrowing bundle at the front.
	for s: float in [-1.,1.]:
		var start := p+Vector3(s*.078,.0,-.172)
		var knot := p+Vector3(s*.078,.317,-.172)
		_j.wire([start,knot,knot+Vector3(.0,.0,.344),start+Vector3(.0,.0,.344)],.006,FLAX)
		_j.egg(knot+Vector3(.0,.004,.094),Vector3(.023,.016,.014),FLAX,Vector3.ZERO,10)
		_j.wire([knot+Vector3(.0,.004,.094),knot+Vector3(.051,.037,.119),
				knot+Vector3(.044,.014,.15),knot+Vector3(-.051,.004,.079)],.005,FLAX)


func _rag(theta: float, meridian: float) -> Vector3:
	var squash := .154*(.98+.034*sin(3.*meridian)+.015*cos(13.*theta+meridian))
	return squash*Vector3(cos(theta)*cos(meridian),.954*sin(theta),cos(theta)*sin(meridian))


func _ball(p: Vector3) -> void:
	var center := p+Vector3.UP*.14
	var palette := [RED,LINEN,MOSS,FLAX,INDIGO,LINEN,RED,INDIGO]
	for i in 8:
		var a := i*TAU/8.
		var b := a+TAU/8.
		var shade: Color = palette[(i+_cut)%palette.size()]
		for j in 12:
			var u := PI*(j/12.-.5)
			var v := u+PI/12.
			for k in 3:
				var l := lerpf(a,b,k/3.)
				var r := lerpf(a,b,(k+1)/3.)
				_j.face(center+_rag(u,l),center+_rag(v,l),
						center+_rag(v,r),center+_rag(u,r),shade)
			_j.tube(center+_rag(u,a),center+_rag(v,a),.0025,FLAX,.0025,5)
	_j.egg(center+Vector3.UP*.14,Vector3(.036,.012,.033),LINEN,Vector3.ZERO,9)


func _boards(p: Vector3) -> void:
	for i in 4:
		var rot := Basis(Vector3.UP,.071*sin(i*3.86+_cut))
		var at := p+Vector3(.033*cos(i*4.77),.022+.045*i,.0)
		var size := Vector3(.683-i*.061,.044,.231)
		_j.box(at,size,ASH.darkened(.058*i),rot)
		for j in 7:
			var end := at+rot*Vector3(.0,.0,(j-3.)*.03)
			_j.box(end+rot.x*.5*size.x,Vector3(.003,.028,.002),WOOD,rot)
	# Mallet with a worn handle and a small cluster of offcuts.
	var a := p+Vector3(-.233,.21,-.055)
	var b := p+Vector3(.119,.21,.012)
	_j.tube(a,b,.021,WOOD,.014,9)
	_j.box(b,Vector3(.081,.067,.196),OAK,Basis(Vector3.UP,.197))
	for i in 4:
		var at := p+Vector3(.093*i-.149,.014,-.174)
		_j.box(at,Vector3(.063,.025,.048),ASH,Basis(Vector3.UP,i*1.1))


func _clock(p: Vector3) -> void:
	var face := p+Vector3(.0,.193,.0)
	var brass := BRASS.darkened(.097*_cut)
	for s: float in [-1.,1.]:
		var foot := p+Vector3(s*.117,.013,.0)
		_j.tube(foot,face+Vector3(s*.071,-.093,.0),.014,brass,.012,9)
		_j.egg(foot,Vector3(.024,.012,.026),brass,Vector3.ZERO,10)
		var angle := Vector3(.74*s,1.,.0).normalized()
		var base := face+.189*angle
		_j.tube(face+.141*angle,base,.011,IRON,.011,9)
		_j.egg(base,Vector3(.081,.041,.067),brass,Vector3(.0,.0,-.634*s),16)
		_j.tube(base-.017*angle,base-.009*angle,.082,IRON,.083,18)
		_j.egg(base+.042*angle,Vector3.ONE*.014,brass,Vector3.ZERO,9)
	_j.tube(face+Vector3.BACK*.056,face+Vector3.FORWARD*.053,.154,brass,.154,34)
	_j.tube(face+Vector3.FORWARD*.051,face+Vector3.FORWARD*.065,.157,IRON,.157,34)
	_j.tube(face+Vector3.FORWARD*.065,face+Vector3.FORWARD*.069,.142,PAPER,.142,40)
	_j.tube(face+Vector3.UP*.154,face+Vector3.UP*.212,.006,IRON,.006,8)
	_j.tube(face+Vector3(-.021,.214,.0),face+Vector3(.021,.214,.0),.014,brass,.014,8)
	var dial := face+Vector3.FORWARD*.071
	for i in 60:
		var a := TAU*i/60.
		var major := i%5==0
		var rot := Basis(Vector3.BACK,a)
		var tick := Vector3(.009,.029,.003) if major else Vector3(.003,.008,.003)
		_j.box(dial+rot.y*(.116 if major else .127),tick,INK,rot)
	var hour := Vector3(-.052,.049,-.003)
	var minute := Vector3(.081,.058,-.003)
	_j.rail(dial,dial+hour,.014,.006,INK)
	_j.rail(dial,dial+minute,.011,.006,INK)
	_j.egg(dial+Vector3.FORWARD*.005,Vector3.ONE*.012,brass,Vector3.ZERO,10)


func _doll(p: Vector3) -> void:
	var dress: Color = [RED,INDIGO,MOSS][_cut]
	var center := p+Vector3.UP*.359
	_j.tube(p,p+Vector3.UP*.251,.148,dress,.071,20)
	_j.tube(p+Vector3.UP*.058,p+Vector3.UP*.075,.142,LINEN,.136,20)
	_j.tube(p+Vector3.UP*.123,p+Vector3.UP*.139,.12,FLAX,.115,20)
	_j.egg(center+Vector3(.0,.01,.025),Vector3(.131,.144,.129),dress.darkened(.17),Vector3.ZERO,17)
	_j.egg(center+Vector3.FORWARD*.032,Vector3(.108,.113,.099),LINEN,Vector3.ZERO,21)
	_j.egg(center+Vector3(.0,-.114,-.115),Vector3(.032,.023,.024),dress,Vector3.ZERO,10)
	for s: float in [-1.,1.]:
		var arm := p+Vector3(s*.167,.145,-.057)
		var cuff := p+Vector3(s*.196,.129,-.097)
		_j.tube(p+Vector3(s*.039,.224,.0),arm,.046,dress,.038,9)
		_j.tube(arm,cuff,.041,LINEN,.038,9)
		_j.egg(cuff,Vector3(.044,.041,.042),LINEN,Vector3.ZERO,11)
		var side := center+Vector3(s*.119,.002,-.053)
		_j.tube(side,center+Vector3(.0,.098,-.084),.024,dress,.026,12)
		_j.tube(side,center+Vector3(.0,-.114,-.115),.022,dress,.019,12)
		_j.egg(center+Vector3(s*.04,.008,-.124),Vector3(.007,.009,.006),INK,Vector3.ZERO,8)
		_j.egg(p+Vector3(s*.068,.037,-.121),Vector3(.04,.037,.084),BARK,Vector3.ZERO,11)
		_j.tube(center+Vector3(s*.024,-.032,-.123),center+Vector3(.0,-.04,-.126),.003,RED,.003,6)
