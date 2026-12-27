extends Node3D
## Temporary classroom, autumn 1943. A. K. Gorokhova remembers going
## back to her pre-war teachers in a surviving brick bathhouse beyond
## the bridge at Altukhovo. The layout and the lesson are imagined.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const Studies := preload("res://src/rendering/study_props.gd")
const WOOD := Color(.34,.20,.101,.26)
const PALE := Color(.54,.391,.219,.23)
const IRON := Color(.112,.097,.083,.50)
const PAPER := Color(.81,.68,.432,.75)
const SLATE := Color(.027,.047,.045,.84)
const CHALK := Color(.92,.916,.756,.85)
const INK := Color(.014,.019,.052,.79)
var _mesh := Joinery.new()
var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 194309
	_mesh.prepare(GameState.graphics_quality())
	_mesh.begin()
	_room()
	_window()
	_stove()
	_board()
	_desks()
	_writing_set()
	_mesh.end(self,"Bathhouse")
	preload("res://src/rendering/household82.gd").new().place(self,"FirstLesson")
	_mesh.begin()
	_birches()
	_mesh.end(self,"September")
	$September.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lighting()


func _lighting() -> void:
	# Local lights only. The sun in the rest of the epilogue is independent.
	var sun := SpotLight3D.new()
	sun.name = "WindowLight"
	sun.position = Vector3(-3.85,2.52,-1.45)
	sun.basis = Basis.looking_at(Vector3(0,.71,-.67)-sun.position)
	sun.light_energy = 4.2
	sun.spot_angle = 41.
	sun.spot_angle_attenuation = .56
	sun.spot_attenuation = .46
	sun.spot_range = 9.
	sun.light_color = Color(1.,.876,.676)
	sun.light_specular = .36
	sun.shadow_enabled = _mesh.fine
	sun.shadow_bias = .028
	sun.shadow_normal_bias = .3
	add_child(sun)
	for p: Vector3 in [Vector3(-1.48,1.71,-2.22),Vector3(-1.43,1.32,-.51),Vector3(-3.,2.2,-4.1)]:
		var light := OmniLight3D.new()
		light.position = p
		light.omni_range = 4.7
		light.omni_attenuation = .78
		light.light_specular = .16
		light.light_color = Color(.97,.94,.892)
		light.light_energy = 1.18 if p.x>-2. else 2.45
		add_child(light)


func _room() -> void:
	var lime := Color(.413,.332,.265,.85)
	_mesh.box(Vector3(.5,1.42,-3.39),Vector3(4.62,2.84,.186),lime)
	_mesh.box(Vector3(2.84,1.42,.25),Vector3(.19,2.84,7.27),lime)
	# Staggered courses of hand-made brick and islands of old limewash.
	for row in 33:
		var y := .043+row*.086
		for j in 17:
			var x := -1.857+j*.293+.146*(row%2)
			var tint := Color(.366,.162,.094,.81).lightened(_rng.randf_range(-.16,.145))
			var worn := sin(x*2.35+y*.62)+cos(y*4.-x*1.6)+.21*sin(y*17.+x*14.)
			if worn>.85 or y<.19:
				tint = tint.lerp(lime.lightened(.13),_rng.randf_range(.59,.9))
			_mesh.box(Vector3(x,y,-3.288),Vector3(.285,.079,_rng.randf_range(.025,.044)),tint)
	for j in 25:
		var x := -1.808+j*.19
		_mesh.box(Vector3(x,-.036,.0),Vector3(.187,.072,6.65),WOOD.darkened(_rng.randf_range(.14,.37)))
		_mesh.box(Vector3(x,2.774,.0),Vector3(.188,.068,6.65),WOOD.darkened(.47))
	for z: float in [-3.165,-1.48,.21,1.948]:
		_mesh.box(Vector3(.5,2.649,z),Vector3(4.53,.21,.165),WOOD.darkened(.55))
	_mesh.box(Vector3(.5,.099,-3.221),Vector3(4.53,.198,.087),WOOD.darkened(.51))
	for side: float in [-1.61,2.61]:
		_mesh.box(Vector3(side,1.332,-3.162),Vector3(.143,2.663,.159),WOOD.darkened(.44))
		_mesh.rail(Vector3(side,2.,-3.162),Vector3(side*.63,2.64,-3.162),.116,.122,WOOD.darkened(.4))


