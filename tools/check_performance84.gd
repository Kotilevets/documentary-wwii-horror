extends Node3D
## Inspect the data, the walking actor and the live SubViewport dialogue.
const Acting := preload("res://src/rendering/performance84.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
const Fishing := preload("res://src/scenes/epilogue/fishing.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passes += int(ok)
	failures += int(not ok)


func _tracks() -> void:
	var all := Acting.tracks()
	check(all.size()==558,"campaign and staged lines")
	var bad: Array = []
	var keys := RegEx.create_from_string("^[0-9A-F]+$")
	var energy := RegEx.create_from_string("^[0-9A-F]+$")
	var frames := 0
	for id: String in all:
		var row: Array = all[id]
		var audio := load("res://assets/audio/sfx/"+id+".ogg") as AudioStream
		var n: int = row[0].length()
		frames += n
		if not audio or row.size()!=3 or n!=row[1].length() or n!=row[2].length() or not energy.search(row[2]) \
				or not keys.search(row[0]) or not energy.search(row[1]) \
				or absf(n-Acting.FPS*audio.get_length())>1.25 or Acting.lips(id,n/Acting.FPS+.001)!=Vector4.ZERO:
			bad.append(id)
	check(bad.is_empty(),"%d frames, valid channels and audio duration %s"%[frames,str(bad.slice(0,5))])
	check(Acting.lips("way_0_7",-.02)==Vector4.ZERO and Acting.lips("",2.)==Vector4.ZERO,"pre-roll and stopped")
	var extremes := Vector4.ZERO
	var spread := .0
	for id: String in all:
		for i in all[id][0].length():
			var cue := Acting.lips(id,i/Acting.FPS)
			extremes = extremes.max(cue)
			spread = minf(spread,cue.y)
	check(extremes.x>.9 and extremes.y>.82 and spread<-.82 and extremes.z>.8 and extremes.w>.8,"closure, rounding, spreading, fricatives and tongue")


func _walking() -> void:
	var a := Actor.new()
	add_child(a)
	a.build("mother",1)
	var mat: ShaderMaterial = a._actor.fabric
	var target := Vector3(.1,1.35,-1.7)
	a.pose(1.,.0,.0,.0,target)
	var calm: Vector4 = mat.get_shader_parameter("action84")
	var t: float = (Acting.tracks()["way_0_7"][0].find("7")+.5)/Acting.FPS
	var level := a.pronounce("way_0_7",t,.64)
	a.pose(1.18,.0,level,.86,target)
	var fear: Vector4 = mat.get_shader_parameter("action84")
	var cue: Vector4 = mat.get_shader_parameter("mouth84")
	check(fear.y>calm.y+.5,"worry reaches brow and cheeks")
	check(cue.y>.2 and cue==Acting.lips("way_0_7",t) and level>0.,"walking speaker uses rounded vowel")
	a.pronounce("",.0,.0)
	a.pose(1.2,.0,.0,.0,target)
	check(mat.get_shader_parameter("mouth84")==Vector4.ZERO,"speaker change")
	a.pronounce("way_0_7",t,.64)
	check(mat.get_shader_parameter("mouth84")==cue,"repeatable seek")
	a.free()


func _braids() -> void:
	var girl := Actor.new()
	add_child(girl)
	girl.build("girl",1)
	var mat: ShaderMaterial = girl._actor.fabric
	var target := Vector3(.0,1.3,-1.7)
	girl.pose(1.,.0,.0,.0,target)
	girl.rotation.y = .8
	girl.pose(1.05,.0,.0,.0,target)
	var lag: Vector3 = mat.get_shader_parameter("braid_tip84")
	check(lag.length()>.005 and lag.length()<=.0231,"braid follows a turn within bounds")
	girl.pose(1.05,.0,.0,.0,target)
	check(lag==mat.get_shader_parameter("braid_tip84"),"paused braid")
	girl.pose(.2,.0,.0,.0,target)
	check(mat.get_shader_parameter("braid_tip84")==Vector3.ZERO,"no hair impulse after seek")
	girl.free()


func _river() -> void:
	var f := Fishing.new()
	f.words = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/fishing.json"))
	add_child(f)
	f.set_process(false)
	var mat: ShaderMaterial = f.world.father._skin
	var seen := 0
	for i in range(1,159,3):
		f.elapsed = 3.06+i*.025
		f.clock = f.elapsed
		f._present()
		var value: Vector4 = mat.get_shader_parameter("mouth84")
		if value!=Vector4.ZERO and value==Acting.lips(f.words.lines[1].clip,f._speech_time):
			seen += 1
	check(seen>=8 and f._current==1,"river dialogue through viewport, %d voiced samples"%seen)
	check(Acting.cue_for(self)==Vector4.ZERO,"no cross-scene speech")
	f.elapsed = 7.49
	f._present()
	check(mat.get_shader_parameter("mouth84")==Vector4.ZERO,"mouth releases after last word")
	f.finish()
	f.free()


func _run() -> void:
	guard.begin("Performance84")
	var quiet := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_tracks()
	_walking()
	_braids()
	_river()
	GameState.settings["reduce_motion"] = quiet
	for i in 10:
		OS.delay_msec(8)
		await get_tree().process_frame
	guard.end("Performance84")
	guard.finish(passes,failures)
