extends Node3D
## On the walk outside the dugout, the same toy and the same two mittens.
const Mother := preload("res://src/rendering/camp_mother.gd")
const Parcel := preload("res://src/rendering/courier_parcel.gd")
# Low-band speech levels, sampled after decoding each Ogg in 50 ms blocks.
const ENVELOPE := {
	1:[0,48,100,17,45,56,100,65,0,28,89,7,92,100,10,25,83,100,92,73,12,6,0,0,0,43,100,100,80,67,71,51,36,0,0,0,0,0,0,0,0,0,0,7,85,93,52,57,88,12,11,8,11,53,79,84,77,69,68,75,72,23,0,0,0,0],
	2:[0,0,72,100,100,100,66,45,11,13,100,88,54,59,85,49,10,7,56,72,28,15,33,48,32,60,69,71,53,46,25,0,0,0,0,0,0,0],
	3:[0,55,100,100,86,22,7,0,83,100,74,57,86,77,65,50,33,0,0,0,0,0,32,85,69,6,86,92,69,81,68,85,70,100,25,62,100,100,65,10,0,9,83,76,66,73,74,69,25,10,9,35,40,29,0,0,0,0],
	5:[0,65,62,18,100,49,21,80,88,87,71,62,55,35,6,6,0,0,0,0,0,0,0,0,0,20,56,100,100,73,67,34,0,0,0,0,0,0,0,82,92,81,100,100,28,18,0,45,100,87,68,21,100,47,0,62,84,62,76,83,74,38,50,96,58,16,16,52,10,6,6,32,36,26,0,0,0,0],
	6:[0,6,7,0,96,73,11,11,87,80,48,89,66,0,22,100,46,45,83,56,47,24,0,0,0,0,0,0,0,0,0,0,0,0,83,100,87,100,100,10,21,28,100,40,12,100,99,9,15,10,60,85,78,41,75,62,40,0,0,0,0,0],
	7:[0,14,100,53,29,25,59,100,90,10,0,0,0,0,0,0,0,0,0]
}
var mother := Mother.new()
var served := false
var boy := Whistler.new()


func _ready() -> void:
	var quality := int(GameState.settings.get("graphics_quality",1))
	add_child(mother)
	mother.build(quality)
	add_child(boy)
	boy.position = Vector3(-.51,0,.275)
	boy.rotation.y = .205
	boy.build(quality)
	sample(0.,0,0.,true)


func sample(clock: float, line: int, speech: float, still: bool) -> void:
	var t := 0. if still else clock
	var age := 0. if still else maxf(0.,speech)
	var voice := 0.
	var phase := 0.
	if not still and ENVELOPE.has(line) and speech>=0.:
		var levels: Array = ENVELOPE[line]
		phase = clampf(speech*20./maxi(1,levels.size()),.0,1.)
		var frame := maxf(0.,speech*20.-.5)
		var i := floori(frame)
		if i+1<levels.size():
			voice = lerpf(levels[i],levels[i+1],frame-i)*.01
		voice = preload("res://src/rendering/performance84.gd").speaker_level(self,voice)
	# The eyes find each other before the heads turn. Both actors return
	# to their continuous idle pose by the end of the line.
	var call := phase if line==2 else .0
	var turn := smoothstep(.03,.36,call)-smoothstep(.58,.96,call)
	var glimpse := smoothstep(.0,.12,call)-smoothstep(.53,.73,call)
	mother.pose(t,line,voice,still,served,phase)
	boy.pose(t,voice if line==2 else 0.,age if line==17 else 0.,turn,glimpse,still)


func serving_place() -> Vector3:
	return mother.to_global(Mother.BOWL)


# Applied after the ordinary camp pose, including idle breathing and blinks.
func serve(holding: float, taste: float, who: String, voice: float, still: bool, sharing := false) -> void:
	mother.serve(holding,taste,who,voice,still,sharing)
	var solemn := who in ["quiet","mother_sad","boy_sad"]
	if who in ["boy","boy_sad"] and not still:
		boy._skin.set_shader_parameter("speech",voice)
		preload("res://src/rendering/performance84.gd").shape(boy,boy._skin,voice,&"speech",mother._serve_clock)
	if solemn:
		boy._head.rotate_x(.21)
		boy._skin.set_shader_parameter("look",Vector2(.19,-1.52))
		Mother.Portrait.Acting.Mood.accent(boy._skin,mother._serve_clock,.036)


