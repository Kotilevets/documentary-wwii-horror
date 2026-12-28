extends Node3D
## Single-surface close-up figures. Clothes, boots and eyes use the village
## rig. The caller owns world motion and the timebase (including pause).
const People := preload("res://src/rendering/village_people.gd")
const Motion := preload("res://src/rendering/motion83.gd")
const Portrait := preload("res://src/rendering/street_portrait.gd")
const STATURE := {
	"grandma":.947, "mother":.987, "teacher":1.056, "girl":.763,
	"boy":.817, "neighbour":1.022, "guard":1.084, "father":1.067
}
const Tailor := preload("res://src/rendering/wardrobe82.gd")
const Loom := preload("res://src/rendering/cloth83.gd")
const FABRIC := """
shader_type spatial;
render_mode cull_disabled, sss_mode_skin;
uniform float edge=1.;
uniform float maturity=0.;
uniform float whiskers=0.;
uniform vec3 iris=vec3(.69,.66,.57);
uniform float freckle=0.;
uniform float wear=0.;
uniform vec2 stain=vec2(0.);
""" + Portrait.MOTION + Loom.SHADER + """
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
			vec3 toView87=VIEW*(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX));
			base=living_eye(base,UV,gaze.xy,gaze.z,sign(COLOR.r-.5),local87(toView87),COLOR.g);
			gloss=.34;
			shine=.145;
		}else if(COLOR.g>.39){
			float brush=.88+.16*sin(.54*UV.x+.22*y+sin(y*.42));
			base=l*vec3(.892,.657,.49)*(brush+(.11*fleck-.06)*detail);
			base=portrait_skin(base,COLOR,UV);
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
			base=portrait_skin(skin*l*(1.+detail*.105*(fleck-.5)),COLOR,UV)*(1.-grime);
			gloss=.67-.15*nose;
			shine=.145;
		}
	}else if(abs(palm91.w)>.5){
		base=street_hand91(COLOR,complexion87.x,VERTEX,NORMAL,gloss);
		shine=.14;
	}else{
		base=threads(base,UV,COLOR.a,wear,length(fwidth(UV*1000.)),VERTEX,NORMAL);
		if(COLOR.a<.681){
			gloss=.73;
			shine=.14;
		}else if(COLOR.a>.881 && COLOR.a<.932){
			gloss=.55;
			shine=.215;
		}else if(abs(COLOR.a-243./255.)<.0019){
			// Worn leather has a broader highlight than the adjoining
			// metal fittings. The two materials are one UNORM code apart.
			gloss=.756;
			shine=.113;
		}else if(COLOR.a>=.932 && COLOR.a<.98){
			gloss=.49;
			shine=.29;
		}
	}
	float coverage102=footprint89(VERTEX);
	vec2 incoming102=vec2(1.,0.);
	if(COLOR.a<.65){
		surface87(UV,1.-smoothstep(.2,.6,COLOR.a),COLOR.g,VERTEX,VIEW,NORMAL,gloss,shine);
		street_head91(UV,COLOR,vec3(-1.),VERTEX,base,NORMAL,gloss,shine);
		incoming102=face_light102(UV,COLOR.g,1.-smoothstep(.2,.6,COLOR.a),
			complexion87.x,coverage102,gaze.z,gloss,shine);
	}
	if(abs(COLOR.a-173./255.)<.0017){
		base=collar_skin96(COLOR.rgb,UV.x/.079,674.-UV.y*1000.,complexion87.x);
		gloss=.684;
		shine=.164;
	}
	float rim=1.-abs(dot(NORMAL,VIEW));
	ALBEDO=base;
	vec3 transport89=street_transport89(COLOR,UV,complexion87.x,footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	// Keep the authored fill on the costume only.
	float near_face=1.-smoothstep(2.4,6.1,-VERTEX.z);
	float bounce=max(0.,dot(NORMAL,normalize(vec3(-.69,.55,.44))));
	EMISSION=COLOR.a<.65 ? vec3(0.) : base*(.027+.101*rim*rim*rim+near_face*(.031+.138*bounce));
	AO=incoming102.x*visibility103(cover103,VERTEX);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.112,.029,.016)*incoming102.y;
	if(COLOR.a<.65 && COLOR.g>.64) EMISSION+=corneal90(UV,gaze.xy,gaze.z,COLOR.g,
		mat3(MODEL_MATRIX)*mat3(head_right,head_up,cross(head_right,head_up)),mat3(INV_VIEW_MATRIX)*VIEW);
	if (COLOR.a>.881 && COLOR.a<.932){
		vec3 coat97=strand_frame97(UV,VERTEX,NORMAL,TANGENT,BINORMAL);
		gloss=coat97.x;
		shine=coat97.y;
		ANISOTROPY=coat97.z;
		ANISOTROPY_FLOW=vec2(1.,0.);
		EMISSION=vec3(0.);
	}
	ROUGHNESS=gloss;
	SPECULAR=shine;
}
"""
static var _models: Dictionary = {}
static var _weave: Shader
var _actor: People.Walker
var _role := ""
var _has_book := false
var _balance := Motion.Balance.new()
var _stride := .0
var _shift := .0
var _previous := Vector3.ZERO
var _last_time := -1.
var _voice := .0
var _spoken_jaw := -1.
var _spoken_at := -INF
var _gesture := .0
var _gaze := Vector2.ZERO
var _emphasis := .0
var _last_accent := -2.
var _ease := 1.
var _warmth := .0


