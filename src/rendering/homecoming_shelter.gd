extends Node3D
## A temporary roof above a surviving cellar. The borrowed timbers come
## from the Luzhetskaya chronicle. The family and its belongings are fictional.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const Studies := preload("res://src/rendering/study_props.gd")
const BARK := Color(.154,.101,.063,.24)
const PINE := Color(.401,.284,.162,.28)
const OAK := Color(.263,.171,.098,.28)
const EARTH := Color(.113,.079,.047,.79)
const STRAW := Color(.458,.331,.158,.77)
const PATCH := Color(.54,.44,.319,.65)
const CLOTH := Color(.287,.071,.047,.65)
const IRON := Color(.111,.093,.074,.48)
const SOOT := Color(.032,.026,.021,.78)
const LAMP := Vector3(.634,.495,.261)
const HEARTH := Vector3(.55,.008,1.108)
const HEIGHT := 1.53
const PITCH := .475
const LENGTH := 1.846
const WIDTH := .242
const FRONT := .798
var _tool := Joinery.new()
var _rng := RandomNumberGenerator.new()
var _loose: Array[Node3D] = []


func build() -> void:
	if not _loose.is_empty():
		return
	_rng.seed = 194309
	_tool.prepare(GameState.graphics_quality())
	_tool.begin()
	_cellar()
	_frame()
	_pallet()
	_shoe(Vector3(-.171,.029,.798),-.22)
	_shoe(Vector3(-.041,.029,.854),.134)
	_lamp()
	_pot()
	_tool.end(self,"Cellar")
	preload("res://src/rendering/household82.gd").new().place(self,"TiedBedding")
	for i in 3:
		var plank := Node3D.new()
		plank.name = "Plank%d" % (i+1)
		add_child(plank)
		_loose.append(plank)
		_tool.begin()
		_board(Vector3.ZERO,Basis.IDENTITY,PINE.darkened(.055+.09*i))
		_tool.end(plank,"Board")
	Studies.contact(self,"Threshold",Vector3(0,.003,0),Vector2(3.21,2.52))
	Studies.contact(self,"Shoes",Vector3(-.101,.006,.83),Vector2(.44,.402))
	cover(0.)


func cover(t: float) -> void:
	# Leaning flat against the front rafter, the outer board comes off
	# the stack first. Lift clear, roll it face up and lay it ridge to eave.
	# Each pose is absolute, even when resuming or replaying the scene.
	for i in _loose.size():
		var f := clampf(3.*t-i,.0,1.)
		var lift := smoothstep(.074,.485,f)
		var slide := smoothstep(.51,.912,f)
		var land := smoothstep(.655,.958,f)
		var pitch := lerpf(-.817,-PITCH,smoothstep(.196,.585,f))
		var roll := lerpf(-PI*.5,.0,smoothstep(.246,.581,f))
		var yaw := lerpf(-.155,.0,lift)
		var at := Vector3(.134+i*.007,1.445,.975-i*.065)
		at.x *= 1.-lift
		at.z = lerpf(lerpf(at.z,1.259,smoothstep(.0,.301,f)),FRONT-WIDTH*(2.5-i),slide)
		at.y = lerpf(lerpf(at.y,1.91,lift),HEIGHT,land)+.007*sin(PI*smoothstep(.958,1.,f))
		var axes := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,pitch)*Basis(Vector3.RIGHT,roll)
		_loose[i].transform = Transform3D(axes,at)


func _wood(a: Vector3,b: Vector3,r: float) -> void:
	var axis := a.direction_to(b)
	var radius := r*_rng.randf_range(.915,1.04)
	_tool.tube(a,b,r,BARK.lightened(_rng.randf_range(.002,.063)),radius,13)
	# Exposed end grain and strips of peeling bark.
	_tool.tube(b,b+axis*.004,radius*.861,PINE.darkened(.25),radius*.865,13)
	_tool.tube(b+axis*.004,b+axis*.005,radius*.487,OAK,radius*.515,11)
	var frame := Basis(Quaternion(Vector3.BACK,axis))
	for j in (14 if _tool.fine else 7):
		var angle := j*TAU/14.
		var dir := frame*Vector3(cos(angle),sin(angle),0)
		var edge := dir.cross(axis)*r*_rng.randf_range(.046,.176)
		var p := (a+dir*r).lerp(b+dir*radius,_rng.randf_range(.0,.55))
		var q := (a+dir*r).lerp(b+dir*radius,_rng.randf_range(.61,.996))
		_tool.face(p-edge,p+edge,q+edge*.18,q-edge*.18,OAK if j%3 else BARK.darkened(.4))


