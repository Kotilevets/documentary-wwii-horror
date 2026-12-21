extends Node3D
## The recorder sits flat in the album's frame (+Z up, +Y away from
## the listener). Dimensions below are in millimetres, public points in m.
const Bench := preload("res://src/rendering/camp_photographer.gd").Joinery
const IVORY := Color(.744,.663,.486,.72)
const LIGHT := Color(.891,.803,.632,.75)
const EDGE := Color(.444,.333,.207,.76)
const TEAL := Color(.048,.129,.14,.78)
const GREEN := Color(.097,.24,.234,.73)
const DEEP := Color(.012,.035,.043,.75)
const INK := Color(.017,.019,.017,.71)
const RED := Color(.691,.047,.013,.75)
const HONEY := Color(.927,.398,.054,.72)
const STEEL := Color(.448,.422,.372,.48)
const SATIN := Color(.689,.615,.45,.48)
const BRASS := Color(.513,.266,.072,.48)
const CASE := Color(.258,.095,.032,.22)
const DARK := Color(.094,.032,.014,.22)
const FITTING := Color(.122,.091,.055,.49)
const RUBBER := Color(.016,.012,.011,.64)
const OXIDE := Color(.072,.026,.014,.71)
const GUIDE := Vector2(66,-46)
const CENTRE := Vector2(89,54)
const RADII := Vector2(58,23)
const KEY_X := [54.,-54.,-18.,18.]
const TOP := 96.
var _bench := Bench.new()
var _spools: Array[Node3D] = []
var _packs: Array[Node3D] = []
var _keys: Array[Node3D] = []
var _scale_needle := Node3D.new()
var _bulb := StandardMaterial3D.new()
var _strip := ImmediateMesh.new()
var _tape := StandardMaterial3D.new()
var _last := Vector2(-1,-1)


static func key_at(mode: int) -> Vector3:
	return Vector3(KEY_X[clampi(mode,0,3)],-111.,96.)*.001


static func tip_at(thread: float) -> Vector3:
	var t := clampf(thread,.0,1.)
	var lift := smoothstep(.095,.26,t)*(1.-smoothstep(.74,.81,t))
	return _leader(t)+Vector3.BACK*.007*lift


static func _leader(t: float) -> Vector3:
	# The first guide turns the leader towards the exposed head.
	if t<.22:
		var s := t/.22
		return Vector3(-103.,-30.,TOP).bezier_interpolate(
				Vector3(-94,-36,101),Vector3(-82,-43,99),Vector3(-72,-51.29,TOP),s)*.001
	if t<.26:
		var a := lerpf(-2.419,-PI*.5,(t-.22)/.04)
		return Vector3(-66+8.*cos(a),-46+8.*sin(a),TOP)*.001
	if t<=.74:
		return Vector3(275.*(t-.5),-54.,TOP)*.001
	if t<.78:
		var a := lerpf(-PI*.5,-.7227,(t-.74)/.04)
		return Vector3(66+8.*cos(a),-46+8.*sin(a),TOP)*.001
	# Lift over the flange and tuck the leader into the take-up slot.
	return Vector3(72,-51.29,TOP).bezier_interpolate(
			Vector3(102,-29,122),Vector3(100,12,110),Vector3(89,31,TOP),(t-.78)/.22)*.001


func build(quality: int) -> void:
	_bench.prepare(quality)
	_bench.begin()
	_casework()
	_head_block()
	_gauge()
	_controls()
	_bench.end(self,"Cabinet")
	for i in 2:
		_spool(i)
	for i in 4:
		_key(i)
	_bench.begin()
	_box(0,15,0,.79,32,.53,INK)
	_box(0,30,.0,1.1,5,.62,RED)
	_bench.end(_scale_needle,"Pointer")
	add_child(_scale_needle)
	_scale_needle.position = Vector3(-126,-113,85.3)*.001
	var band := MeshInstance3D.new()
	add_child(band)
	band.name = "Leader"
	band.mesh = _strip
	_tape.vertex_color_use_as_albedo = true
	_tape.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tape.roughness = .42
	sample(0,0,0,0,0)


