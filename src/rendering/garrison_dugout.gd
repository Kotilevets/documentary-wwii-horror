extends Node3D
## The man is the same fictional commander who listens to Kolya's report.
## Logs, dried grass and the blanket partition draw on M. Borisenko's
## recollections of the sleeping arrangements in her own detachment.
## All geometry is decorative. Collision still belongs to Act3Layout.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const Studies := preload("res://src/rendering/study_props.gd")
const FOCUS := Vector3(-1.47,1.34,8.66)
const SEAT := Vector3(-1.58,0,8.6)
const LAMP := Vector3(-1.34,.959,9.23)
const BARK := Color(.119,.079,.052,.27)
const PINE := Color(.326,.231,.146,.27)
const WOOL := Color(.204,.152,.117,.66)
const BAND := Color(.433,.376,.295,.66)
const OLD := Color(.094,.077,.056,.67)
const STEEL := Color(.112,.093,.071,.47)
var _actor := Briefing.new()
var _bench := Joinery.new()
var _rng := RandomNumberGenerator.new()
var _lamp := OmniLight3D.new()
var _coals: ShaderMaterial
var _wick := Node3D.new()


func attach(level: Node3D) -> void:
	name = "GarrisonDugout"
	level.add_child(self)
	_rng.seed = 731410
	_bench.prepare(GameState.graphics_quality())
	_bench.begin()
	_bed()
	_partition()
	_lantern()
	_embers()
	_bench.end(self,"Camp")
	_actor.name = "SeatedCommander"
	_actor.position = SEAT
	_actor.rotation.y = 1.036
	add_child(_actor)
	_bench.begin()
	_legs()
	_bench.end(_actor,"BootsAndBreeches")
	Studies.contact(self, "Footprint", Vector3(-1.127,.007,8.82), Vector2(.71,.78))
	for piece in find_children("*","MeshInstance3D",true,false):
		piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		piece.visibility_range_end = 22.
	pose(0.,0.)


func pose(time: float, speaking: float) -> void:
	_actor.brief(time,clampf(speaking,0.,1.))
	_coals.set_shader_parameter("seconds",time)
	_wick.rotation.z = .09*sin(time*4.53)+.065*cos(time*1.51)
	_lamp.light_energy = .459+.017*sin(time*2.13)+.009*cos(time*3.767)


func _embers() -> void:
	# The existing pool of firelight stays the sole source illuminating
	# the floor. Each flame tapers and bends independently in the draught.
	var at := Vector3(-.90,.0,6.6)
	for j in 9:
		var angle := j*TAU/9.
		var p := at+Vector3(.321*cos(angle),.075,.321*sin(angle))
		_bench.egg(p,Vector3(.152,.115,.139),Color(.087,.074,.066,.73),Vector3(.13,angle,.23*cos(angle*3.)))
	for j in 7:
		var axis := Vector3(sin(j*2.992),.0,cos(j*2.992))
		var start := at+axis*.282+Vector3.UP*.108
		var end := at-axis*.227+Vector3.UP*(.168+.012*j)
		_bench.tube(start,end,.052,BARK.darkened(.63),.044,11)
		_bench.tube(start,start+axis*.009,.044,PINE.darkened(.54),.044,11)
	for j in 6:
		for side: float in [-1.,1.]:
			var x := side*1.542
			var h := .196+j*.386
			_bench.tube(Vector3(x-.933,h,3.961),Vector3(x+.933,h,3.961),.12,BARK,.126,14)
			_bench.tube(Vector3(x-.933,h-.186,3.961),Vector3(x+.933,h-.186,3.961),.12,BARK.lightened(.044),.122,14)
	var brush := Joinery.new()
	brush.prepare(0)
	brush.finish.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float seconds;