func _cellar() -> void:
	for i in 14:
		var x := (i-6.5)*.177
		var h := HEIGHT-.53*absf(x)
		_tool.box(Vector3(x,h*.5,-1.685),Vector3(.18,h,.076),OAK.darkened(_rng.randf_range(.21,.564)))
	for s: float in [-1.,1.]:
		for i in 5:
			var p := Vector3(s*1.169,i*.158+.068,-1.784)
			_wood(p,p+Vector3.BACK*_rng.randf_range(2.435,2.575),.087)
		# A bank of turf built up around the sides of the cellar.
		for i in 8:
			var p := Vector3(s*1.29,.0,-1.53+.304*i)
			_tool.egg(p,Vector3(_rng.randf_range(.445,.59),_rng.randf_range(.49,.67),.39),EARTH.lightened(_rng.randf_range(.0,.036)),Vector3(.0,.0,-s*.21),10)
		for j in 290 if _tool.fine else 135:
			var p := Vector3(s*_rng.randf_range(1.154,1.81),-.025,_rng.randf_range(.61,1.26))
			var bend := Vector3(_rng.randf_range(-.093,.096),_rng.randf_range(.055,.269),_rng.randf_range(-.082,.071))
			var tint := Color(.222,.196,.079,.76).lightened(_rng.randf_range(.0,.153))
			var tip := p+bend
			_tool.face(p-Vector3.RIGHT*.006,p+Vector3.RIGHT*.006,tip,tip-Vector3.RIGHT*.001,tint)
		var branch := Vector3(s*1.197,.371,.773)
		var tip := branch+Vector3(s*.485,.667,.107)
		_tool.tube(branch,tip,.023,OAK,.003,8)
		for i in 7:
			var p := branch.lerp(tip,i*.125)
			var q := p+Vector3(s*(.19 if i%2 else -.082),.208,.037)
			_tool.tube(p,q,.009,BARK,.002,7)
			for k in 6:
				_leaf(p.lerp(q,k*.2),k*.49+(.91 if i%2 else 3.8))
	for i in 68:
		var point := Vector3(_rng.randf_range(-1.651,1.624),.008,_rng.randf_range(.86,1.58))
		_leaf(point,i*2.08,true)


func _leaf(p: Vector3,angle: float,fallen := false) -> void:
	var axes := Basis(Vector3.UP,angle) if fallen else Basis(Vector3.BACK,angle)
	var side := axes.x*.026
	var tip := axes.z*.091 if fallen else axes.y*.082
	var mid := p+tip*.497+(Vector3.UP if fallen else Vector3.BACK)*.016
	var tone := Color(.343,.19,.037,.747).lightened(_rng.randf_range(-.085,.129))
	for s: float in [-1.,1.]:
		_tool.face(p,p+tip*.36+side*s,p+tip*.699+side*s*.76,mid,tone)
		_tool.face(mid,p+tip*.699+side*s*.76,p+tip,mid+tip*.28,tone.darkened(.14))