func _window() -> void:
	# Cream paint worn down to bare wood. A single pane has been boarded.
	var paint := Color(.621,.599,.46,.31)
	var wall := Color(.41,.364,.292,.82)
	_mesh.box(Vector3(-1.87,.425,.0),Vector3(.29,.85,6.72),wall)
	_mesh.box(Vector3(-1.87,2.516,.0),Vector3(.29,.642,6.72),wall)
	for z: float in [-3.084,1.833]:
		var d := .474 if z<0. else 2.99
		_mesh.box(Vector3(-1.87,1.532,z),Vector3(.29,1.37,d),wall)
	for y: float in [.869,2.165]:
		_mesh.box(Vector3(-1.78,y,-1.25),Vector3(.444,.083,3.246),paint)
	for j in 5:
		_mesh.box(Vector3(-1.83,1.51,-2.833+.796*j),Vector3(.14,1.33,.074),paint)
	_mesh.box(Vector3(-1.83,1.361,-1.244),Vector3(.099,.051,3.182),paint)
	for j in 7:
		var z := -2.806+.444*j
		_mesh.box(Vector3(-1.699,.36,z),Vector3(.061,.722,.104),WOOD.darkened(.27))
	_mesh.box(Vector3(-1.687,.742,-1.248),Vector3(.081,.101,3.29),WOOD)
	_mesh.box(Vector3(-1.583,.848,-1.249),Vector3(.198,.079,3.35),PALE)
	for i in 2:
		_mesh.box(Vector3(-1.732,1.029+.166*i,-2.434),Vector3(.038,.157,.895),WOOD.darkened(.19),Basis(Vector3.RIGHT,.025*i))
		for z: float in [-2.808,-2.045]:
			_mesh.tube(Vector3(-1.716,1.03+.166*i,z),Vector3(-1.708,1.03+.166*i,z),.012,IRON)
	# Outside the aperture, avoid showing distant epilogue geometry.
	var sky := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.size = Vector3(.02,12,29)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.albedo_color = Color(.94,.923,.849)
	panel.material = haze
	sky.mesh = panel
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.position = Vector3(-6.,2.,-4.)
	add_child(sky)


func _birches() -> void:
	for j in 7:
		var root := Vector3(_rng.randf_range(-5.4,-3.3),-.24,-8.7+j*1.37)
		var lean := Vector3(_rng.randf_range(-.3,.3),5.,_rng.randf_range(-.53,.48))
		_mesh.tube(root,root+lean,.133,Color(.649,.63,.521,.74),.052)
		for k in 16:
			var part := _rng.randf_range(.12,.79)
			var p := root+lean*part
			var radius := .137-.081*part
			_mesh.tube(p,p+Vector3.UP*_rng.randf_range(.023,.077),radius,IRON.darkened(.41),radius,8)
			var tip := p+Vector3(_rng.randf_range(-.721,.694),_rng.randf_range(.084,.776),_rng.randf_range(-1.,1.))
			var umber := WOOD.darkened(.624)
			_mesh.tube(p,tip,.027,umber,.006,6)
			for i in 3:
				var a := p.lerp(tip,_rng.randf_range(.22,1.))
				var b := a+Vector3(_rng.randf_range(-.28,.29),_rng.randf_range(-.23,.52),_rng.randf_range(-.33,.456))
				_mesh.tube(a,b,.006,umber,.001,5)
				for leaf in (7 if _mesh.fine else 3):
					var c := a.lerp(b,_rng.randf())+Vector3(.0,_rng.randf_range(-.077,.059),_rng.randf_range(-.08,.08))
					var colour := Color(.699,.33,.041,.88).lerp(Color(.853,.654,.135,.83),_rng.randf())
					_mesh.face(c+Vector3.UP*.062,c+Vector3.BACK*.024,c+Vector3.DOWN*.019,c+Vector3.FORWARD*.032,colour)


