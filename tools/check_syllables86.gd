extends Node3D
## Read back actual sampled mouth and jaw values. The test clock runs
## independently of the CTC compiler and of the earlier volume envelope.
const Acting := preload("res://src/rendering/performance84.gd")
const Tape := preload("res://src/rendering/tape_voice.gd")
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


func _readings() -> void:
	# Two adjacent CTC peaks only 20 ms apart. A consonant cannot
	# appropriate the preceding vowel merely because of anticipation.
	for row in [["way_2_0",481],["way_4_5",255],["wood_2_6",51],["bank_1_6",411]]:
		var key: String = row[0]
		var t: float = (row[1]+.5)*.01
		check(Acting.lips(key,t).x<.3 and Acting.aperture(key,t)>.13,key+" first vowel")
		check(Acting.lips(key,t+.02).x>.79 and Acting.aperture(key,t+.02)<.1,key+" stop")
	for row in [["apples_02",41],["fishing_03",11],["bank_2_2",565],
			["path_0_5b",31],["post_stove",27],["wood_8_7",189],["bank_2_2b",451]]:
		var peak := .0
		for i in range(-3,5):
			peak = maxf(peak,Acting.aperture(row[0],(float(row[1])+i+.5)*.01))
		check(peak>.15,row[0]+" short vowel")
	var hold := Acting.lips("tape_04",.38)
	check(hold.y>.9 and Acting.aperture("tape_04",.38)>.28,"sustained Ну")
	check(Acting.lips("tape_04",.52).y<-.4 and Acting.lips("tape_04",.89).y>.36,"с and ш")
	check(Acting.lips("post_stove",.365).w>.53,"ч in спрячь")
	check(Acting.lips("fishing_02",2.29).y>Acting.lips("fishing_02",.725).y+.15,"у and о")
	check(Acting.lips("way_0_3",.527).y>-.25 and Acting.aperture("way_0_3",.527)>.19,"Коля held vowel")
	check(Acting.lips("morning_02",.72)==Vector4.ZERO,"Моя tail")
	check(Acting.lips("farewell_16",1.56).x<.15 and Acting.lips("farewell_16",1.69).x>.82,"От папы")


func _recording() -> void:
	var scene := Node3D.new()
	add_child(scene)
	var tape := Tape.new()
	scene.add_child(tape)
	var order: Array[int] = [0,1]
	tape.play(order,0,true)
	tape.advance(Tape.LEADER+.32)
	tape.mark_live(scene)
	var id: String = tape.story().lines[4].clip
	check(tape.line==4 and Acting.cue_for(scene)==Acting.lips(id,.32),"live take uses the active question")
	var value := Acting.cue_for(scene)
	tape.pause(true)
	tape.advance(1.)
	tape.mark_live(scene)
	check(value==Acting.cue_for(scene),"paused interview")
	tape.seek(1)
	tape.mark_live(scene)
	check(Acting.cue_for(scene)==Vector4.ZERO,"rewind clears previous question")
	tape.advance(Tape.LEADER+.39)
	tape.mark_live(scene)
	check(tape.line==7 and Acting.cue_for(scene)==Acting.lips(tape.story().lines[7].clip,.39),"second take seeks locally")
	tape.play(order,0,false)
	tape.advance(Tape.LEADER+.32)
	tape.mark_live(scene)
	check(Acting.cue_for(scene)==Vector4.ZERO,"monitor playback has no live speaker")
	tape.stop()
	Acting.mark(scene,"way_2_0",4.835)
	check(Acting.speaker_level(scene,.0)>.0,"an unvoiced closure survives the coarse audio gate")
	Acting.mark(scene,"way_0_1",1.86)
	check(Acting.speaker_level(scene,.0)==.0,"no new motion during silence")
	scene.free()


func _quiet_speakers() -> void:
	# Both moments have zero in the old 20 Hz amplitude envelope.
	var shelter := preload("res://src/rendering/road_refuge.gd").new()
	shelter.attach(self)
	Acting.mark(shelter,"road_girl",.825)
	shelter.talk(Acting.speaker_level(shelter,.0),.0)
	check(shelter._pair._eyes.get_shader_parameter("mouth84").x>.8,"road girl holds closure")
	check(shelter._pair._skin.get_shader_parameter("mouth84")==Vector4.ZERO,"mother listens")
	shelter.free()
	var leaf := preload("res://src/rendering/garrison_leaf.gd").new()
	leaf.attach(self)
	Acting.mark(leaf,"post_stove",.195)
	leaf.pose(.195,.1,Acting.speaker_level(leaf,.0),.0)
	check(leaf._older.fabric.get_shader_parameter("mouth84").x>.8,"elder brother holds closure")
	check(leaf._younger.fabric.get_shader_parameter("mouth84")==Vector4.ZERO,"younger brother listens")
	Acting.mark(leaf,"post_hush",.215)
	leaf.pose(.215,.12,.0,Acting.speaker_level(leaf,.34))
	check(leaf._older.fabric.get_shader_parameter("mouth84")==Vector4.ZERO,"previous speaker rests")
	leaf.free()


func _run() -> void:
	guard.begin("Syllables86")
	_readings()
	_recording()
	_quiet_speakers()
	for i in 12:
		OS.delay_msec(8)
		await get_tree().process_frame
	guard.end("Syllables86")
	guard.finish(passes,failures)