func sample(thread: float, travel: float, mode: int, level: float, press: float) -> void:
	var active := clampi(mode,0,3)
	var t := clampf(thread,.0,1.)
	var seconds := clampf(travel,0.,75.) if t>=1. else .0
	# At 19 cm/s the same length leaves one reel and lands on the other.
	# Integrate 1/r over that length rather than assuming a constant rpm.
	var length := seconds*190.
	var area := length*.08/PI
	var radii := Vector2(sqrt(RADII.x*RADII.x-area),sqrt(RADII.y*RADII.y+area))
	for i in 2:
		var ratio := radii[i]/RADII[i]
		_packs[i].scale = Vector3(ratio,ratio,1.)
		_spools[i].rotation.z = 2.*length/(RADII[i]+radii[i])
	for i in 4:
		_keys[i].position = key_at(i)
		if i==active:
			_keys[i].position.z -= .006*clampf(press,.0,1.)
	var signal_level := clampf(level,.0,1.) if active in [1,3] else .0
	_scale_needle.rotation.z = lerpf(.91,-.91,sqrt(signal_level))
	_bulb.emission_enabled = active==1
	_bulb.emission_energy_multiplier = 3.7+.82*signal_level
	_bulb.albedo_color = Color("ff5736") if active==1 else Color("87150b")
	if _last!=Vector2(t,seconds):
		_last = Vector2(t,seconds)
		_ribbon(t,radii,seconds)


func _box(x: float, y: float, z: float, w: float, h: float, d: float, tone: Color, angle := .0) -> void:
	_bench.box(Vector3(x,y,z)*.001,Vector3(w,h,d)*.001,tone,Basis(Vector3.BACK,angle))


func _disc(x: float, y: float, z: float, h: float, r: float, color: Color, tip := -1., n := 36) -> void:
	_bench.tube(Vector3(x,y,z)*.001,Vector3(x,y,z+h)*.001,r*.001,color,
			tip*.001 if tip>0. else -1.,n)


func _screw(x: float, y: float, z: float, angle: float) -> void:
	_disc(x,y,z,.54,2.28,FITTING,-1,16)
	_disc(x,y,z+.54,.59,2.09,STEEL,1.5,16)
	_box(x,y,z+1.19,3.1,.45,.14,INK,angle)


func _label(parent: Node3D, value: String, x: float, y: float, z: float, size_mm: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = value
	label.font_size = 64
	label.pixel_size = size_mm*.001/64.
	label.position = Vector3(x,y,z)*.001
	label.modulate = Color(color,1.)
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)


# Round the four upright edges and cut a small bevel along the top face.
func _slab(x: float, y: float, z: float, width: float, depth: float, h: float,
		r: float, tone: Color, bevel := .68) -> void:
	var old := Vector3.ZERO
	var inner := Vector3.ZERO
	var up := Vector3.BACK*(h-bevel)*.001
	var centre := Vector3(x,y,z+h)*.001
	var n := 7 if _bench.fine else 4
	for i in 4*(n+1)+1:
		var q := (i/(n+1))%4
		var a := .5*PI*(q+float(i%(n+1))/n)
		var d := Vector3(cos(a),sin(a),0.)
		var p := Vector3(x+(width*.5-r)*(1 if q in [0,3] else -1),
				y+(depth*.5-r)*(1 if q<2 else -1),z)
		var edge := (p+d*r)*.001
		var lip := (p+Vector3.BACK*h+d*(r-bevel))*.001
		if i:
			_bench.face(old,edge,edge+up,old+up,tone)
			_bench.face(old+up,edge+up,lip,inner,tone)
			_bench.face(inner,lip,centre,centre,tone)
		old = edge
		inner = lip