func _stove() -> void:
	# A broad brick heater, flue, firebox and a pile of rounded stones.
	var base := Vector3(1.947,0,-2.729)
	var soot := Color(.044,.04,.034,.8)
	var clay := Color(.326,.169,.103,.75)
	_mesh.box(base+Vector3(0,.558,0),Vector3(.874,1.116,.855),Color(.248,.214,.188,.8))
	for row in 13:
		var y := .043+row*.086
		for i in 3:
			var shade := clay.lightened(_rng.randf_range(-.20,.096))
			_mesh.box(base+Vector3((i-1)*.302,y,.439),Vector3(.296,.078,.041),shade)
			_mesh.box(base+Vector3(-.442,y,(i-1)*.29),Vector3(.039,.078,.279),shade)
	_mesh.box(base+Vector3(0,1.128,.0),Vector3(.96,.051,.931),IRON)
	_mesh.box(base+Vector3(.12,1.935,-.258),Vector3(.459,1.655,.307),Color(.388,.332,.265,.8))
	for row in 2:
		var h := .236 if row==0 else .646
		var sz := .156 if row==0 else .419
		var p := base+Vector3(0,h,.469)
		_mesh.box(p,Vector3(.552,sz,.037),IRON.lightened(.06))
		_mesh.box(p+Vector3(0,0,.026),Vector3(.494,sz-.044,.033),soot)
		_mesh.box(p+Vector3(0,0,.046),Vector3(.463,sz-.065,.019),IRON)
		for y: float in [-.31,.31]:
			_mesh.box(p+Vector3(-.233,sz*y,.059),Vector3(.122,.032,.032),IRON.lightened(.055))
		_mesh.box(p+Vector3(.206,0,.079),Vector3(.045,.037,.086),IRON.lightened(.041))
		_mesh.box(p+Vector3(.146,0,.116),Vector3(.132,.032,.02),IRON.lightened(.075))
		for i in 5:
			_mesh.box(p+Vector3(-.129+.051*i,0,.058),Vector3(.019,sz*.322,.008),soot.darkened(.68))
	for i in 26:
		var t := TAU*i/12.3
		var ring := .343 if i<12 else .166
		var at := base+Vector3(cos(t)*ring-.03,1.19+i*.005,sin(t)*ring+.029)
		_mesh.egg(at,Vector3(.126,.079,.084),soot.lightened(_rng.randf_range(.017,.136)),Vector3(.12,t,.24),10)
	for i in 9:
		var at := base+Vector3(-.426+.124*(i%3),.059+.116*floorf(i/3.),.538)
		var end := at+Vector3(_rng.randf_range(-.03,.024),.023,_rng.randf_range(.359,.521))
		_mesh.tube(at,end,.065,WOOD.darkened(.641),.056,8)
		_mesh.tube(end,end+Vector3.BACK*.005,.047,PALE,.044,8)
	# Bucket of staves and two hoops left under a row of coat pegs.
	var bucket := Vector3(1.16,.0,-2.77)
	for i in 14:
		var t := TAU*i/14.
		var dir := Vector3(sin(t),0,cos(t))
		_mesh.box(bucket+dir*.182+Vector3.UP*.17,Vector3(.08,.34,.026),WOOD.lightened(.031*(i%3)),Basis(Vector3.UP,t))
		for y: float in [.067,.277]:
			var a := bucket+dir*.197+Vector3.UP*y
			var b := bucket+dir.rotated(Vector3.UP,TAU/14.)*.197+Vector3.UP*y
			_mesh.rail(a,b,.025,.026,IRON)
	_mesh.tube(bucket+Vector3.UP*.008,bucket+Vector3.UP*.036,.18,WOOD.darkened(.49))
	_mesh.rail(bucket+Vector3(-.07,.06,0),bucket+Vector3(.138,.635,.143),.041,.029,PALE)
	_mesh.box(Vector3(2.648,1.698,-1.543),Vector3(.063,.155,2.786),WOOD)
	for i in 7:
		var bolt := Vector3(2.634,1.69,-2.71+.371*i)
		_mesh.tube(bolt,bolt+Vector3(-.178,.055,0),.017,PALE,.026,9)


