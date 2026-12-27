extends Node3D
## Selected closures and pauses in existing Russian recordings. Times in
## seconds are fixed observations, not looked up in the generated table.
const Acting := preload("res://src/rendering/performance84.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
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


func _anchors() -> void:
	for pair: Array in [["way_0_1",.555],["way_0_7",2.535],["path_0_0",.175],
			["post_stove",.195],["bank_0_0",.455],["apples_02",.465],
			["porridge_02",.675],["camp_04",.635],["courier_01",1.545]]:
		var id: String = pair[0]
		var at: float = pair[1]
		var seal := Acting.lips(id,at).x
		check(seal>.7 and Acting.aperture(id,at)<.12,"%s closure at %.3f"%[id,at])
	check(Acting.aperture("bank_0_0",.56)>.38,"release into vowel")
	check(Acting.lips("fishing_02",2.025).z>.4,"upper teeth on lower lip")
	check(Acting.lips("fishing_02",2.29).y>.36,"rounded u")
	for pair: Array in [["way_0_1",1.86],["path_0_0",.79],["bank_0_0",1.62],
			["fishing_02",1.49],["apples_02",1.98],["post_stove",1.39]]:
		check(Acting.aperture(pair[0],pair[1])==.0 and Acting.lips(pair[0],pair[1])==Vector4.ZERO,
			"silent gap "+pair[0])


func _repeat() -> void:
	var p := Actor.new()
	add_child(p)
	p.set_meta("costume",["Сентябрь 1943","Нюра"])
	p.build("girl",1)
	var mat: ShaderMaterial = p._actor.fabric
	var target := Vector3(.1,1.3,-1.7)
	for fps in [24,60,120]:
		for i in 12:
			var t: float = .56-float(11-i)/fps
			var level := p.pronounce("bank_0_0",t,.68)
			p.pose(t,.0,level,.31,target)
		var jaw: float = mat.get_shader_parameter("speech")
		check(is_equal_approx(jaw,Acting.aperture("bank_0_0",.56)),"same vowel at %d fps"%fps)
	p.pronounce("",.0,.0)
	p.pose(.57,.0,.0,.31,target)
	check(mat.get_shader_parameter("speech")==.0 and mat.get_shader_parameter("mouth84")==Vector4.ZERO,"skip cancels the last vowel")
	p.free()


func _pair() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var first := Father.new()
	var second := Father.new()
	for actor in [first,second]:
		stage.add_child(actor)
		actor.build(1)
	Acting.mark(stage,"fishing_02",2.025)
	first.sample(3.,.7,.1,.0,.36,false)
	second.sample(3.,.0,.1,.0,.36,false)
	var jaw: float = first._skin.get_shader_parameter("jaw")
	check(is_equal_approx(jaw,Acting.aperture("fishing_02",2.025)),"staged jaw follows voice time")
	check(first._skin.get_shader_parameter("mouth84").z>.4 and second._skin.get_shader_parameter("mouth84")==Vector4.ZERO,"listener at rest")
	Acting.mark(stage,"fishing_02",1.49)
	first.sample(3.,.35,.1,.0,.36,false)
	check(first._skin.get_shader_parameter("jaw")==.0,"quiet tail overrides residual volume")
	stage.free()


func _run() -> void:
	guard.begin("Speech85")
	_anchors()
	_repeat()
	_pair()
	for i in 4:
		await get_tree().process_frame
	guard.end("Speech85")
	guard.finish(passes,failures)