func _ring(z: float, h: float, r0: float, r1: float, tone: Color, n: int) -> void:
	var up := Vector3.BACK*h*.001
	for i in n:
		var u := Vector3(cos(TAU*i/n),sin(TAU*i/n),0.)
		var v := Vector3(cos(TAU*(i+1)/n),sin(TAU*(i+1)/n),0.)
		var p := Vector3.BACK*z
		var a := (p+u*r0)*.001
		var b := (p+u*r1)*.001
		var c := (p+v*r1)*.001
		var d := (p+v*r0)*.001
		_bench.face(a+up,b+up,c+up,d+up,tone)
		_bench.face(b,c,c+up,b+up,tone)
		_bench.face(d,a,a+up,d+up,tone)
		_bench.face(d,c,b,a,tone)


func _casework() -> void:
	for side: float in [-1.,1.]:
		for end: float in [-1.,1.]:
			_disc(159*side,117*end,0,9,10,RUBBER,13)
	_slab(0,0,7,381,289,8,21,DARK,1.6)
	_slab(0,0,14,385,293,52,22,CASE,2.)
	_slab(0,0,16,386,294,2.6,22,BRASS,.31)
	_slab(0,0,58,386,294,4,21,DARK)
	_slab(0,0,62,388,296,2.3,22,SATIN,.46)
	_slab(0,0,64,390,300,14.5,23,IVORY,3.2)
	_slab(0,0,78.5,371,281,1.5,15,EDGE,.38)
	_slab(0,0,80,368,278,1.8,14,LIGHT,.37)
	_slab(0,47,81.8,356,175,1.8,12,DEEP,.48)
	_slab(0,47,83.6,353,172,1.7,11,TEAL,.65)
	# Recessed leather carrying strap with two brass saddles.
	_box(0,-147.7,37,257,2,33,DARK)
	_box(0,-149.,37,172,5,19,RUBBER)
	for h: float in [30.,44.]:
		_box(0,-151.62,h,157,.4,.9,BRASS)
	for i in 2:
		var side := float(i*2-1)
		_box(93*side,-148,37,25,7.9,24,BRASS)
		_box(93*side,-152,37,17,1.2,16,STEEL)
		_bench.tube(Vector3(.093*side,-.152,.037),Vector3(.093*side,-.154,.037),.004,FITTING)
		for j in 6:
			_box((118+6*j)*side,-146.62,37,2.2,.54,19,INK)
		for end: float in [-1,1]:
			_screw(176*side,130*end,81.84,.39+side*.16)
		for j in 14:
			_box(192.63*side,38+j*5,37,.57,2.1,24,INK)
		var x := CENTRE.x*side
		_disc(x,54,85.38,.52,77.9,GREEN,-1,84)
		_disc(x,54,85.93,.51,76.7,DEEP,-1,84)
		_disc(x,54,86.5,.42,74.9,INK,-1,84)
		_disc(x,54,87,3,20,STEEL,19,48)
		_screw(169*side,91,85.45,side*.53)
		_screw(169*side,9,85.45,.34)
	# Speed selector between the supply and take-up reels.
	_disc(0,49,85.34,1.,12.,DEEP)
	_disc(0,49,86.34,5.3,9.,STEEL,8.)
	_disc(0,49,91.64,1.,7.7,INK)
	_box(0,49,93.,3.8,14,2,EDGE,-.62)
	_box(3,53.2,94.12,.9,4.7,.33,IVORY,-.62)
	_label(self,"19",6,64,85.65,4.6,LIGHT)
	_label(self,"9,5",-5,33,85.65,4.6,LIGHT)
	# Circular grille perforations on a contrasting lacquered insert.
	_slab(134,-53,82,83,54,4.8,10,TEAL,1.2)
	_slab(134,-53,86.8,80,51,1.3,8,STEEL,.49)
	for row in 9:
		for col in 15-(row%2):
			var x := 134.+4.96*(col-7)+2.48*(row%2)
			var y := -53.+4.88*(row-4)
			if absf(x-134)>33 and absf(y+53)>18:
				continue
			_disc(x,y,88.16,.23,1.49,INK,-1,10)
	# Headphone socket and the side-mounted microphone cable gland.
	_slab(-133,-45,81.92,82,34,5.6,8,TEAL,.86)
	_disc(-156,-45,87.55,1.,11.,INK)
	_disc(-156,-45,88.55,2.,8.7,SATIN,7.8)
	_disc(-156,-45,90.55,.36,5.91,RUBBER)
	for i in 5:
		var a := PI*(.25*i-.5)
		_disc(-156-3.88*cos(a),-45+3.88*sin(a),91.,.29,.85,STEEL,-1,10)
	_label(self,"ТЕЛЕФОНЫ",-121,-45,87.89,5.8,IVORY)
	var socket := Vector3(.192,.035,.038)
	for k in 3:
		var start := socket+Vector3.RIGHT*(.003*k)
		_bench.tube(start,start+Vector3.RIGHT*.003,.008-.0016*k,STEEL if k==0 else RUBBER,-1,20)