static func lip_cue(blocks: String, sample: float) -> Vector2:
	if sample<0. or sample>=blocks.length():
		return Vector2.ZERO
	var i := int(sample)
	var a := blocks.unicode_at(i)-65
	var b := blocks.unicode_at(i+1)-65 if i+1<blocks.length() else 2
	var from := Vector2((a%5-2)*.5,floori(a*.2)*.25)
	var to := Vector2((b%5-2)*.5,floori(b*.2)*.25)
	return from.lerp(to,smoothstep(0.,1.,sample-i))


func articulate(cue: Vector2) -> void:
	_actor.fabric.set_shader_parameter("articulation",cue)


func pronounce(id: String, moment: float, level: float) -> float:
	Portrait.Portrait.Acting.speak(_actor.fabric,id,moment)
	# The jaw has already been smoothed in the recording's timeline.
	# Keep the body's slower emphasis separate from the syllable.
	_spoken_jaw = .0
	_spoken_at = -INF
	if not id.is_empty() and moment>=.0:
		_spoken_jaw = Portrait.Portrait.Acting.aperture(id,moment)
		articulate(Vector2.ZERO)
	return maxf(level*.72,_spoken_jaw)


func build(role: String, variant: int) -> void:
	if _actor:
		_actor.free()
	_role = role if STATURE.has(role) else "neighbour"
	var quality := GameState.graphics_quality()
	var cut := posmod(variant,3)
	var costume: Array = get_meta("costume",["",""])
	var period := str(costume[0])
	var tag := str(costume[1])
	_warmth = float({"mother":.52,"grandma":.55,"father":.46,"girl":.62,"boy":.51,"teacher":.32}.get(_role,.12))
	if _role=="guard":
		_warmth = -.13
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
	_actor.tresses.braided = _role=="girl" and tag not in ["Вера","Нюра","Дуня"]
	var identity := Portrait.Portrait.identity(_role, tag)
	var face_key := Portrait.Portrait.Likeness.role_key(tag,_role,variant)
	if _role=="guard" and has_meta("watch_post95"):
		face_key = str(get_meta("watch_post95"))
	Portrait.Portrait.bind_skin(_actor.fabric, identity, face_key)
	if _role!="guard":
		_actor.fabric.set_shader_parameter(&"hand_seed91",float(identity))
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
	_stride = 1.092 if _role=="grandma" else 1.297+.059*sin(_shift)
	_last_time = -1.
	_spoken_jaw = -1.
	_spoken_at = -INF
	pose(.0,.0,.0,.0,global_position+Vector3.UP*1.37-global_basis.z*9.)