varying float warmth;
void vertex(){
	float seed=COLOR.r*51.;
	float k=max(0.,VERTEX.y-.11);
	float phase=seed+seconds*3.24;
	float w=sin(phase+1.12*sin(.8*phase)-10.*k);
	VERTEX.x+=k*(.17*w+.064*cos(1.4*seconds));
	VERTEX.z+=k*.046*sin(2.1*phase);
	VERTEX.y+=k*.231*cos(phase);
	warmth=1.-clamp(k*3.1+.085*w,.0,1.);
}
void fragment(){
	ALBEDO=mix(vec3(.59,.137,.018),vec3(1.,.938,.761),warmth);
}
"""
	brush.begin()
	for i in 24:
		var a := TAU*i/24.
		var u := _rng.randf_range(.003,.178)
		var low := Vector3(cos(a)*u,.086,sin(a)*u)
		var peak := Vector3(.38*low.x,.524-1.37*u+_rng.randf_range(-.085,.064),.44*low.z)
		var mid := low.lerp(peak,.47)
		var tint := Color(i/24.,.0,.0)
		brush.tube(low,mid,.032,tint,.046,8)
		var last := mid
		var radius := .046
		for part in 6:
			var amount := (part+1.)/6.
			var bend := mid.lerp(peak,amount)+Vector3(.017*sin(a*3.1+amount*6.),0.,.021*cos(a*2.+amount*6.))*sin(amount*PI)
			var tip: float = .001+.045*pow(1.-amount,1.22)
			brush.tube(last,bend,radius,tint,tip,8)
			last = bend
			radius = tip
	brush.end(self,"Embers")
	var glow := get_node("Embers") as MeshInstance3D
	glow.position = at
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coals = brush.finish


func _bed() -> void:
	# The original solid plank bunk takes the weight. The rounded sides
	# run just in front of its vertical face, above the existing floor.
	for j in 3:
		var a := Vector3(-1.479,.088+.166*j,7.90)
		_bench.tube(a, a+Vector3.BACK*3.2,.087,BARK.lightened(.022*j),.083,16)
	for j in 6:
		var a := Vector3(-1.537-.184*j,.466,7.89+_rng.randf_range(-.029,.019))
		var b := a+Vector3.BACK*_rng.randf_range(3.19,3.25)
		_bench.tube(a,b,.093,BARK.lightened(.016*j),.09,16)
		_bench.tube(a,a+Vector3.FORWARD*.002,.081,PINE,.079,16)
	for j in 13:
		var y := .065+.18*j
		_bench.tube(Vector3(-2.623,y,4.),Vector3(-2.653,y,12.02),.116,BARK.lightened(_rng.randf_range(.0,.073)),.125,15)
		_bench.tube(Vector3(-2.56,y,12.03),Vector3(2.56,y,12.03),.119,BARK.lightened(_rng.randf_range(.0,.039)),.121,15)
	for z in [7.43,9.47,11.84]:
		_bench.tube(Vector3(-2.46,-.015,z),Vector3(-2.48,2.26,z),.069,PINE.darkened(.32),.084,14)
		_bench.tube(Vector3(-2.57,2.207,z),Vector3(2.59,2.207,z),.106,BARK,.107,16)
	# Broken stems partly spill over the edge and lie flat beneath him.
	for j in (560 if _bench.fine else 240):
		var x := _rng.randf_range(-2.41,-1.5)
		var z := _rng.randf_range(8.04,10.97)
		var h := .57 if absf(z-8.61)<.29 and x> -1.998 else .63
		var mid := Vector3(x,_rng.randf_range(.557,h),z)
		var drift := Vector3(_rng.randf_range(.048,.232),.0,_rng.randf_range(-.183,.207))
		var tip := mid+drift
		tip.y -= .044+.64*maxf(.0,tip.x+1.485)
		var tint := Color(.365,.286,.134,.77).lightened(_rng.randf_range(-.107,.12))
		var w := Vector3(.002,.003,.003)
		var start := mid-drift-Vector3.UP*.063
		_bench.face(start-w,mid-w,mid+w,start+w,tint)
		_bench.face(mid-w,tip,tip+w,mid+w,tint)
	# Canvas haversack for a pillow, overcoat rolled beside it.
	var pack := Vector3(-2.059,.71,8.19)
	_bench.egg(pack,Vector3(.31,.142,.184),WOOL,Vector3(.1,.05,.23),22)
	for side: float in [-1,1]:
		var a := pack + Vector3(side*.119,.089,.14)
		_bench.rail(a,a+Vector3(0,-.161,.026),.028,.009,OLD)
	for i in 8:
		var a := Vector3(-2.361,.699,10.587+i*.01)
		_bench.tube(a,a+Vector3.RIGHT*.695,.113-.002*i,WOOL)
	for x in [-2.304,-1.77]:
		_bench.tube(Vector3(x,.699,10.62),Vector3(x+.025,.699,10.62),.151,OLD)


func _cloth_point(u: float, v: float) -> Vector3:
	var ripple := .052*sin(23.*u+.42*v)+.016*cos(51.*u-.8*v)
	var hem := .07*sin(7.*u+.66)+.016*sin(19.*u)
	return Vector3(-2.504+1.134*u+.115*v*v*u,2.062-.07*sin(u*PI)-v*(1.417+hem),9.612+ripple+.068*v*v)


func _partition() -> void:
	var pole := Vector3(-1.316,2.108,9.61)
	_bench.tube(pole,Vector3(-1.316,-.02,9.61),.043,BARK,.064,13)
	_bench.tube(pole+Vector3.RIGHT*.09,pole+Vector3.LEFT*1.22,.032,PINE,.039)
	for i in 7:
		var p := _cloth_point(i/6.,0.)
		_bench.tube(p+Vector3.UP*.079,p+Vector3(0,-.045,-.039),.009,BAND)
	var top := .0
	for low: float in [.022,.05,.063,.18,.34,.51,.7,.85,.9,.913,.956,.968,.991,1.]:
		var tone := BAND if low==.063 or low==.913 or low==.968 else WOOL
		for i in 56:
			var u := i/56.
			var end := (i+1.)/56.
			_bench.face(_cloth_point(u,top),_cloth_point(end,top),_cloth_point(end,low),_cloth_point(u,low),tone)
		top = low
	for i in 72:
		var p := _cloth_point(i/71.,1.)
		_bench.tube(p,p+Vector3(.012*sin(i),_rng.randf_range(-.073,-.023),.012),.0035,BAND,.0018,5)


func _lantern() -> void:
	# A little tin lamp on a bracket beside the sleeping place.
	_bench.box(LAMP+Vector3(-.075,-.023,.182),Vector3(.408,.043,.526),PINE)
	_bench.rail(Vector3(-1.316,.633,9.61),LAMP+Vector3.DOWN*.044,.038,.046,BARK)
	_bench.tube(LAMP,LAMP+Vector3.UP*.077,.078,STEEL,.074,26)
	_bench.tube(LAMP+Vector3.UP*.077,LAMP+Vector3.UP*.095,.074,STEEL,.021,26)
	_bench.tube(LAMP+Vector3.UP*.093,LAMP+Vector3.UP*.115,.024,STEEL,.026,18)
	_bench.tube(LAMP+Vector3.UP*.265,LAMP+Vector3.UP*.302,.067,STEEL,.036,24)
	for side: float in [-1.,1.]:
		var end := LAMP+Vector3(.057*side,.272,.0)
		_bench.tube(LAMP+Vector3(.06*side,.057,.0),end,.007,STEEL)
		_bench.tube(end,LAMP+Vector3(.0,.371,.0),.003,STEEL)
		_bench.tube(LAMP+Vector3(.04*side,.096,0),LAMP+Vector3(-.056*side,.266,.0),.002,STEEL)
	add_child(_wick)
	_wick.position = LAMP+Vector3.UP*.114
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.,.929,.761)
	var flame := MeshInstance3D.new()
	flame.mesh = SphereMesh.new()
	flame.material_override = hot
	flame.scale = Vector3(.023,.054,.023)
	flame.position.y = .026
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wick.add_child(flame)
	_lamp.position = LAMP+Vector3(.197,.223,-.079)
	_lamp.light_color = Color(.993,.802,.591)
	_lamp.omni_range = 1.86
	_lamp.omni_attenuation = .79
	_lamp.light_specular = .29
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 14.
	add_child(_lamp)


func _legs() -> void:
	var wool := Color(.159,.132,.103,.64)
	var boot := Color(.061,.048,.034,.64)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_material(_bench.finish)
	var first := 0
	for side: float in [-1.,1.]:
		var hip := Vector3(side*.118,.657,.001)
		var knee := Vector3(side*.18,.528,.404)
		var heel := Vector3(.203*side,.096,.425+side*.06)
		first += preload("res://src/rendering/joints85.gd").folded(
				cloth,first,hip,knee,knee.lerp(heel,.48),.089,wool,_bench.fine,true)
		var top := knee.lerp(heel,.339)
		_bench.tube(top,heel,.076,boot,.053,22)
		_bench.tube(top,top+Vector3.UP*.022,.079,boot.lightened(.031),.081)
		for j in 4:
			var fold := heel.lerp(top,.159+j*.054)
			_bench.egg(fold,Vector3(.058,.028,.068),boot,Vector3(.159*cos(j*.96),.0,.27*sin(j)))
		var toe := heel+Vector3(.017*side,-.039,.068)
		var angle := Vector3(.0,.143*side,.0)
		_bench.egg(toe,Vector3(.068,.057,.147),boot,angle,24)
		_bench.egg(heel,Vector3(.061,.069,.075),boot)
		_bench.egg(toe-Vector3.UP*.035,Vector3(.07,.022,.148),OLD,angle,24)
	cloth.generate_normals()
	var breeches := MeshInstance3D.new()
	breeches.mesh = cloth.commit()
	_actor.add_child(breeches)


class Briefing extends "res://src/rendering/dugout_commander.gd":
	# The pencil and both hands follow the wrist pivots from the later
	# report scene. Here he rests them on his knees instead of the table.
	func _ready() -> void:
		super()
		_materials[.61].albedo_color = Color(.486,.376,.291)

	func brief(t: float, speech: float) -> void:
		var breath := Costume.Body.Air.breathe(_body,t,.67,.34,speech,false,false,Costume.Body.Air.COMMAND)
		var point := _window(t,3.62,4.49,5.23,6.4)+_window(t,10.51,11.58,12.71,13.91)
		var wait := _window(t,6.85,7.49,8.64,9.58)+_window(t,16.83,17.73,18.41,19.18)
		var nod := _window(t,1.68,1.95,2.06,2.37)+_window(t,14.08,14.41,14.55,14.84)
		var check := .5+.5*sin(t*.92)
		var roll := .024*sin(1.16*t)
		var aim := -.091+.28*point+.022*sin(t*1.4)
		_body.position = Vector3(.007*sin(.61*t),.806+.004*breath,.0)
		_body.rotation = Vector3(.19+.057*wait+.037*point+.013*breath,aim,roll)
		_head.position = _body.transform*Vector3(0,.535,.029)
		var tilt := .042-.032*wait+.18*nod+.143*point+.013*breath
		var turn := -.402+.632*point+.025*wait+.037*sin(t*1.32)
		_head.basis = Basis.from_euler(Vector3(tilt,turn,.017-.056*wait+roll))*Basis(Vector3.UP,PI)
		_head.scale = Vector3(.925,.994,.967)
		var blink := Motion.Blink.sample(t,2.81,4.11,1.608)
		blink = maxf(blink,Motion.Blink.pulse(t-8.885,.62))
		_face.set_shader_parameter("jaw",speech)
		Portrait.Acting.react(self,_face,t,speech,-.06,.56-.24*wait,2.81,&"jaw")
		Hair.move_locks(_head,t)
		preload("res://src/rendering/throat97.gd").bind_pose(_face,_head,_body,Vector3(.0,.403,.016),.06,.062,.057)
		_face.set_shader_parameter("blink",blink)
		Portrait.Acting.Mood.accent(_face,t,.364*wait+.14*check,&"surprise")
		var lead := _window(t,3.43,3.66,5.08,5.44)+_window(t,10.36,10.59,12.55,12.81)
		var gaze := Vector2(.33-1.41*point-.93*lead,.047-.71*point+.2*breath)
		_face.set_shader_parameter("glance",gaze+Motion.fixation(t,.62)*.64)
		var sweep := .035*point*cos(5.24*t)
		_writing.position = Vector3(-.112,.652,.44).lerp(Vector3(.067,1.035+sweep,.587),point)
		_writing.position.y += .018*check+.106*point*(1.-point)
		_writing.position.x -= .071*sin(PI*point)
		_writing.rotation = Vector3(.054-.5*point,.007+point*.435,-.042+.038*breath)
		_arm(0,_writing.transform*WRIST)
		_folding.position = Vector3(.168,.611,.432).lerp(Vector3(.133,1.031,.521),wait)
		_folding.rotation = Vector3(.041-.775*wait,-.118-.386*wait,-.097-.51*wait)
		_arm(1,_folding.transform*Vector3(.026,.032,-.135))

	func _arm(i: int, wrist: Vector3) -> void:
		# The elbow stays outside the knee through the whole gesture.
		var side := -1. if i==0 else 1.
		var start := _shoulder102(Vector3(.209*side,.301,.016),wrist,.59)
		var axis := start.direction_to(wrist)
		var d := start.distance_to(wrist)
		var along := (d*d+.31*.31-.28*.28)/(2.*d)
		var spread := sqrt(maxf(.0,.31*.31-along*along))
		var out := Vector3(side*.72,-.793,-.61).slide(axis).normalized()
		var elbow := start+axis*along+out*spread
		elbow = Costume.Bend.Tailor.clear_ribs(start,elbow,wrist,_body.transform,.071)
		for pair in [[_upper[i],start,elbow,.31],[_lower[i],elbow,wrist,.28]]:
			var part: Node3D = pair[0]
			var delta: Vector3 = pair[2]-pair[1]
			var rotation_basis := Basis(Quaternion(Vector3.UP,delta.normalized()))
			rotation_basis.y *= delta.length()/float(pair[3])
			part.transform = Transform3D(rotation_basis,pair[1])
		Costume.Bend.follow(_upper[i],_lower[i],.31,.071,false,_body,-INF,null,_wrist105(i,true))
