extends Node3D
## A character's identity survives a costume change and a restored chapter.
const Face := preload("res://src/rendering/portrait.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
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


func _walkers() -> void:
	var seen := {}
	var actor := Actor.new()
	add_child(actor)
	for pair in [["mother","Мама"],["girl","Варя"],["boy","Петька"],["boy","Митя"],["boy","Сашка"],
			["girl","Вера"],["teacher","Анна Павловна"],["grandma","Тётя Поля"],["neighbour","Мельник"]]:
		var tag := str(pair[1])
		var key := Face.identity(pair[0],tag)
		check(not seen.has(key),tag+" unique portrait")
		seen[key] = true
		for period in ["Июнь 1941","Сентябрь 1943"]:
			actor.set_meta("costume",[period,tag])
			actor.build(pair[0],1)
			var mat := actor._actor.fabric
			actor.pose(1.33,.0,.46,.17,Vector3(.1,1.35,-1.7))
			var atlas := Face.ATLAS if key<9 else Face.RETURN
			var mouth: Vector4 = mat.get_shader_parameter("cast_lips")
			check(mat.get_shader_parameter("cast_atlas")==atlas and int(mouth.w)==key%9,tag+" "+period)
			actor.articulate(Vector2(-.5,.75))
			check(mat.get_shader_parameter("articulation")==Vector2(-.5,.75),tag+" consonant")
			actor.articulate(Vector2.ZERO)
			check(mat.get_shader_parameter("articulation")==Vector2.ZERO,tag+" rest")
	actor.free()


func _audio() -> void:
	var cues: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/articulation83.json"))
	var total := 0
	for route in ["way","path78","approach79","return80"]:
		var path := "res://assets/data/%s_voice.json" % route
		var levels: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var valid := true
		for key in levels:
			var s := str(cues.get(key,""))
			valid = valid and levels[key].size()==s.length() and FileAccess.file_exists("res://assets/audio/sfx/"+key+".ogg")
			for i in s.length():
				var p := Actor.lip_cue(s,i+.5)
				valid = valid and absf(p.x)<=1. and p.y>=.0 and p.y<=1.
				if levels[key][i]<3:
					valid = valid and s[i]=="C"
			total += 1
		check(valid,route+" aligned cue tracks")
	check(total==294 and total==cues.size(),"all walking chapter lines")
	check(Actor.lip_cue("ACE",.5)==Vector2(-.5,0.) and Actor.lip_cue("ACE",3.)==Vector2.ZERO,"interpolation and end")
	check(Actor.lip_cue("Y",0.)==Vector2.ONE and Actor.lip_cue("",.0)==Vector2.ZERO,"rounding and frication")


func _run() -> void:
	guard.begin("Portraits83")
	for atlas in [Face.ATLAS,Face.RETURN]:
		check(atlas.get_size()==Vector2(1254,1254),"source sheet dimensions")
	for i in Face.LANDMARKS.size():
		var a: Array = Face.LANDMARKS[i]
		var col := i%3
		var row := floori(float(i%9)/3.)
		check(a[0]-a[2]>col*418 and a[0]+a[2]<(col+1)*418 and a[1]>row*418 and
				a[1]<a[3] and a[3]<a[4] and a[4]<a[5] and a[5]<(row+1)*418,"portrait landmarks "+str(i))
	_walkers()
	_audio()
	for i in 3:
		await get_tree().process_frame
	guard.end("Portraits83")
	guard.finish(passes,failures)