func _head_block() -> void:
	# The head and pressure pad bracket the 6.35 mm ribbon at y=-54.
	_slab(0,-35,82,108,34,14.6,6,DEEP,1.2)
	_slab(0,-35,96.6,107,33,5.4,6,STEEL,1.2)
	_slab(0,-35,102.,104,30,1.2,5,TEAL,.54)
	_box(0,-44,103.3,63,.63,.28,SATIN)
	_label(self,"РАССВЕТ   205",0,-34,103.52,9.3,IVORY)
	for s: float in [-1.,1.]:
		_screw(s*45.,-35,103.26,.57*s)
		_disc(s*66,-46.,82.,8.,11.,INK)
		_disc(s*66,-46.,90.,11.,7.68,STEEL)
		_disc(s*66,-46.,101.,1.,8.8,FITTING,8.5)
		_disc(s*66,-46.,102.,.74,6.82,SATIN)
		_screw(s*66,-46,102.75,.77*s)
		_box(s*22,-51.8,95,16,3.3,12,SATIN)
	_box(-22,-53.59,95,1.7,.4,9,INK)
	_box(22,-53.59,95,1.7,.4,9,INK)
	_slab(-8,-62,82,46,10,12,4,TEAL,1.12)
	_box(-8,-56.1,94.6,36,3.1,7,RUBBER)
	for x: float in [-25.,9.]:
		_screw(x,-62,94.1,.39)
	_disc(42,-49.33,82,20,4.22,STEEL)
	_disc(42,-62.,82.,16.,7.55,RUBBER)
	_disc(42,-62.,98.,1.,4.,STEEL)
	_screw(42,-62.,99.,-.6)


func _gauge() -> void:
	_slab(-126,-92.5,81.88,95.,54.,1.85,8.,BRASS)
	_slab(-126,-92.5,83.74,91.5,51.,.73,7.,INK,.28)
	_slab(-126,-92.5,84.47,85.,45.,.49,4.,LIGHT,.2)
	for j in 31:
		var a := .975-1.95*j/30.
		var major := j%5==0
		var d := 35. if major else 36.65
		var shade := RED if j>=23 else INK
		_box(-126-d*sin(a),-113+d*cos(a),85.07,.76 if major else .46,5. if major else 2.,.16,shade,a)
		if major:
			_label(self,["−20","−10","−7","−5","−3","0","+3"][j/5],
					-126.-29.*sin(a),-113+29.*cos(a),85.24,3.81,shade)
		var w := 38.18
		_box(-126.-w*sin(a),-113.+w*cos(a),85.04,2.54,.81,.16,shade,a)
	_label(self,"дБ",-126,-102,85.18,5.5,INK)
	_disc(-126,-113,85.68,1.,4.,FITTING)
	_disc(-126,-113,86.68,.7,2.,STEEL)
	# Recording lamp under a convex red lens.
	_disc(-157,-130,81.9,2.6,7.2,BRASS,6.4)
	_disc(-157,-130,84.51,.72,5.64,DEEP)
	var lens := MeshInstance3D.new()
	var glass := SphereMesh.new()
	glass.radius = .0051
	glass.height = .0102
	glass.material = _bulb
	lens.mesh = glass
	lens.position = Vector3(-.157,-.13,.085)
	lens.scale.z = .57
	_bulb.emission = Color(1.,.047,.006)
	_bulb.roughness = .21
	add_child(lens)
	_label(self,"З А П И С Ь",-123,-130,82.12,6.33,TEAL)