class Whistler extends "res://src/rendering/courier_boy.gd":
	var toy: Node3D

	func build(quality: int) -> void:
		super.build(quality)
		_begin()
		_oval(Vector3(.004,.411,.016),Vector3(.084,.056,.097),SCARF)
		_end(_body)
		# Carve just the whistle. The wet layers of the parcel stay indoors.
		var parcel := Parcel.new()
		parcel._wood = parcel._shader(Parcel.WOOD)
		parcel._songbird()
		toy = parcel.bird
		add_child(toy)
		parcel.free()

	func pose(t: float, voice: float, breath: float, turn := 0., glimpse := 0., still := false) -> void:
		var lift := smoothstep(0.,.45,breath)*(1.-smoothstep(1.65,2.3,breath))
		var inhale := sin(PI*lift)
		var chest := Costume.Body.Air.breathe(_body,t,.56,.27+.44*inhale,voice,true,still,Costume.Body.Air.CHILD)
		var draw := smoothstep(.0,.32,breath)-smoothstep(.48,1.48,breath)
		var rock := .01*chest
		_body.position = Vector3(-.007*inhale,.607+.004*chest+.009*draw,-.009*draw)
		_body.rotation = Vector3(.05+rock-.036*lift,.033+.197*turn,-.037+.035*turn)
		_head.position = _body.transform*Vector3(.007,.486,.006)
		var pitch := -.115+.043*sin(t*1.09)-.042*draw+.262*lift-.086*turn
		var yaw := -.04+.065*sin(t*.94)-.13*lift+.633*turn
		_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,-.068+rock)*Basis(Vector3.UP,PI)
		_head.scale = Vector3(.88,.869,.878)
		var blink := .0 if still else Motion.Blink.sample(t,.51,3.85,1.382)
		_skin.set_shader_parameter("blink",blink)
		_skin.set_shader_parameter("speech",maxf(voice,.24*lift))
		Portrait.Acting.react(self,_skin,t,voice,.46-.31*lift,.08,.51)
		Hair.move_locks(_head,t,false,.77)
		preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_body,Vector3(.007,.344,.008),.05,.052,.072)
		dress86(t,still or GameState.flag("reduce_motion"))
		Portrait.Acting.Mood.accent(_skin,t,.79-.67*lift)
		var look := Vector2(.26-2.38*glimpse,1.-2.6*lift+.53*glimpse)
		_skin.set_shader_parameter("look",look+Motion.fixation(t,2.36)*.63)
		# The vent at the very end of the tapered tail must meet the lips.
		var rest := _body.transform*Vector3(.018,.245+.057*turn,.191+.031*turn)
		toy.rotation = Vector3(-.095,lerpf(.16,1.42,lift),.058+rock+.065*lift)
		var lips := _head.transform*Vector3(0,-.034,-.103)
		var at_mouth := lips-toy.basis*Vector3(.067,.016,0.)
		toy.position = rest.lerp(at_mouth,lift)+Vector3(0,0,.046*inhale)
		for i in 2:
			_hold(i,lift)

	func _hold(i: int, lift: float) -> void:
		var side := -1. if i==0 else 1.
		var start := _body.transform*Vector3(.117*side,.308,.007)
		var palm := _palms[i]
		palm.rotation = Vector3(.055-.47*lift,-.91*side,.59*side)
		var grip := toy.position+Vector3(.028*side,-.039,.002*side)
		var wrist := grip-palm.basis*Vector3(0,0,.05)
		palm.position = wrist
		var axis := start.direction_to(wrist)
		var span := start.distance_to(wrist)
		var along := (.211*.211-.19*.19+span*span)/(2.*span)
		var pole := Vector3(side*.36,-1.,-.15).slide(axis).normalized()
		var joint := start+axis*along+pole*sqrt(maxf(0.,.211*.211-along*along))
		_upper[i].transform = Transform3D(Basis(Quaternion(Vector3.UP,start.direction_to(joint))),start)
		_lower[i].transform = Transform3D(Basis(Quaternion(Vector3.UP,joint.direction_to(wrist))),joint)
