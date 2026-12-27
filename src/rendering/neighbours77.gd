extends Node3D
## Single-surface close-up figures. Clothes, boots and eyes use the village
## rig. The caller owns world motion and the timebase (including pause).
const People := preload("res://src/rendering/village_people.gd")
const Portrait := preload("res://src/rendering/street_portrait.gd")
const STATURE := {
	"grandma":.947, "mother":.987, "teacher":1.056, "girl":.763,
	"boy":.817, "neighbour":1.022, "guard":1.084, "father":1.067
}
const Tailor := preload("res://src/rendering/wardrobe82.gd")
const FABRIC := """
shader_type spatial;
render_mode cull_disabled;
uniform float edge=1.;
uniform float maturity=0.;
uniform float whiskers=0.;
uniform vec3 iris=vec3(.69,.66,.57);
uniform float freckle=0.;
uniform float wear=0.;
uniform vec2 stain=vec2(0.);
""" + Portrait.MOTION + """
float grain(vec2 xy){
	return fract(52.982*fract(dot(floor(xy),vec2(.06711,.00583))));
}
float strip(float d,float w){
	return 1.-smoothstep(w,w*1.6,abs(d));
}
void fragment() {
	vec3 base=COLOR.rgb;
	float gloss=.83;
	float shine=.11;
	if(COLOR.a<.65){
		float x=abs(UV.x);
		float y=UV.y;
		float l=portrait(COLOR,UV);
		float detail=1.-smoothstep(.51,2.1,length(fwidth(UV)));
		float fleck=grain(UV*.83);
		if(COLOR.g>.64){
			float r=length(UV-gaze.xy);
			vec3 tint=mix(iris,vec3(.96,.887,.835),smoothstep(5.,7.,r));
			base=l*mix(tint,vec3(1.),smoothstep(.3,.59,l));
			gloss=.34;
			shine=.33;
		}else if(COLOR.g>.39){
			float brush=.88+.16*sin(.54*UV.x+.22*y+sin(y*.42));
			base=l*vec3(.892,.657,.49)*(brush+(.11*fleck-.06)*detail);
		}else{
			float front=1.-smoothstep(.23,.59,COLOR.a);
			float lip=strip(y+42.+.035*UV.x+.0025*x*x,5.4)*(1.-smoothstep(12.,32.,x));
			float blush=smoothstep(19.,48.,x)*(1.-smoothstep(1.,28.,abs(y+3.)));
			float nose=strip(x,13.)*strip(y+11.,10.);
			float eye=strip(x-42.,18.)*strip(y-16.,9.);
			float tear=abs(y-11.+.0078*(x-40.)*(x-40.));
			float wrinkles=strip(tear,1.25)*strip(x-42.,16.);
			wrinkles+=strip(x-18.+.352*(y+14.),1.81)*strip(y+34.,18.);
			wrinkles+=strip(y-61.+.0022*x*x+.48*sin(.21*UV.x),.84)*strip(x,44.);
			float whisk=whiskers*(1.-smoothstep(-52.,-27.-11.*strip(x,26.),y))*front;
			float dots=freckle*step(.977,grain(UV*.39))*blush*detail;
			float tint=(.34*blush+.25*nose+.76*lip)*front;
			vec3 skin=mix(vec3(.924,.619,.437),vec3(.813,.297,.226),tint);
			skin=mix(skin,vec3(.531,.367,.282),.41*eye*front);
			skin=mix(skin,vec3(.448,.389,.326),whisk*(.39+.42*step(.74,fleck)*detail));
			skin*=1.-front*(maturity*.295*wrinkles+.34*dots);
			float soot=strip(UV.x-stain.x+.31*(y-stain.y),10.)*strip(y-stain.y,17.);
			float grime=soot*wear*front*(.15+.18*grain(UV*.22)+.081*fleck);
			base=skin*l*(1.+detail*.105*(fleck-.5))*(1.-grime);
			gloss=.67-.15*nose;
			shine=.145;
		}
	}else{
		vec2 rest=UV*1000.;
		float detail=1.-smoothstep(.66,3.71,length(fwidth(rest)));
		float weave=sin(2.6*rest.x)*cos(2.7*rest.y);
		float nap=grain(rest*1.42)-.5;
		base*=.984+detail*(.051*weave+.17*nap);
		float scuff=smoothstep(.72,1.8,sin(.074*rest.x)+.26*sin(.88*rest.x)+sin(.123*rest.y+.9*sin(.21*rest.x)));
		base=mix(base,vec3(.11,.076,.049),wear*.213*scuff);
		if(COLOR.a<.745){
			// Printed kerchief. Stagger block repeats, lifting the print
			// together with the folds instead of sliding it in world space.
			vec2 repeat=rest/34.;
			repeat.x+=.5*mod(floor(repeat.y),2.);
			vec2 p=fract(repeat)-.5;
			float radius=length(p);
			float theta=atan(p.y,p.x+.00001);
			float bud=strip(radius-.086-.032*cos(theta*5.),.036);
			float leaf=strip(radius-.232,.047)*smoothstep(.5,.91,sin(3.*theta+1.));
			float fade=1.-smoothstep(3.,10.,length(fwidth(rest)));
			base=mix(base,vec3(.68,.492,.276),bud*fade*.59);
			base*=1.-.432*leaf*fade;
		}else if(COLOR.a<.819){
			vec2 check=abs(fract(rest/39.)-.5);
			base*=1.-.152*(strip(check.x,.089)+strip(check.y,.089));
			base+=.047*vec3(1.,.839,.671)*(strip(check.x-.17,.026)+strip(check.y-.17,.026));
		}else if(COLOR.a<.879){
			float rib=sin(.177*rest.x+.072*sin(.244*rest.y));
			base*=.979+.048*rib+.034*sin(.124*rest.y+.63*dot(rest,vec2(.042,.07)));
			base*=1.-.225*strip(1.-rib,.051);
		}else if(COLOR.a<.936){
			base*=.945+.076*sin(.845*rest.x+.83*sin(.086*rest.y));
			gloss=.673;
		}else if(COLOR.a<.984){
			gloss=.497;
			shine=.29;
		}
	}
	float rim=1.-abs(dot(NORMAL,VIEW));
	ALBEDO=base;
	// Soft open-sky fill for the speaker at arm's length. The effect
	// falls away before a distant patrol can be picked out in the dark.
	float near_face=1.-smoothstep(2.4,6.1,-VERTEX.z);
	float bounce=max(0.,dot(NORMAL,normalize(vec3(-.69,.55,.44))));
	EMISSION=base*(.027+.101*rim*rim*rim+near_face*(.031+.138*bounce));
	ROUGHNESS=gloss;
	SPECULAR=shine;
}
"""
static var _models: Dictionary = {}
static var _weave: Shader
var _actor: People.Walker
var _role := ""
var _has_book := false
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
	var costume: Array = get_meta("costume",["",""])
	var period := str(costume[0])
	var tag := str(costume[1])
	_has_book = tag not in ["Сторожиха","Женщина с рынка","Женщина с подводы"]
	var summer := period.begins_with("Май") or period.begins_with("Июн") or period.begins_with("Июл") or "лет" in period.to_lower()
	var key := "%s/%d/%d/%s/%s" % [_role,cut,mini(quality,1),tag,summer]
	if not _weave:
		_weave = Shader.new()
		_weave.code = FABRIC
	if not _models.has(key):
		_models[key] = Tailor.new().sew(_role,cut,quality,tag,summer)
	_actor = People.Walker.new()
	_actor.name = "Villager"
	add_child(_actor)
	var fit := People.Role.ESCORT if _role=="guard" else People.Role.KERCHIEF
	_actor.fit(fit,_weave,quality,_models[key])
	_actor.height = float(STATURE[_role])*(.989+.011*cut)
	_actor.scale = Vector3.ONE*_actor.height
	if _role in ["boy","girl","teacher"]:
		_actor.scale.x *= .942
	_actor.reveal(1.)
	_actor.fabric.set_shader_parameter("maturity",1. if _role=="grandma" else .42 if _role in ["teacher","neighbour"] else .0)
	var mark := posmod(tag.hash(),73)
	var soil := Vector2((-1. if mark%2==1 else 1.)*(37.+mark%16),-12.-mark%36)
	var clean := period.begins_with("Май") or "до войны" in period or "1939" in period
	_actor.fabric.set_shader_parameter("stain",soil)
	_actor.fabric.set_shader_parameter("wear",.0 if clean else .18+.006*mark if _role!="teacher" else .14)
	_actor.fabric.set_shader_parameter("whiskers",.86 if _role in ["father","neighbour","guard"] else .0)
	_actor.fabric.set_shader_parameter("freckle",.92 if _role in ["boy","girl"] else .22)
	var iris := Vector3(.428,.658,.71) if _role in ["teacher","boy","grandma","father"] else Vector3(.967,.625,.377)
	_actor.fabric.set_shader_parameter("iris",iris)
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
	if _role=="teacher" and j==1 and _has_book:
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