func _frame() -> void:
	for s: float in [-1.,1.]:
		for z: float in [-1.592,-.468,.585]:
			var p := Vector3(s*.918,.0,z)
			_wood(p,p+Vector3(-s*.024,.999,.0),.059)
		for x: float in [.265,.952,1.417]:
			var top := Vector3(s*x,HEIGHT-.105-tan(PITCH)*x,-1.824)
			_wood(top,top+Vector3.BACK*2.651,.073)
		# Front rafter and lashings on both uprights.
		var end := Vector3(s*1.576,.593,.719)
		_wood(Vector3(.0,1.392,.719),end,.072)
		for j in 5:
			var p := Vector3(s*.914,.9+(j-2)*.018,.646)
			_tool.tube(p-Vector3(s*.125,.153,-.14),p+Vector3(s*.125,.094,.141),.008,STRAW,.009,7)
		var plane := Basis(Vector3.BACK,-s*PITCH)
		for j in 11:
			if s>0. and j>=8:
				continue
			var at := Vector3(0,HEIGHT+_rng.randf_range(-.006,.004),FRONT-(10.5-j)*WIDTH)
			if s<.0:
				at += plane.x*(-LENGTH)
			_board(at,plane,OAK.lightened(_rng.randf_range(.01,.109)))
	_wood(Vector3(.0,1.383,-1.874),Vector3(.0,1.383,.827),.079)


func _board(origin: Vector3,axes: Basis,tone: Color) -> void:
	var length := LENGTH+_rng.randf_range(.0,.024)
	var center := origin+axes.x*(length*.5)
	_tool.box(center,Vector3(length,.05,WIDTH-.003),tone,axes)
	for i in 3:
		var u := .22+i*.68
		var dot := origin+axes*Vector3(u,.025,_rng.randf_range(-.071,.079))
		_tool.tube(dot,dot+axes.y*.005,.008,IRON,.007,7)
	for i in 9:
		var p := origin+axes*Vector3(_rng.randf_range(.0,.63),.0256,_rng.randf_range(-.112,.111))
		var q := p+axes.x*_rng.randf_range(.301,1.202)
		_tool.face(p,q,q+axes.z*.001,p+axes.z*.005,tone.darkened(.42))


func _quilt(u: float,v: float) -> Vector3:
	var sides := smoothstep(.374,.518,absf(u-.482))
	var edge := smoothstep(.837,.989,v)
	var pleat := .012*cos(u*24.+v*3.)+.005*sin(35.*v+7.*u)
	return Vector3(-1.045+.926*u+.017*cos(v*9.),.306-.188*maxf(sides,edge)+pleat,-.934+1.516*v-.103*edge+.032*sin(9.*u))


func _pallet() -> void:
	# The straw shows along the foot of the pallet and through the
	# opening below the edge of a striped, repeatedly mended blanket.
	for i in 4:
		var low := Vector3(-.861+.184*i,.068,-1.521)
		_wood(low,low+Vector3.BACK*2.013,.071)
	_tool.box(Vector3(-.577,.184,-.54),Vector3(.687,.116,1.935),STRAW.darkened(.29))
	for i in (545 if _tool.fine else 220):
		var mid := Vector3(_rng.randf_range(-.948,-.182),_rng.randf_range(.143,.249),_rng.randf_range(-1.447,.461))
		var delta := Vector3(_rng.randf_range(-.228,.189),-.079,_rng.randf_range(.0,.227))
		var tip := mid+delta
		var tint := STRAW.lightened(_rng.randf_range(-.12,.166))
		var edge := Vector3(.003,.003,0)
		_tool.face(mid-edge-delta*.76,mid-edge,mid+edge,mid+edge-delta*.76,tint)
		_tool.face(mid-edge,tip,tip+edge,mid+edge,tint)
	for j in 35:
		for i in 26:
			var u := i/26.
			var v := j/35.
			var tint := CLOTH
			if j in [1,3,4,24,26,27,32]:
				tint = PATCH
			if i in [3,20,22]:
				tint = tint.lightened(.113)
			if i>=13 and i<19 and j>=17 and j<22:
				tint = Color(.129,.166,.169,.66)
			_tool.face(_quilt(u,v),_quilt(u,v+1./35),_quilt(u+1./26,v+1./35),_quilt(u+1./26,v),tint)
	for j in 15:
		var u := (13.+j*.4)/26.
		for v: float in [17./35,22./35]:
			var p := _quilt(u,v)+Vector3.UP*.004
			_tool.tube(p,p+Vector3(.007,.0,.02),.002,PATCH,.002,5)
	for j in 61:
		var p := _quilt(j/60.,1.)
		_tool.tube(p,p+Vector3(.005*sin(j),_rng.randf_range(-.064,-.038),.008),.0025,PATCH,.0017,5)
	_tool.egg(Vector3(-.523,.31,-1.224),Vector3(.373,.102,.248),PATCH,Vector3(.068,-.102,.037))
	# A cloth doll. Knotted headscarf, rolled arms, no painted face.
	var head := Vector3(-.377,.443,.106)
	_tool.egg(head+Vector3(.0,-.013,-.012),Vector3(.071,.077,.068),PATCH.darkened(.375))
	_tool.egg(head,Vector3(.05,.061,.055),PATCH)
	var lap := head+Vector3(.049,-.093,.129)
	_tool.tube(head+Vector3(.017,-.048,.039),lap,.03,Color(.122,.196,.165,.65),.082,18)
	for s: float in [-1.,1.]:
		var elbow := head+Vector3(.106*s+.02,-.091,.082)
		_tool.tube(head+Vector3(.015,-.053,.052),elbow,.016,PATCH,.02)
		_tool.egg(elbow,Vector3.ONE*.021,PATCH)


