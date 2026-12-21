extends Node3D
## On the walk outside the dugout, the same toy and the same two mittens.
const Mother := preload("res://src/rendering/camp_mother.gd")
const Parcel := preload("res://src/rendering/courier_parcel.gd")
# Low-band speech levels, sampled after decoding each Ogg in 50 ms blocks.
const ENVELOPE := {
	1:[0,85,34,15,10,48,100,91,18,52,48,20,61,49,18,15,71,67,48,15,6,0,16,77,71,71,53,53,28,7,0,0,0,0,0,0,0,1,1,0,13,94,65,35,52,62,51,11,5,4,41,70,69,59,59,55,54,48,31,13,0,0,0,0,0],
	2:[20,46,79,97,100,92,43,72,88,78,57,56,66,80,11,0,20,64,13,2,7,61,18,48,70,66,64,72,69,41,10,0,0,0,0,0,0,0],
	3:[7,30,26,25,57,100,100,92,83,52,30,51,94,82,51,66,81,63,60,66,34,29,50,53,13,38,97,75,40,43,73,71,68,27,31,81,98,84,18,4,11,81,75,39,49,42,40,18,5,0,27,22,3,0,0,0,0,0],
	5:[0,70,43,17,69,39,48,78,98,93,67,52,52,46,13,2,1,1,0,0,0,0,0,0,0,16,35,38,100,79,54,66,33,42,85,81,67,47,100,100,41,9,0,8,15,71,55,28,32,77,61,13,5,66,83,42,69,92,65,23,60,65,39,19,20,25,14,2,0,22,24,14,0,0,0,0,0,0],
	6:[0,0,0,0,0,36,71,44,9,19,41,27,15,53,12,11,43,21,30,43,33,27,18,5,0,0,0,0,0,0,22,21,34,71,75,61,72,100,93,23,9,1,14,35,7,19,79,50,44,50,41,25,35,36,21,6,0,0,0,0,0],
	7:[21,78,99,100,29,12,33,83,79,69,40,11,2,0,0,0,0,0,0]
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
	if not still and ENVELOPE.has(line) and speech>=0.:
		var levels: Array = ENVELOPE[line]
		var frame := maxf(0.,speech*20.-.5)
		var i := floori(frame)
		if i+1<levels.size():
			voice = lerpf(levels[i],levels[i+1],frame-i)*.01
	mother.pose(t,line,voice,still,served)
	boy.pose(t,voice if line==2 else 0.,age if line==17 else 0.)


func serving_place() -> Vector3:
	return mother.to_global(Mother.BOWL)


# Applied after the ordinary camp pose, including idle breathing and blinks.
func serve(holding: float, taste: float, who: String, voice: float, still: bool, sharing := false) -> void:
	mother.serve(holding,taste,who,voice,still,sharing)
	var solemn := who in ["quiet","mother_sad","boy_sad"]
	if who in ["boy","boy_sad"] and not still:
		boy._skin.set_shader_parameter("speech",voice)
	if solemn:
		boy._head.rotate_x(.21)
		boy._skin.set_shader_parameter("look",Vector2(.19,-1.52))
		boy._skin.set_shader_parameter("smile",.036)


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

	func pose(t: float, voice: float, breath: float) -> void:
		var lift := smoothstep(0.,.45,breath)*(1.-smoothstep(1.65,2.3,breath))
		var inhale := sin(PI*lift)
		var rock := .01*sin(t*2.71)
		_body.position = Vector3(0,.607+.004*sin(t*3.),0)
		_body.rotation = Vector3(.05+rock-.036*lift,.033,-.037)
		_head.position = _body.transform*Vector3(.007,.486,.006)
		var pitch := -.115+.043*sin(t*1.09)+.022*voice+.262*lift
		var yaw := -.04+.065*sin(t*.94)-.13*lift
		_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,-.068+rock)*Basis(Vector3.UP,PI)
		_head.scale = Vector3(.88,.869,.878)
		var blink := 1.-smoothstep(.013,.113,absf(fposmod(t+.53,3.85)-1.925))
		_skin.set_shader_parameter("blink",blink)
		_skin.set_shader_parameter("speech",maxf(voice,.24*lift))
		_skin.set_shader_parameter("smile",.79-.67*lift)
		_skin.set_shader_parameter("look",Vector2(.26,1.-2.6*lift))
		# The vent at the very end of the tapered tail must meet the lips.
		var rest := _body.transform*Vector3(.018,.245,.191)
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