func _board() -> void:
	const Z := -3.12
	var rim := WOOD.darkened(.17)
	_mesh.box(Vector3(0,1.43,Z-.035),Vector3(2.076,1.002,.067),SLATE)
	for x: float in [-1.057,1.057]:
		_mesh.box(Vector3(x,1.431,Z-.02),Vector3(.067,1.036,.088),rim)
		for y: float in [.984,1.87]:
			_mesh.tube(Vector3(x,y,Z+.016),Vector3(x,y,Z+.029),.011,IRON)
	for y: float in [.931,1.929]:
		_mesh.box(Vector3(0,y,Z-.02),Vector3(2.061,.066,.088),rim)
	for x: float in [-.732,.732]:
		var nail := Vector3(x*.74,2.233,-3.22)
		_mesh.tube(Vector3(nail.x,nail.y,-3.288),nail,.022,IRON,.016,8)
		_mesh.tube(nail,Vector3(x,1.961,Z-.04),.009,PALE,.009,7)
	_mesh.box(Vector3(.0,.917,Z+.064),Vector3(2.158,.032,.131),WOOD)
	_mesh.box(Vector3(.0,.934,Z+.131),Vector3(2.143,.031,.011),PALE.darkened(.31))
	var cloth := Color(.262,.239,.181,.638)
	for j in 8:
		_mesh.egg(Vector3(-.84+j*.025,.963+.005*sin(j*1.35),Z+.068),Vector3(.038,.031,.052),cloth,Vector3(.19,.0,.22),9)
	for j in 4:
		var a := Vector3(.29+.134*j,.945,Z+.046)
		_mesh.tube(a,a+Vector3(_rng.randf_range(.043,.091),0,_rng.randf_range(-.018,.032)),.011,CHALK,.012,8)
	# The previous exercise has been wiped away in overlapping passes.
	for i in 82:
		var a := Vector3(_rng.randf_range(-.959,.624),_rng.randf_range(1.04,1.826),Z)
		var b := a+Vector3(_rng.randf_range(.049,.348),_rng.randf_range(-.038,.052),0)
		var edge := Vector3.UP*_rng.randf_range(.001,.013)
		_mesh.face(a,b,b+edge,a+edge,SLATE.lightened(_rng.randf_range(.002,.015)))
	_chalk()


# In local chalk units, zero marks the baseline. A slight slant and
# changes in pressure keep the strokes legible without a system font.
const GLYPHS := {
	"К": [[0,0,0,11], [7,11,4,8,2,6,0,5,3,5,7,0]],
	"л": [[0,0,1,1,2,4,3,7,4,7,6,0]],
	"а": [[6,6,4,7,2,7,0,5,0,2,1,0,3,0,5,1,6,3], [6,7,6,1,7,0]],
	"с": [[6,6,5,7,2,7,0,5,0,2,2,0,5,0,6,1]],
	"н": [[0,7,0,0], [0,3,6,4], [6,7,6,0]],
	"я": [[0,0,3,3,2,3,0,4,0,6,2,7,6,7,6,0], [3,3,6,3]],
	"р": [[0,-3,0,7], [0,5,2,7,5,7,6,5,6,2,4,0,2,0,0,1]],
	"б": [[6,11,5,10,2,10,0,8,0,3,1,1,3,0,5,0,6,2,6,5,4,7,2,7,0,5]],
	"о": [[3,7,1,7,0,5,0,2,2,0,4,0,6,2,6,5,5,7,3,7]],
	"т": [[0,7,6,7], [3,7,3,0]]
}


func _chalk() -> void:
	var start := Vector3(-.856,1.521,-3.11)
	for letter in "Классная работа":
		if letter!=" ":
			var floor_line := start+Vector3.UP*_rng.randf_range(-.005,.005)
			for path: Array in GLYPHS[letter]:
				var prev := floor_line
				for i in range(0,path.size(),2):
					var p := floor_line+Vector3(.0127*path[i]+.0023*path[i+1],.015*path[i+1],0)
					if i>0:
						var edge := Vector3.BACK.cross(p-prev).normalized()*_rng.randf_range(.0057,.0074)
						var tint := CHALK.darkened(_rng.randf_range(.0,.182))
						var cap := (p-prev).normalized()*.003
						_mesh.face(prev-edge-cap,p-edge+cap,p+edge+cap,prev+edge-cap,tint)
					prev = p
		start.x += .116


func _desks() -> void:
	# Two short rows of trestle tables and backless benches. The child's
	# exercise book is added independently to the clear central boards.
	for row in 3:
		_table(Vector3(0,0,1.08*row),.705)
		_table(Vector3(1.864,0,1.08*row-.583),.697)
		_bench(Vector3(0,0,.226+row*1.08))
		_bench(Vector3(1.864,0,-.339+row*1.08))
	_table(Vector3(-.735,0,-1.784),.787)
	_bench(Vector3(-.735,0,-2.681))
	var ochre := Color(.412,.227,.075,.63)
	_book(Vector3(-1.064,.787,-2.125),.21,ochre)
	_book(Vector3(-1.075,.818,-2.119),.095,Color(.223,.302,.187,.61))
	_book(Vector3(-1.087,.849,-2.104),-.028,Color(.278,.112,.071,.66))
	_book(Vector3(1.443,.697,-.963),.135,Color(.131,.172,.177,.64))
	_inkwell(Vector3(1.725,.697,-1.113))
	_inkwell(Vector3(-.242,.787,-2.002))
	for i in 6:
		_mesh.box(Vector3(-.595,.789+i*.0022,-2.063),Vector3(.34,.002,.237),PAPER.darkened(_rng.randf_range(.047,.154)),Basis(Vector3.UP,_rng.randf_range(-.079,.088)))
	# An old folding rule across the register.
	_mesh.box(Vector3(-.564,.809,-2.063),Vector3(.38,.014,.032),PALE,Basis(Vector3.UP,.23))
	for side: float in [-1.,1.]:
		var pin := Vector3(-.564,.818,-2.063)+Vector3(.167*side,0,0).rotated(Vector3.UP,.23)
		_mesh.tube(pin-Vector3.UP*.004,pin,.008,IRON)