func _shoe(origin: Vector3,yaw: float) -> void:
	var turn := Basis(Vector3.UP,yaw)
	_tool.egg(origin,Vector3(.049,.022,.104),STRAW,Vector3(0,yaw,0),24)
	_tool.egg(origin+turn*Vector3(0,.014,-.028),Vector3(.039,.011,.061),EARTH,Vector3(0,yaw,0))
	_tool.egg(origin+turn*Vector3(0,.009,.048),Vector3(.052,.031,.061),STRAW.darkened(.29),Vector3(0,yaw,0),22)
	# Weave two sets of crossed bands over the toe. The raised braid
	# around the open heel trails off into a loose tie.
	for s: float in [-1.,1.]:
		for i in 5:
			var previous := Vector3.ZERO
			for j in 9:
				var a := PI*j/8.
				var b := (i-2)*.299+cos(a)*s*.369
				var p := origin+turn*Vector3(cos(a)*.053*cos(b),.009+sin(a)*.033*cos(b),.048+.061*sin(b))
				if j:
					_tool.tube(previous,p,.0033,STRAW.lightened(.082 if s>0 else .015),.0033,5)
				previous = p
	for row in 3:
		var last := Vector3.ZERO
		for i in 18:
			var angle := (i/17.-.5)*PI
			var p := origin+turn*Vector3(sin(angle)*.044,.009+row*.009+.002*cos(i*3.),-cos(angle)*.096)
			if i:
				_tool.tube(last,p,.0047,STRAW,.005,6)
			last = p
	_tool.wire([origin+turn*Vector3(.041,.032,-.023),origin+Vector3(.051,-.012,-.082),
			origin+Vector3(.023,-.021,-.131),origin+Vector3(.036,-.02,-.211)],.0029,STRAW)


func _lamp() -> void:
	_tool.box(LAMP+Vector3(.109,-.026,0),Vector3(.652,.052,.389),PINE.darkened(.29))
	for z: float in [.15,.396]:
		_tool.rail(Vector3(1.088,.039,z),Vector3(.384,.442,z),.059,.063,BARK)
	_tool.tube(LAMP,LAMP+Vector3.UP*.078,.081,IRON,.075,24)
	_tool.tube(LAMP+Vector3.UP*.078,LAMP+Vector3.UP*.096,.075,IRON,.026,24)
	_tool.tube(LAMP+Vector3.UP*.096,LAMP+Vector3.UP*.124,.029,IRON,.025)
	_tool.tube(LAMP+Vector3.UP*.282,LAMP+Vector3.UP*.305,.068,IRON,.044,24)
	_tool.tube(LAMP+Vector3.UP*.305,LAMP+Vector3.UP*.337,.041,IRON,.042)
	for side: float in [-1.,1.]:
		var lip := LAMP+Vector3(.075*side,.235,0)
		_tool.wire([LAMP+Vector3(.043*side,.069,.0),LAMP+Vector3(.092*side,.146,.0),
				lip,LAMP+Vector3(.059*side,.291,0)],.008,IRON)
		_tool.tube(lip,LAMP+Vector3(.0,.38,.0),.0024,IRON)
		_tool.tube(LAMP+Vector3(.041*side,.096,.0),LAMP+Vector3(-.053*side,.282,.0),.002,IRON)
	var flame := MeshInstance3D.new()
	flame.name = "Wick"
	flame.mesh = SphereMesh.new()
	flame.scale = Vector3(.043,.114,.046)
	flame.position = LAMP+Vector3.UP*.175
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.,.823,.453)
	hot.emission_enabled = true
	hot.emission = Color(1.,.732,.234)
	hot.emission_energy_multiplier = 1.24
	flame.material_override = hot
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	_warmth("Lamplight",LAMP+Vector3(-.16,.192,.023),Color(1.,.747,.469),.789,2.38)


