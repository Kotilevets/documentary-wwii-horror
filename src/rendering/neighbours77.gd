extends Node3D
## Single-surface close-up figures. Clothes, boots and eyes use the village
## rig. The caller owns world motion and the timebase (including pause).
const People := preload("res://src/rendering/village_people.gd")
const Portrait := preload("res://src/rendering/street_portrait.gd")
const STATURE := {
	"grandma":.947, "mother":.987, "teacher":1.056, "girl":.763,
	"boy":.817, "neighbour":1.022, "guard":1.084, "father":1.067
}
const FABRIC := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float edge=1.;
uniform float maturity=0.;
""" + Portrait.MOTION + """
void fragment() {
	vec3 base=COLOR.rgb;
	if(COLOR.a<.65){
		float l=portrait(COLOR,UV);
		float skin=1.-step(.4,COLOR.g);
		float lip=1.-smoothstep(1.,8.,abs(UV.y+42.+.035*UV.x+.0025*UV.x*UV.x));
		lip*=1.-smoothstep(16.,32.,abs(UV.x));
		float blush=smoothstep(22.,44.,abs(UV.x))*(1.-smoothstep(5.,27.,abs(UV.y+4.)));
		vec3 hue=mix(vec3(1.,.738,.568),vec3(1.,.526,.425),lip+.39*blush);
		float x=abs(UV.x);
		float crease=abs(UV.y-14.+.012*(x-39.)*(x-39.));
		float wrinkles=(1.-smoothstep(1.,3.,crease))*smoothstep(25.,38.,x)*(1.-smoothstep(49.,62.,x));
		float cheek=1.-smoothstep(.76,3.8,abs(x-19.+.317*(UV.y+14.)));
		wrinkles+=cheek*smoothstep(-62.,-44.,UV.y)*(1.-smoothstep(-18.,-7.,UV.y));
		l*=1.-.24*maturity*wrinkles*skin;
		base=l*mix(vec3(1.,.926,.85),hue,skin);
	}else{
		vec2 grain=UV*810.;
		float detail=1.-smoothstep(.2,2.,length(fwidth(grain)));
		float weave=sin(1.7*grain.x)*cos(1.77*grain.y);
		float nap=fract(52.982*fract(dot(floor(grain),vec2(.06711,.00583))))-.5;
		base*=.996+detail*(.028*weave+.125*nap);
	}
	float rim=1.-abs(dot(NORMAL,VIEW));
	ALBEDO=base;
	EMISSION=base*(.029+.103*rim*rim*rim);
	ROUGHNESS=.88;
}
"""
static var _models: Dictionary = {}
static var _weave: Shader
var _actor: People.Walker
var _role := ""
var _phase := .0
var _stride := .0
var _shift := .0
var _previous := Vector3.ZERO
var _last_time := -1.
var _voice := .0
var _gesture := .0
var _gaze := Vector2.ZERO


func build(role: String, variant: int) -> void:
	if _actor:
		_actor.free()
	_role = role if STATURE.has(role) else "neighbour"
	var quality := GameState.graphics_quality()
	var cut := posmod(variant,3)
	var key := "%s/%d/%d" % [_role,cut,mini(quality,1)]
	if not _weave:
		_weave = Shader.new()
		_weave.code = FABRIC
	if not _models.has(key):
		_models[key] = Tailor.new().sew(_role,cut,quality)
	_actor = People.Walker.new()
	_actor.name = "Villager"
	add_child(_actor)
	var fit := People.Role.ESCORT if _role=="guard" else People.Role.KERCHIEF
	_actor.fit(fit,_weave,quality,_models[key])
	_actor.height = float(STATURE[_role])*(.989+.011*cut)
	_actor.scale = Vector3.ONE*_actor.height
	_actor.reveal(1.)
	_actor.fabric.set_shader_parameter("maturity",1. if _role=="grandma" else .42 if _role in ["teacher","neighbour"] else .0)
	_shift = 1.917*STATURE.keys().find(_role)+variant*2.347
	_stride = (1.092 if _role=="grandma" else 1.297+.059*sin(_shift))*_actor.height
	_last_time = -1.
	pose(.0,.0,.0,.0,global_position+Vector3.UP*1.37-global_basis.z*9.)


func pose(clock: float, walking: float, talking: float, alarm: float, target: Vector3) -> void:
	var pace := clampf(walking,.0,1.)
	var tense := clampf(alarm,.0,1.)
	var dt := clock-_last_time
	var delta := global_position-_previous
	delta.y = .0
	var reset := _last_time<.0 or dt<.0 or dt>.46 or delta.length_squared()>.95
	if reset:
		_phase = fposmod(_shift,1.)
		_voice = .0
		_gesture = .0
		_gaze = Vector2.ZERO
	elif pace>.001:
		# Drive stance length by actual displacement even on slow turns.
		_phase = fposmod(_phase+delta.length()/_stride,1.)
	_previous = global_position
	_last_time = clock
	var step := clampf(dt,.0,.18)
	var level := clampf(talking,.0,1.)
	_voice = level if reset else lerpf(_voice,level,1.-exp(-35.*step))
	_gesture = move_toward(_gesture,clampf(level*4.,.0,1.),step*(3.43 if level>.08 else .93))
	var t := clock+_shift
	var breath := sin(t*2.13)+.18*sin(4.26*t+.52)
	var weight := -sin(TAU*(_phase-.022))*pace
	var dip := cos(2.*TAU*(_phase-.037))*pace
	var forward := cos(TAU*_phase)*pace
	var idle := sin(t*.888)*(1.-pace)
	var waiting := sin(t*.474)*.61+.28*sin(.747*t)
	var old := _role=="grandma"
	var guard := _role=="guard"
	var lean := (-.137 if old else -.029)-.061*pace-.091*tense-.024*_gesture
	var roll := -.038*weight+.015*idle
	var sway := .032*weight+.024*idle
	var root := Vector3(sway,.814-.018*dip-.026*tense-.009*absf(idle),.0)
	var toward := to_local(target)-Vector3(.0,1.51,-.059)*_actor.height
	var yaw := atan2(-toward.x,-toward.z)
	var focus := (1.-smoothstep(2.55,5.9,toward.length()))*(1.-smoothstep(1.25,2.24,absf(yaw)))
	if guard:
		focus *= tense
	var pitch := atan2(toward.y,Vector2(toward.x,toward.z).length())
	var aim := Vector2(clampf(yaw,-1.02,1.02),clampf(pitch,-.465,.487))
	var glance := Vector2((.73 if guard else .24)*waiting,-.021+.042*idle)
	var wanted := glance.lerp(aim,focus)
	_gaze = wanted if reset else _gaze.lerp(wanted,1.-exp(-7.3*step))
	var back := Basis.from_euler(Vector3(lean+.008*breath,.078*forward+.19*_gaze.x,roll))
	var hips := Basis.from_euler(Vector3(0.,-.092*forward,.036*weight))
	var neck := root+back*Vector3(0.,.674+.003*breath,-.036)
	var chin := _gaze.y-.034*_gesture*sin(t*8.6)-.041*tense-.012*dip
	var head := Basis.from_euler(Vector3(chin,_gaze.x*.92,.038*idle+.017*weight))
	_actor._joint(0,root,back)
	_actor._joint(1,neck,head)
	_actor.expression(t,tense,(_gaze*.65+(wanted-_gaze)*2.).clamp(Vector2(-2,-2),Vector2(2,2)))
	_actor.fabric.set_shader_parameter("speech",_voice)
	var load_at := Vector3(.0,.288+.006*breath+.047*tense,-.272)
	if guard:
		_actor._joint(2,root+back*load_at,back)
	var hem := .0
	for j in 2:
		var s := j*2.-1.
		var cycle := fposmod(_phase+.5*j,1.)
		var knee := _foot(j,s,cycle,pace,root+hips*Vector3(.098*s,.0,.0))
		hem = maxf(hem,-(back.transposed()*(knee-root)).z)
		var shoulder := root+back*Vector3(.19*s,.461+.004*breath+.012*tense,.0)
		var hand := _hand(t,j,s,cycle,pace,tense,load_at)
		var fold := smoothstep(-.068,.15,hand.y)
		var pole := Vector3(.32*s,-.87*fold,1.-.63*fold)
		_actor._bend(3+2*j,shoulder,root+back*hand,pole,.31)
	if not guard:
		# The skirts share the same rig as the coat. Guide the front of
		# the hem past the nearest knee while leaving the waistband still.
		_actor._joint(2,root+back*Vector3(0.,.0,-maxf(.0,hem-.024)),back)


func _hand(t: float, j: int, s: float, cycle: float, pace: float, alarm: float, load_at: Vector3) -> Vector3:
	var swing := cos(TAU*(cycle-.042))*pace
	var hand := Vector3(s*(.261+.017*alarm),-.074+.057*swing*swing,-.056+.211*swing)
	if _role=="guard":
		return load_at+Vector3(.202*s,.022+.079*s,-.028)
	if _role=="teacher" and j==1:
		return Vector3(.133,.194,-.249)
	if _role=="grandma" and j==1:
		return Vector3(-.011,.172+.009*sin(t*2.),-.235)
	var talk := _gesture*(1.-pace*.72)*(1.-alarm*.6)
	if j==0:
		# Open hand toward the listener. The elbow folds before the palm lifts.
		var offer := Vector3(-.178-.044*cos(t*2.3),.238+.051*sin(t*3.1),-.348-.019*cos(t*4.9))
		if _role=="neighbour":
			offer = Vector3(-.039,.591+.006*sin(t*5.),-.202)
		elif _role=="girl" or _role=="boy":
			offer = Vector3(-.093,.361+.032*sin(t*3.1),-.238)
		hand = hand.lerp(offer,talk)
	else:
		hand.x += .048*talk
	hand = hand.lerp(Vector3(.073*s,.224+.072*s,-.224),alarm*(1.-.74*pace))
	return hand


func _foot(j: int, s: float, cycle: float, pace: float, hip: Vector3) -> Vector3:
	var support := .544
	var swing := clampf((cycle-support)/(1.-support),.0,1.)
	var lift := sin(PI*swing)*pace
	var stride := _stride/_actor.height
	var z := stride*(cycle-.5*support-smoothstep(.0,1.,swing))*pace
	var roll := .17*(1.-smoothstep(.0,.11,cycle))-.35*smoothstep(support-.137,support,cycle)
	var heel := .058 if roll>0. else -.171
	if swing>0.:
		var tilt := smoothstep(.19,.86,swing)
		roll = lerpf(-.35,.17,tilt)
		heel = lerpf(-.171,.058,tilt)
	var pivot := Vector3(.0,-.079,heel)
	var foot := Basis(Vector3.RIGHT,roll*pace)
	var ankle := Vector3(s*(.112+.018*lift),.079+lift*.099,z+.029*s*(1.-pace))
	ankle += pivot-foot*pivot
	var axis := hip.direction_to(ankle)
	var fold := sqrt(maxf(.0012,.373*.373-.25*hip.distance_squared_to(ankle)))
	var knee := .5*(hip+ankle)+Vector3(.056*s,.0,-1.).slide(axis).normalized()*fold
	_actor._segment(7+j*3,hip,knee,.412)
	_actor._segment(8+j*3,knee,ankle,.412)
	_actor._joint(9+j*3,ankle,Basis(Vector3.UP,-.094*s)*foot)
	return knee


# The street mesh already has a pleated coat, seams, collar, headscarf,
# helmet and webbing. Add details specific to people the boy knows by sight.
class Tailor extends People.Pattern:
	const PALETTE := {
		"grandma":[Color(.108,.083,.061),Color(.464,.402,.316)],
		"mother":[Color(.155,.174,.159),Color(.274,.132,.096)],
		"teacher":[Color(.063,.074,.081),Color(.165,.142,.118)],
		"girl":[Color(.194,.089,.073),Color(.563,.479,.341)],
		"boy":[Color(.229,.185,.134),Color(.081,.091,.092)],
		"neighbour":[Color(.171,.119,.076),Color(.194,.161,.127)],
		"guard":[Color(.07,.084,.073),Color(.061,.069,.056)],
		"father":[Color(.119,.142,.138),Color(.095,.087,.073)]
	}
	const HAND := Color(.377,.267,.199)
	const LEATHER := Color(.047,.031,.023)
	const METAL := Color(.163,.151,.113)
	const LINEN := Color(.554,.464,.338)
	const BLACK := Color(.022,.019,.016)
	var person := ""
	var young := false
	var which := 0
	var sewing_hem := false

	func point(at: Vector3, normal: Vector3, uv: Vector2, c: Color) -> void:
		if sewing_hem:
			var drop := clampf((.02-at.y)*2.97,.0,1.)
			var portion := drop*smoothstep(.019,.087,-at.z)
			surface.set_bones(PackedInt32Array([0,2,0,0]))
			surface.set_weights(PackedFloat32Array([1.-portion,portion,.0,.0]))
		super.point(at,normal,uv,c)

	func sew(id: String, cut: int, quality: int) -> ArrayMesh:
		person = id
		fine = quality>0
		which = cut
		guard = person=="guard"
		young = person=="boy" or person=="girl"
		kerchief = person in ["grandma","mother","girl"]
		role = People.Role.ESCORT if guard else People.Role.KERCHIEF if kerchief else People.Role.YOUTH
		coat = PALETTE[id][0]*(.89+.11*cut)
		coat.a = 1.
		scarf = PALETTE[id][1]*(1.09-.09*cut)
		scarf.a = 1.
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bind(0)
		sewing_hem = not guard
		_jacket()
		if not guard:
			_finish_clothes()
		sewing_hem = false
		_bind(1)
		_head()
		if guard:
			_bind(2)
			_sling()
		for j in 2:
			_limb(j)
		return surface.commit()

	func _finish_clothes() -> void:
		if kerchief:
			# Plain cotton apron, ties and a turned, double stitched hem.
			var linen := coat.lightened(.158 if person=="grandma" else .067)
			var rows := [[-.322,.219,.199,.023],[-.3,.215,.198,.02],
					[-.287,.21,.201,.02],[-.266,.205,.198,.021],[-.05,.182,.176,.01],[.074,.146,.168,.002]]
			for k in range(rows.size()-1):
				var shade := scarf.darkened(.42) if k==1 else linen
				for i in 22:
					var a := i/11.-1.
					var b := a+1./11.
					face(_apron(rows[k],a),_apron(rows[k+1],a),_apron(rows[k+1],b),_apron(rows[k],b),shade)
			egg(Vector3(.0,.067,.0),Vector3(.194,.029,.21),linen,Vector3.ZERO,19)
			egg(Vector3(.0,.064,.175),Vector3(.049,.039,.037),linen,Vector3.ZERO,10)
			for s: float in [-1.,1.]:
				rail(Vector3(.0,.061,.17),Vector3(s*.091,-.135,.194),.033,.014,linen)
			return
		if person=="teacher":
			# A clothbound exercise book tucked under the arm.
			var axes := Basis.from_euler(Vector3(.19,.0,-.214))
			var p := Vector3(.134,.252,-.167)
			box(p,Vector3(.151,.216,.026),Color(.056,.118,.089),axes)
			box(p+axes*Vector3(.002,.0,-.002),Vector3(.151,.21,.02),LINEN,axes)
			box(p+axes*Vector3(.0,.045,-.014),Vector3(.081,.042,.002),LINEN,axes)
			for i in 3:
				box(p+axes*Vector3(.0,.054-i*.009,-.016),Vector3(.061,.002,.001),LEATHER,axes)
			for s: float in [-1.,1.]:
				face(Vector3(.094*s,.547,-.073),Vector3(.056*s,.453,-.146),
						Vector3(.006*s,.516,-.133),Vector3(.046*s,.554,-.101),LINEN)
			return
		# Woven sash and offset fastening.
		var belt := Color(.136,.04,.019) if person!="father" else LEATHER
		for i in 34:
			var a := TAU*i/34.
			var b := a+TAU/34.
			var p := Vector3(.19*sin(a),.103,.155*cos(a))
			var q := Vector3(.19*sin(b),.103,.155*cos(b))
			face(p,q,q+Vector3.UP*.036,p+Vector3.UP*.036,belt)
			if not (i%2):
				face(p+Vector3.UP*.036,q+Vector3.UP*.036,q+Vector3.UP*.041,p+Vector3.UP*.041,LINEN)
		if person=="neighbour":
			rail(Vector3(-.122,.132,-.121),Vector3(-.155,-.189,-.163),.03,.014,belt)
		else:
			box(Vector3(.0,.121,-.156),Vector3(.057,.041,.013),METAL)

	func _apron(r: Array, t: float) -> Vector3:
		var y: float = r[0]
		return Vector3(r[1]*t,y,r[3]-r[2]*sqrt(1.-.715*t*t)-.005*sin(t*16.+y*4.)-.034)

	func _rim(row: Array, a: float) -> Vector3:
		var brow := lerpf(-.021,.052,smoothstep(-.54,.56,cos(a)))
		return Vector3(sin(a)*row[0],row[2]+brow*row[3],-cos(a)*row[1])

	func _head() -> void:
		if guard:
			Portrait.mount(self,1 if which!=2 else 4,1.,false,false)
			var iron := Color(.044,.051,.041)
			# Cut the front rim higher than the nape to clear both pupils.
			var shell := [[.137,.151,.0,1.],[.136,.151,.005,1.],[.119,.136,.034,.76],
					[.114,.131,.078,.36],[.099,.116,.127,.0],[.078,.092,.146,.0],
					[.041,.051,.157,.0],[.002,.002,.161,.0]]
			for k in range(shell.size()-1):
				for i in 32:
					var a := TAU*i/32.
					var b := a+TAU/32.
					face(_rim(shell[k],a),_rim(shell[k+1],a),_rim(shell[k+1],b),_rim(shell[k],b),
							iron.darkened(.29) if k==0 else iron)
			for s: float in [-1.,1.]:
				rail(Vector3(.098*s,.061,-.012),Vector3(.06*s,-.097,-.049),.011,.012,BLACK)
				egg(Vector3(.114*s,.081,.012),Vector3(.01,.009,.009),LEATHER,Vector3.ZERO,9)
			return
		var style := 2 if person=="grandma" else 3 if young else 4 if person=="teacher" else which
		var size := 1.139 if young else 1.
		Portrait.mount(self,style,size,young,kerchief)
		var hair := Color(.051,.031,.021).lightened(.029*which)
		if person=="grandma":
			hair = Color(.243,.206,.168)
		egg(Vector3(.0,.042,.045)*size,Vector3(.095,.111,.089)*size,hair,Vector3.ZERO,16)
		if person in ["grandma","mother"]:
			egg(Vector3(.0,.073,.028),Vector3(.105,.092,.139),scarf,Vector3.ZERO,15)
			egg(Vector3(.0,-.026,.061),Vector3(.111,.129,.081),scarf,Vector3.ZERO,12)
			for s: float in [-1.,1.]:
				egg(Vector3(.086*s,.007,-.013),Vector3(.028,.097,.07),scarf,Vector3(.29,.0,.12*s),12)
				_fold(s)
				tube(Vector3(.088*s,-.044,.008),Vector3(.0,-.125,-.096),.032,scarf,.024,10)
				var tail := Vector3(.054*s,-.192,-.097)
				tube(Vector3(.0,-.125,-.096),tail,.026,scarf,.014,8)
			egg(Vector3(.0,-.125,-.099),Vector3(.048,.031,.029),scarf,Vector3.ZERO,9)
			return
		if person in ["boy","father"]:
			egg(Vector3(.0,.088,.015)*size,Vector3(.114,.077,.124)*size,scarf,Vector3(.052,.0,.0),16)
			egg(Vector3(.0,.061,-.092)*size,Vector3(.09,.013,.072)*size,scarf.darkened(.29),Vector3(-.211,.0,.0),14)
			tube(Vector3(.0,.052,.0)*size,Vector3(.0,.071,.0)*size,.107*size,scarf.darkened(.16),.111*size,20)
			return
		# Parted hair. The locks stay clear of both moving lids.
		for s: float in [-1.,1.]:
			egg(Vector3(.087*s,.047,.005)*size,Vector3(.019,.059,.067)*size,hair,Vector3(.0,.0,.093*s),12)
			for i in 6:
				var p := Vector3(.032*s,.111-.003*i-.013*s,-.056+.017*i)*size
				egg(p,Vector3(.065,.037,.053)*size,hair.darkened(.03*i),Vector3(.17,.05,-.308*s-.18),14)
			if person=="girl":
				for i in 11:
					var p := Vector3((.103+.004*sin(i*PI*.54))*s,.025-.024*i,.044+.003*i)
					egg(p,Vector3(.024,.043,.027),hair,Vector3(.0,.0,s*(.42 if i%2 else -.42)),11)
				var bow := Vector3(.103*s,-.199,.068)
				for k: float in [-1.,1.]:
					egg(bow+Vector3(.021*k,.005*k,.0),Vector3(.026,.013,.014),scarf,Vector3(.0,.0,.4*k),10)
			elif person=="neighbour":
				for i in 5:
					var p := Vector3(.006+i*.007,-.041-.001*i-.00046*i*i,-.113+.00061*i*i)
					p.x *= s
					egg(p,Vector3(.013,.007,.009),hair,Vector3(.0,-.19*s,-.134*i*s),10)
			elif person=="teacher":
				var ring := Vector3(.039*s,.012,-.122)
				var last := ring+Vector3(.024*s,.0,.0)
				for i in range(1,21):
					var a := TAU*i/20.
					var next := ring+Vector3(.024*s*cos(a),.021*sin(a),.0)
					tube(last,next,.0017,METAL,.0017,6)
					last = next
				tube(last,Vector3(s*.094,.024,-.004),.0019,METAL,.0019,6)
				tube(Vector3(.015*s,.018,-.122),Vector3(.0,.02,-.128),.002,METAL,.002,6)

	func _limb(j: int) -> void:
		var side := 2.*j-1.
		_bind(3+j*2)
		tube(Vector3.UP*.024,Vector3.DOWN*.31,.076,coat,.062,11)
		egg(Vector3.UP*.002,Vector3(.074,.073,.08),coat,Vector3.ZERO,11)
		_bind(4+j*2)
		egg(Vector3.ZERO,Vector3(.067,.068,.069),coat,Vector3.ZERO,10)
		tube(Vector3.UP*.022,Vector3.DOWN*.253,.067,coat,.044,12)
		tube(Vector3.DOWN*.06,Vector3.DOWN*.074,.067,coat.darkened(.17),.064,11)
		tube(Vector3.DOWN*.222,Vector3.DOWN*.256,.05,coat.darkened(.22),.048,11)
		tube(Vector3.DOWN*.239,Vector3.DOWN*.246,.051,scarf.darkened(.34),.049,11)
		var skin := LEATHER if guard else HAND
		egg(Vector3.DOWN*.285,Vector3(.026,.063,.043),skin,Vector3.ZERO,11)
		for i in 4:
			var z := (i-1.5)*.018
			var start := Vector3(.0,-.309,z)
			var joint := Vector3(-.006*side,-.354+.004*absf(i-1.),z)
			tube(start,joint,.011,skin,.01,8)
			tube(joint,joint+Vector3(-.019*side,-.017,.002),.01,skin,.008,8)
		egg(Vector3(-.019*side,-.309,-.029),Vector3(.016,.039,.016),skin,Vector3(-.21,.0,-.223*side),10)
		_bind(7+3*j)
		var legs := coat.darkened(.45)
		tube(Vector3.UP*.034,Vector3.DOWN*.407,.093,legs,.074,12)
		_bind(8+3*j)
		egg(Vector3.ZERO,Vector3(.077,.075,.075),legs,Vector3.ZERO,10)
		tube(Vector3.UP*.032,Vector3.DOWN*.321,.077,legs,.06,12)
		var boot := .091 if guard else .216
		tube(Vector3.DOWN*boot,Vector3.DOWN*.419,.075,LEATHER,.061,12)
		tube(Vector3.DOWN*boot,Vector3.DOWN*(boot+.019),.081,BLACK,.077,12)
		_bind(9+3*j)
		egg(Vector3(.0,-.021,-.054),Vector3(.071,.061,.14),LEATHER,Vector3(.12,.0,.0),12)
		egg(Vector3(.0,-.061,-.059),Vector3(.073,.021,.141),BLACK,Vector3.ZERO,12)
		box(Vector3(.0,-.067,.014),Vector3(.112,.023,.1),BLACK)