func _table(at: Vector3, top: float) -> void:
	for i in 3:
		var offset := at+Vector3(.0,top-.026,-.52+i*.2)
		var hue := WOOD.lightened(_rng.randf_range(.02,.071))
		_mesh.box(offset,Vector3(1.46,.052,.199),hue)
		for edge: float in [-1.,1.]:
			_mesh.box(offset+Vector3(0,.024,edge*.098),Vector3(1.456,.003,.003),hue.lightened(.067))
			for j: float in [-1.,1.]:
				var pin := offset+Vector3(.618*edge,.0265,j*.063)
				_mesh.tube(pin-Vector3.UP*.002,pin,.0053,IRON.darkened(.41),.0042,7)
	_mesh.box(at+Vector3(0,top-.104,-.07),Vector3(1.294,.112,.032),WOOD.darkened(.29))
	_mesh.box(at+Vector3(0,top-.104,-.577),Vector3(1.294,.112,.032),WOOD.darkened(.29))
	for s: float in [-1.,1.]:
		var leg := at+Vector3(.617*s,0.,-.319)
		_mesh.box(leg+Vector3(0,top-.094,0),Vector3(.068,.084,.524),WOOD.darkened(.26))
		for d: float in [-1.,1.]:
			_mesh.rail(leg+Vector3(.019*s,.009,.246*d),leg+Vector3(.0,top-.053,.194*d),.066,.064,WOOD.darkened(.16))
		_mesh.box(leg+Vector3(0,.158,0),Vector3(.061,.086,.51),WOOD.darkened(.36))
	_mesh.box(at+Vector3(0,.153,-.355),Vector3(1.221,.067,.058),WOOD.darkened(.31))


func _bench(at: Vector3) -> void:
	_mesh.box(at+Vector3.UP*.398,Vector3(1.368,.046,.255),WOOD.lightened(.042))
	_mesh.box(at+Vector3.UP*.282,Vector3(1.149,.093,.041),WOOD.darkened(.27))
	for side: float in [-1.,1.]:
		var foot := at+Vector3(.577*side,0,0)
		_mesh.box(foot+Vector3.UP*.194,Vector3(.074,.371,.211),WOOD.darkened(.12))


func _book(at: Vector3, angle: float, cover: Color) -> void:
	var turn := Basis(Vector3.UP,angle)
	var paper := PAPER.darkened(.162)
	_mesh.box(at+Vector3.UP*.015,Vector3(.177,.024,.247),paper,turn)
	for y: float in [.0015,.0285]:
		_mesh.box(at+Vector3.UP*y,Vector3(.184,.003,.255),cover,turn)
	for i in 6:
		var corner := at+turn*Vector3(.0003,.0075+.003*i,.0005)
		_mesh.box(corner,Vector3(.177,.00057,.247),paper.darkened(.17),turn)
	var edge := at+turn*Vector3(-.084,.0155,0)
	_mesh.box(edge,Vector3(.022,.031,.256),cover.darkened(.29),turn)
	for z: float in [-.094,-.086,.092]:
		_mesh.box(edge+turn*Vector3(.0,0,z),Vector3(.023,.0316,.003),cover.lightened(.187),turn)
	var label := at+turn*Vector3(.008,.0304,-.062)
	_mesh.box(label,Vector3(.099,.0006,.054),PAPER.darkened(.14),turn)
	_mesh.box(label+Vector3.UP*.0004,Vector3(.093,.0004,.047),cover.darkened(.31),turn)
	_mesh.box(label+Vector3.UP*.0008,Vector3(.090,.0004,.044),PAPER.darkened(.12),turn)
	for i in 2:
		_mesh.box(label+turn*Vector3(0,.00115,-.004+.013*i),Vector3(.071,.00025,.0008),cover,turn)
	var tail := at+turn*Vector3(.023,.014,.12)
	_mesh.rail(tail,tail+turn*Vector3(-.013,-.012,.041),.009,.002,cover)