func _warmth(label: String,at: Vector3,tint: Color,power: float,distance: float) -> void:
	var glow := OmniLight3D.new()
	glow.name = label
	glow.position = at
	glow.light_color = tint
	glow.light_energy = power
	glow.light_specular = .387
	glow.omni_range = distance
	glow.omni_attenuation = .749
	add_child(glow)


func _pot() -> void:
	# A smoke-blackened pot rests on three large stones above the embers.
	var at := HEARTH+Vector3.UP*.154
	for i in 9:
		var angle := TAU*i/9.
		var p := HEARTH+Vector3(cos(angle)*.172,.019,sin(angle)*.172)
		var height := .147 if i%3==0 else .057
		_tool.egg(p,Vector3(.091,height,.093),Color(.114,.1,.082,.77).lightened(.017*i),Vector3(.076,angle,.036),10)
	for i in 9:
		var dir := Vector3(sin(i*1.999),0,cos(i*1.999))
		var low := HEARTH+Vector3.UP*(.023+.008*i)
		_tool.tube(low-dir*.154,low+dir*.182,.027,SOOT,.024,8)
	_tool.tube(at,at+Vector3.UP*.056,.112,IRON,.144,28)
	_tool.tube(at+Vector3.UP*.056,at+Vector3.UP*.181,.144,IRON,.129,28)
	_tool.tube(at+Vector3.UP*.181,at+Vector3.UP*.197,.14,IRON,.14,28)
	_tool.tube(at+Vector3.UP*.196,at+Vector3.UP*.198,.124,SOOT,.124,28)
	for i in 3:
		var p := at+Vector3(.058*cos(i*2.09),.193,.058*sin(i*2.09))
		_tool.egg(p,Vector3(.047,.031,.034),STRAW.darkened(i*.086),Vector3(.15,i*.61,.21))
	var prev := Vector3.ZERO
	for i in 19:
		var a := i*PI/18.
		var p := at+Vector3(.15*cos(a),.142+.179*sin(a),-.068*sin(a))
		if i:
			_tool.tube(prev,p,.0056,IRON,.0056,7)
		if i==0 or i==18:
			_tool.egg(p,Vector3(.024,.018,.018),IRON)
		prev = p
	var fires := Joinery.new()
	fires.prepare(0)
	fires.finish.shader.code = """
shader_type spatial;
render_mode unshaded;
void fragment() {
	float pulse = sin(TIME * 2.71 + COLOR.r * 18.) + .48*cos(TIME * 5.79 + COLOR.r * 32.);
	ALBEDO = vec3(.90,.119,.017) * (.825+.27*pulse);
}
"""
	fires.begin()
	for i in 27:
		var a := TAU*i/27.
		var p := HEARTH+Vector3(.142*cos(a),.08+.029*sin(7.*a),.154*sin(a))
		fires.egg(p,Vector3(.026,.017,.024),Color(_rng.randf(),0.,0.),Vector3(a,a,0),8)
	fires.end(self,"Coals")
	_warmth("Embers",HEARTH+Vector3(-.127,.116,.111),Color(1.,.333,.11),.444,1.109)