func _controls() -> void:
	_slab(0,-110,81.93,154,45,4.6,5.,FITTING)
	_slab(0,-110,86.54,149,41,1.2,4.,RUBBER)
	for i in 4:
		_label(self,["СТОП","ЗАПИСЬ","НАЗАД","ПУСК"][i],KEY_X[i],-80.,82.15,5.33,TEAL)
	for k in 2:
		var x := 105.+47.*k
		var y := -109.
		_disc(x,y,81.89,1.3,16.9,FITTING)
		_disc(x,y,83.2,12.,15.8,TEAL,14.,42)
		_disc(x,y,95.23,1.44,14.,STEEL,13.3,42)
		_disc(x,y,96.71,.56,11.34,IVORY,-1,42)
		for j in 32:
			var a := TAU*j/32.
			_box(x+14.96*cos(a),y+14.96*sin(a),88.9,1.07,1.05,10.,DEEP,a)
		for j in 17:
			var a := 2.3-4.6*j/16.
			_box(x-19.*sin(a),y+19.*cos(a),82.04,.74,4. if j%4==0 else 2.,.35,TEAL,a)
		var turn := .56 if k else -.83
		_box(x-7.*sin(turn),y+7.*cos(turn),97.39,1.42,9.58,.41,RED,turn)
		_label(self,"ТЕМБР" if k else "ГРОМКОСТЬ",x,-132,82.12,5.48,TEAL)


func _key(i: int) -> void:
	var key := Node3D.new()
	_keys.append(key)
	add_child(key)
	_bench.begin()
	_slab(0,0,-10,33.5,34.,9.92,4.3,RED if i==1 else IVORY,2.)
	for j in 3:
		_box(0,-8.6-j*2.45,.1,24,.76,.44,BRASS if i==1 else EDGE)
	match i:
		0:
			_box(0,3,.1,11.,11.,.32,DEEP)
		1:
			_disc(0,3,.04,.37,6.22,LIGHT)
		2,3:
			var dir := -1. if i==2 else 1.
			var w := 9. if i==2 else 12.
			for j in (2 if i==2 else 1):
				var x := -9.+10.*j if i==2 else -5.
				if i==2:
					x += w
				var a := Vector3(x,-4.,.23)*.001
				var b := Vector3(x,10.,.23)*.001
				var c := Vector3(x+w*dir,3.,.23)*.001
				if dir<0.:
					_bench.face(a,b,c,c,DEEP)
				else:
					_bench.face(a,c,b,b,DEEP)
	_bench.end(key,"Transport")