func pose(clock: float, walking: float, talking: float, alarm: float, target: Vector3) -> void:
	var moving := clampf(walking,.0,1.)
	var tense := clampf(alarm,.0,1.)
	var dt := clock-_last_time
	var delta := global_position-_previous
	delta.y = .0
	var reset := _last_time<.0 or dt<.0 or dt>.46 or delta.length_squared()>.95
	var facing := global_rotation.y
	if reset:
		Portrait.Portrait.Acting.Mood.reset(_actor.fabric)
		Portrait.Portrait.Acting.Contact.reset(_actor.fabric)
		_balance.reset(_shift,moving,_stride,facing)
		_voice = .0
		_gesture = .0
		_gaze = Vector2.ZERO
		_emphasis = .0
		_last_accent = clock-2.
	else:
		_balance.advance(dt,delta.length()/_actor.height,moving,_stride,facing)
	var pace := _balance.pace
	var rush := _balance.run*pace
	_ease = .26 if GameState.flag("reduce_motion") else 1.
	_previous = global_position
	_last_time = clock
	var step := .0 if reset else clampf(dt,.0,.18)
	var level := clampf(talking,.0,1.)
	# Phrase onset, not each syllable, leads a head dip. It settles before
	# the hand returns, even if a sentence ends in silence.
	if level>.24 and _voice<.21 and clock-_last_accent>1.17:
		_last_accent = clock
		_emphasis = .68+.32*level
	var age := clock-_last_accent
	var emphasis := _emphasis*(smoothstep(.028,.188,age)-smoothstep(.218,.51,age))*_ease
	_voice = level if reset else lerpf(_voice,level,1.-exp(-35.*step))
	_gesture = move_toward(_gesture,clampf(level*5.,.0,1.),step*(2.81 if level>.08 else .89))
	var t := clock+_shift
	var breath := _actor.breathe103(clock,_shift,.32*pace+.56*rush+.24*alarm,_gesture,
			_role in ["boy","girl"],GameState.flag("reduce_motion"))
	var phase := _balance.phase
	var weight := -sin(TAU*(phase-.022+.112*rush))*pace
	var dip := cos(2.*TAU*(phase-.037))*pace
	var forward := cos(TAU*phase)*pace
	var idle := (smoothstep(-.83,.91,sin(t*.782+.31*sin(.47*t)))*2.-1.)*(1.-pace)*_ease
	var offer := smoothstep(.0,1.,_gesture)*_ease
	var waiting := sin(t*.474)*.61+.28*sin(.747*t)
	var old := _role=="grandma"
	var guard := _role=="guard"
	var lean := (-.137 if old else -.029)-.061*pace-.091*tense-.024*offer-.159*rush
	var roll := -.038*weight*_ease+.019*idle+.016*offer
	var sway := (.032-.014*rush)*weight*_ease+.035*idle+.44*_balance.weight()*_ease
	var root := Vector3(sway,.819-(.018+.018*rush)*dip*_ease-.026*tense-.009*absf(idle)-.027*rush,.0)
	var toward := to_local(target)-Vector3(.0,1.51,-.059)*_actor.height
	var yaw := atan2(-toward.x,-toward.z)
	var focus := (1.-smoothstep(2.55,5.9,toward.length()))*(1.-smoothstep(1.25,2.24,absf(yaw)))
	if guard:
		focus *= tense
	_actor.fabric.set_shader_parameter(&"vergence95",Portrait.Portrait.Acting.Gaze.vergence(toward.length(),focus))
	var pitch := atan2(toward.y,Vector2(toward.x,toward.z).length())
	var aim := Vector2(clampf(yaw,-1.02,1.02),clampf(pitch,-.465,.487))
	var glance := Vector2((.73 if guard else .24)*waiting,-.021+.042*idle)
	var wanted := glance.lerp(aim,focus)
	_gaze = wanted if reset else _gaze.lerp(wanted,1.-exp(-7.3*step))
	var back := Basis.from_euler(Vector3(lean+.008*breath-.013*emphasis,
				(.078+.043*rush)*forward+.19*_gaze.x-.061*offer,roll))
	var hips := Basis.from_euler(Vector3(0.,-.092*forward,.036*weight))
	var neck := root+back*Vector3(0.,.674+.003*breath,-.036)
	var chin := _gaze.y-.071*emphasis-.033*tense+.013*dip*_ease
	var head := Basis.from_euler(Vector3(chin,_gaze.x*.92,.038*idle+.013*weight*_ease-.019*offer))
	_actor._joint(0,root,back)
	_actor._joint(1,neck,head)
	# Positive yaw faces -X. The irises move in head-space millimetres,
	# correcting the residual angle before the slower neck catches up.
	var residual := wanted-Vector2(.92*_gaze.x,chin)
	_actor.expression(t,tense,(residual*Vector2(-9.2,9.2)).limit_length(2.94),clock,false)
	var ease_in := 1.-smoothstep(.07,.55,tense)
	var smile := _warmth*ease_in*(.38+.28*focus+.45*offer+.089*idle)
	Portrait.Portrait.Acting.stage(_actor.fabric,t,smile,tense,focus*_ease,_shift,emphasis*.55)
	# A paused re-pose must retain the sampled jaw. If a director switches
	# to an untracked gesture on a later frame, discard the old phoneme.
	if _spoken_jaw>=.0:
		if _spoken_at == -INF:
			_spoken_at = clock
		elif _spoken_at!=clock:
			Portrait.Portrait.Acting.speak(_actor.fabric,"",.0)
			_spoken_jaw = -1.
	Portrait.Portrait.Acting.street_mouth(_actor.fabric,clock,_spoken_jaw if _spoken_jaw>=.0 else _voice)
	var load_at := Vector3(.0,.288+.006*breath+.047*tense,-.272)
	if guard:
		_actor._joint(2,root+back*load_at,back)
	var hem := .0
	for j in 2:
		var s := j*2.-1.
		var cycle := fposmod(phase+.5*j,1.)
		var knee := _foot(j,s,cycle,pace,root+hips*Vector3(.098*s,.0,.0))
		hem = maxf(hem,-(back.transposed()*(knee-root)).z)
		var shrug := (.019*offer+.009*emphasis) if j==0 and not guard else .0
		var child := _role in ["boy","girl"]
		var width := .153 if child else .164 if _role in ["mother","grandma","teacher"] else .179
		var shoulder := root+back*Vector3(width*s,.454+.004*breath+.012*tense+shrug,-.92*shrug)
		var hand := _hand(t,j,s,cycle,pace,tense,load_at)
		var fold := smoothstep(-.068,.15,hand.y)
		var pole := Vector3(.211*s,-.87*fold,1.-.63*fold)
		var book := _role=="teacher" and j==1 and _has_book
		if book:
			# Seat the upper arm under the shoulder seam and let the elbow
			# hang around the spine of the book, keeping the wrist target.
			shoulder = root+back*Vector3(.171,.472+.004*breath+.012*tense,.0)
			pole = Vector3(1.04,-1.68,-1.16)
		if guard:
			_actor._carry(3+2*j,shoulder,s,back*Vector3(.32*s,-.91,.37),People.Body.Palm.Form.STOCK)
		else:
			_actor._bend(3+2*j,shoulder,root+back*hand,back*pole,.31)
		# Pronation is around the elbow-to-palm line so the grip stays put.
		if not guard and j==0:
			var twist := -.066*forward+(.55+.16*sin(2.14*t))*offer
			_actor.set_bone_pose_rotation(4,_actor.get_bone_pose_rotation(4)*Quaternion(Vector3.DOWN,twist))
		elif book:
			# Correct for the chest turn. The fingers curl towards the
			# cover in chest space, even as the arm swings with the body.
			var elbow := _actor.get_bone_pose_position(6)
			var axis := (back.transposed()*(elbow-root)).direction_to(hand)
			var wrist := back*Basis(Quaternion(Vector3.DOWN,axis))*Basis(Vector3.DOWN,-1.64)
			_actor.set_bone_pose_rotation(6,wrist.get_rotation_quaternion())
			_actor.set_bone_pose_rotation(5,_actor.get_bone_pose_rotation(5)*Quaternion(Vector3.DOWN,-.82))
		# The cover and stock remain in their prop frames under tension.
		var squeeze := .65*tense+.27*rush+.08*breath
		if j==0:
			squeeze += .18*emphasis-.53*offer
		var form := People.Body.Palm.Form.COVER if book else People.Body.Palm.Form.LOOSE
		_actor.gesture105(j,clock,squeeze,_ease<.5,People.Body.Palm.Form.STOCK if guard else form)
	if not guard:
		# The skirts share the same rig as the coat. Guide the front of
		# the hem past the nearest knee while leaving the waistband still.
		_actor._joint(2,root+back*Vector3(0.,.0,-maxf(.0,hem-.024)),back)
	_actor.garment.dress(_actor,_actor.fabric,clock,_ease<.5)