func _inkwell(at: Vector3) -> void:
	# Broad, heavy pot with a narrow mouth, pale ceramic and a tide mark.
	var cream := Color(.707,.691,.569,.88)
	_mesh.tube(at,at+Vector3.UP*.008,.037,cream.darkened(.296),.039,24)
	_mesh.tube(at+Vector3.UP*.008,at+Vector3.UP*.049,.039,cream,.033,28)
	_mesh.tube(at+Vector3.UP*.049,at+Vector3.UP*.058,.033,cream.lightened(.11),.022,28)
	_mesh.tube(at+Vector3.UP*.058,at+Vector3.UP*.064,.019,cream.darkened(.153),.021,22)
	_mesh.tube(at+Vector3.UP*.064,at+Vector3.UP*.069,.023,cream,.022,24)
	_mesh.tube(at+Vector3.UP*.069,at+Vector3.UP*.0695,.0153,INK,.0153,26)
	_mesh.tube(at+Vector3.UP*.0696,at+Vector3.UP*.0699,.0117,INK.darkened(.753),.0117,24)
	for i in 5:
		var start := at+Vector3(-.009,.069,.009)
		var angle := _rng.randf_range(-1.26,.45)
		var end := start+Vector3(0,.0007,.009).rotated(Vector3.UP,angle)
		_mesh.rail(start,end,.0016,.00055,INK)
	Studies.contact(self,"PotShadow",at,Vector2(.137,.133))


func _writing_set() -> void:
	var stack := Vector3(-.461,.705,-.412)
	_book(stack,.108,Color(.345,.099,.063,.64))
	_book(stack+Vector3(.004,.031,-.003),-.148,Color(.104,.201,.198,.61))
	Studies.contact(self,"BookShadow",stack,Vector2(.317,.407),.063)
	var pot := Vector3(.394,.705,-.504)
	_inkwell(pot)
	for i in 11:
		var p := pot+Vector3(_rng.randf_range(-.039,.061),.0004,_rng.randf_range(.049,.081))
		var r := _rng.randf_range(.0004,.0032)
		_mesh.tube(p-Vector3.UP*.001,p,r,INK,r,8)
	# Wooden dip pen. Both shoulders of the nib converge at the slit.
	var nib := Vector3(.343,.7096,-.239)
	var dir := Vector3(.568,.0,-.823).normalized()
	var crosswise := Vector3.UP.cross(dir)
	var brass := Color(.492,.308,.112,.452)
	var shaft := nib+dir*.043
	var end := nib+dir*.173
	_mesh.tube(shaft,end,.0057,Color(.24,.094,.035,.23),.0035,16)
	_mesh.tube(shaft-dir*.019,shaft,.0049,brass,.00586,16)
	for v: float in [.002,.015]:
		_mesh.tube(shaft-dir*v,shaft-dir*(v+.001),.0058,IRON,.0058,16)
	_mesh.egg(end,Vector3(.0036,.0039,.0038),brass,Vector3.ZERO,12)
	var tip := nib-Vector3.UP*.0041
	for s: float in [-1.,1.]:
		var outer := crosswise*.0044*s
		var mouth := nib+dir*.026
		var middle := nib+dir*.014+Vector3.UP*.002
		var gap := crosswise*.00036*s
		_mesh.face(tip+gap,middle+gap,middle+outer-Vector3.UP*.003,tip+gap*2.,IRON)
		_mesh.face(middle+gap,mouth+Vector3.UP*.003,mouth+outer,middle+outer-Vector3.UP*.003,IRON)
	Studies.contact(self,"PenShadow",nib+dir*.085-Vector3.UP*.0046,Vector2(.027,.225),-.604)
	# Shallow knife marks in the varnish.
	for j in 17:
		var x := _rng.randf_range(.342,.673)
		var p := Vector3(x if j%2==0 else -x,.7053,_rng.randf_range(-.581,-.082))
		var length := _rng.randf_range(.012,.053)
		_mesh.rail(p,p+Vector3(length,.0,.017*sin(1.2*j)),.0009,.0006,PALE.darkened(.076))