func _spool(i: int) -> void:
	var spool := Node3D.new()
	_spools.append(spool)
	add_child(spool)
	spool.position = Vector3(-CENTRE.x if i==0 else CENTRE.x,CENTRE.y,TOP)*.001
	var n := 96 if _bench.fine else 64
	_bench.begin()
	var tint := IVORY if i==0 else Color(.674,.632,.501,.75)
	for z: float in [-6.,4.]:
		# Two matching flanges with three curved, open sectors.
		_ring(z,2.5,66.,73.,tint,n)
		_ring(z,2.55,16.,27.,tint,n)
		for j in 3:
			_spoke(z,j*TAU/3.+PI*.5,tint)
	_ring(6.51,.39,71.22,72.05,LIGHT,n)
	_ring(6.51,.24,66.68,67.17,EDGE,n)
	_ring(6.58,.37,24.23,25.14,LIGHT,n)
	_disc(0,0,-5.,11.8,21.72,tint,-1.,60)
	_disc(0,0,6.83,.43,17.,GREEN,-1.,48)
	_disc(0,0,7.26,1.11,13.,DEEP,-1.,48)
	_disc(0,0,8.38,1.7,10.3,STEEL,8.7,42)
	_disc(0,0,10.14,1.21,6.46,SATIN,5.5,36)
	_disc(0,0,11.38,.38,3.36,FITTING)
	for j in 3:
		var a := j*TAU/3.+PI*.5
		var d := Vector2.from_angle(a)
		var body := d*48.
		_box(body.x,body.y,6.65,29.4,1.18,.38,EDGE,a)
		_box(body.x-d.y*2.,body.y+d.x*2.,6.61,25.,.57,.37,LIGHT,a)
		_box(11.*d.x,11.*d.y,8.83,6.9,4.68,1.38,STEEL,a)
		_disc(d.x*20.,d.y*20.,6.94,.31,1.88,FITTING,-1.,12)
		_disc(d.x*20.,d.y*20.,7.26,.24,1.16,SATIN,-1.,10)
	# Sector markings make both direction and speed readable.
	_box(0.,53.,6.9,12.,13.,.41,RED if i==0 else TEAL)
	_box(0.,53.,7.14,2.43,9.,.31,LIGHT)
	_box(0.,-24.9,6.72,2.38,4.1,.45,INK)
	_bench.end(spool,"Flanges")
	var pack := Node3D.new()
	spool.add_child(pack)
	_packs.append(pack)
	_bench.begin()
	var r := RADII[i]
	_disc(0,0,-3.11,6.22,r,OXIDE,-1.,n)
	# Fine rings on the visible edge of oxide tape.
	if _bench.fine:
		for j in (14 if i==0 else 3):
			var ring := r*(1.-.041*j)-.32
			_ring(3.17,.08,ring-.31,ring,Color(.187,.068,.023,.77),n)
	_bench.end(pack,"Winding")


func _spoke(z: float, angle: float, tint: Color) -> void:
	var up := Vector3.BACK*.0025
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	for i in 14:
		var t := i/13.
		var r := lerpf(24.4,68.2,t)
		var half_span := .163+.248*pow(1.-t,5.)+.141*pow(t,6.)
		var roll := angle+.107*sin(PI*t)
		var left := roll+half_span
		var right := roll-half_span
		var a := Vector3(cos(left)*r,sin(left)*r,z)*.001
		var b := Vector3(cos(right)*r,sin(right)*r,z)*.001
		if i>0:
			_bench.face(prev_a+up,prev_b+up,b+up,a+up,tint)
			_bench.face(prev_b,prev_a,a,b,tint)
			_bench.face(prev_b,prev_b+up,b+up,b,tint)
			_bench.face(prev_a,a,a+up,prev_a+up,tint)
		prev_a = a
		prev_b = b


static func _point(p: Vector2) -> Vector3:
	return Vector3(p.x,p.y,TOP)*.001


static func _tangent(delta: Vector2, r: float) -> Vector2:
	var along := r/delta.length()
	var out := Vector2(-delta.y,delta.x).normalized()
	return delta.normalized()*along+out*sqrt(maxf(.0,1.-along*along))