func _hand(t: float, j: int, s: float, cycle: float, pace: float, alarm: float, load_at: Vector3) -> Vector3:
	var rush := _balance.run*pace
	var swing := cos(TAU*(cycle-.042-.017*rush))*pace
	var hand := Vector3(s*(.227+.021*alarm),-.111+.067*swing*swing,-.043+.211*swing)
	if _role=="guard":
		return load_at+Vector3(.202*s,.022+.079*s,-.028)
	if _role=="teacher" and j==1 and _has_book:
		return Vector3(.143,.217,-.2585)
	if _role=="grandma" and j==1:
		return Vector3(-.011,.172+.009*sin(t*2.),-.235)
	hand += Vector3(.009*s,.185-.12*swing,-.04+.103*swing)*rush
	var talk := smoothstep(.0,1.,_gesture)*(1.-pace*.72)*(1.-alarm*.6)*_ease
	if j==0:
		# Open hand toward the listener. The elbow folds before the palm lifts.
		var offer := Vector3(-.178-.044*cos(t*2.3),.238+.051*sin(t*3.1),-.348-.019*cos(t*4.9))
		if _role=="neighbour":
			offer = Vector3(-.039,.591+.006*sin(t*5.),-.202)
		elif _role=="girl" or _role=="boy":
			offer = Vector3(-.093,.361+.032*sin(t*3.1),-.238)
		hand = hand.lerp(offer,talk)+Vector3(-.052,.012,-.083)*sin(PI*talk)
	else:
		hand.x += .048*talk
	hand = hand.lerp(Vector3(.073*s,.224+.072*s,-.224),alarm*(1.-.74*pace))
	return hand


func _foot(j: int, s: float, cycle: float, pace: float, hip: Vector3) -> Vector3:
	var support := lerpf(.544,.346,_balance.run)
	var step := Motion.shoe(s,cycle,_balance.stride,support,pace,_balance.run,.112,.094,.029,.74+.26*_ease)
	var foot := _balance.plant(j,step,_ease)
	var ankle := foot.origin
	var axis := hip.direction_to(ankle)
	var fold := sqrt(maxf(.0012,.373*.373-.25*hip.distance_squared_to(ankle)))
	var knee := .5*(hip+ankle)+Vector3(.056*s,.0,-1.).slide(axis).normalized()*fold
	_actor._segment(7+j*3,hip,knee,.412)
	_actor._segment(8+j*3,knee,ankle,.412)
	_actor._joint(9+j*3,ankle,foot.basis)
	return knee