func _ribbon(thread: float, radii: Vector2, seconds: float) -> void:
	# Solve both external tangents as tape passes between the two packs.
	var left := Vector2(-1,1)
	var path := PackedVector3Array()
	if thread<.22:
		var end := _leader(thread)*1000.
		var t := _tangent(Vector2(-end.x,end.y)-CENTRE,radii.x)
		path.append(_point((CENTRE+t*radii.x)*left))
		path.append(end*.001)
	else:
		var t := _tangent(GUIDE-CENTRE,radii.x-8.)
		path.append(_point((CENTRE+t*radii.x)*left))
		var angle := (t*left).angle()
		for i in 8:
			var u := minf(1.,(thread-.22)/.04)*i/7.
			path.append(_point(GUIDE*left+Vector2.from_angle(lerpf(angle,-PI*.5,u))*8.))
		if thread>.26:
			path.append(_leader(minf(.74,thread)))
		if thread>.74:
			t = _tangent(GUIDE-CENTRE,radii.y-8.)
			angle = lerpf(-.7227,t.angle(),smoothstep(.79,1.,thread))
			for i in range(1,8):
				var u := minf(1.,(thread-.74)/.04)*i/7.
				path.append(_point(GUIDE+Vector2.from_angle(lerpf(-PI*.5,angle,u))*8.))
		if thread>.78:
			var endpoint := _leader(thread)
			var settle := smoothstep(.86,1.,thread)
			var contact := _point(CENTRE+t*radii.y)
			var guide := path[-1]
			for i in range(1,9):
				var u := i/8.
				var curve := _leader(lerpf(.78,thread,u))
				path.append(curve.lerp(guide.lerp(contact,u),settle))
			if settle>.0:
				var seat := smoothstep(.0,.35,seconds)
				for i in range(1,8):
					var u := i/7.
					var p := _point(CENTRE+Vector2.from_angle(lerpf(angle,-PI*.5,u*(1.-seat)))*radii.y)
					path.append(endpoint.lerp(p,settle))
				if settle<1.:
					path.append(endpoint)
	# Raise only the free end over the head while it is between the
	# fingers. Already threaded tape remains seated against the guides.
	if thread<.81:
		var tip := tip_at(thread)
		var lift := tip.z-path[-1].z
		var span := .0
		if path.size()>1:
			var gap := path[-2].distance_to(path[-1])
			if gap>.029:
				var tail := path[-1]
				var direction := tail.direction_to(path[-2])
				path.insert(path.size()-1,tail+direction*.028)
				path.insert(path.size()-1,tail+direction*.014)
		for i in range(path.size()-1,-1,-1):
			if i:
				var gap := path[i].distance_to(path[i-1])
				path[i].z += lift*(1.-smoothstep(.0,.028,span))
				span += gap
				if span>.028:
					break
		path[-1] = tip
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_tape)
	var walked := minf(.08,seconds*.19)
	for i in range(path.size()-1,0,-1):
		var a := path[i]
		var b := path[i-1]
		var length := a.distance_to(b)
		if length<.000001:
			continue
		var remaining := length
		while remaining>.000001:
			var tint := OXIDE
			var segment := remaining
			for marker: Array in [[.009,RED],[.013,IVORY],[.029,HONEY]]:
				if walked<float(marker[0])-.0000001:
					tint = marker[1]
					segment = minf(segment,float(marker[0])-walked)
					break
			var after := a.lerp(b,segment/remaining)
			_slice(a,after,tint)
			a = after
			remaining -= segment
			walked += segment
	_strip.surface_end()


func _slice(a: Vector3, b: Vector3, tone: Color) -> void:
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.BACK).normalized()
	var up := side.cross(axis)*.003175
	# A narrow reflected glint along the upper edge helps a vertical
	# ribbon remain readable when the listener leans over the controls.
	var edge := side*.00058
	_quad(a-up,b-up,b+up,a+up,tone)
	_quad(a+up+edge,b+up+edge,b+up-edge,a+up-edge,tone.lightened(.14))


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_strip.surface_set_normal((b-a).cross(c-a).normalized())
	_strip.surface_set_color(Color(tint,1.))
	for p: Vector3 in [a,c,b,a,d,c]:
		_strip.surface_add_vertex(p)
