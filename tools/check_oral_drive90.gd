extends Node3D
## Sample the materials actually used by game actors. The solver has separate
## contact, convergence and penetration tests in check_contact90.
const Acting := preload("res://src/rendering/performance84.gd")
const Street := preload("res://src/rendering/neighbours77.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const SHELTER := preload("res://src/rendering/road_refuge.gd")
const LEAF := preload("res://src/rendering/garrison_leaf.gd")
const CLIPS := ["way_2_6","way_8_0","path_2_1","wood_3_0","bank_1_0"]
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _readout(mat: ShaderMaterial) -> Vector4:
	var labial: Variant = mat.get_shader_parameter("labial90")
	if labial==null:
		return Vector4.ZERO
	var lingual: PackedVector4Array = mat.get_shader_parameter("lingual90")
	var pressure: Vector4 = mat.get_shader_parameter("pressure90")
	var jaw: float = mat.get_shader_parameter("jaw90")
	if labial.size()!=5 or lingual.size()!=5 or not pressure.is_finite() or not is_finite(jaw):
		return Vector4.INF
	var strength := Vector4(.0,.0,pressure.length(),absf(jaw))
	for j in 5:
		if not labial[j].is_finite() or not lingual[j].is_finite():
			return Vector4.INF
		strength.x=maxf(strength.x,labial[j].length())
		strength.y=maxf(strength.y,lingual[j].length())
	return strength


func _campaign() -> void:
	var actor := Street.new()
	add_child(actor)
	actor.build("mother",1)
	var mat: ShaderMaterial = actor._actor.fabric
	var target := Vector3(.1,1.37,-1.6)
	var peak := Vector4.ZERO
	for id: String in CLIPS:
		var best := Vector4.ZERO
		var frames := mini(220,int(Acting.tracks()[id][0].length()*.3))
		for i in frames:
			var t := i/30.
			var level := actor.pronounce(id,t,.46)
			actor.pose(1.+t,.0,level,.1,target)
			var response := _readout(mat)
			best = best.max(response)
			actor.pose(1.+t,.0,level,.1,target)
			if _readout(mat)!=response:
				check(false,"unpaused contact on "+id)
				break
		print("MAX ",id," ",best)
		peak=peak.max(best)
		check(best.is_finite() and best.x>.01 and best.y>.01,id+" lip and tongue displacement")
		check(best.z>.01 and best.w>.00001,id+" contact load and jaw response")
		actor.pronounce("",.0,.0)
		actor.pose(1.+frames/30.,.0,.0,.0,target)
		check(_readout(mat)==Vector4.ZERO,id+" cancellation clears all contacts")
	check(peak.x<9. and peak.y<9. and peak.w<1.,"bounded displacement on recorded speech")
	actor.free()


func _staged() -> void:
	var frame := 0
	var best := .0
	for i in 350:
		var t := .01*i
		var lift := Acting.lips("fishing_02",t).w
		if lift>best:
			frame=i
			best=lift
	var at := frame*.01
	var father := Father.new()
	add_child(father)
	father.build(2)
	var skin := father._skin
	Acting.mark(father,"fishing_02",at)
	father.sample(2.,.73,.25,.5,.0,false)
	var start := _readout(skin)
	check(start.is_finite() and start.y>.01,"tongue driven in the fishing memory")
	check(is_equal_approx(skin.get_shader_parameter(Acting.TRAVEL),8.3),"shared jaw excursion")
	Acting.mark(father,"fishing_02",at+.03)
	father.sample(2.03,.42,.25,.5,.0,false)
	Acting.mark(father,"fishing_02",at)
	father.sample(2.,.73,.25,.5,.0,false)
	check(_readout(skin)==start,"rewind discards previous velocity")
	father.sample(2.,.0,.25,.5,.0,false)
	check(_readout(skin)==Vector4.ZERO,"listener has no pressure")
	father.free()
	var pair := SHELTER.new()
	pair.attach(self)
	Acting.mark(pair,"road_girl",.825)
	pair.talk(Acting.speaker_level(pair,.0),.0)
	check(_readout(pair._pair._eyes).z>.0,"closed lips on quiet road consonant")
	check(_readout(pair._pair._skin)==Vector4.ZERO,"mother stays at rest")
	pair.free()
	var leaf := LEAF.new()
	leaf.attach(self)
	Acting.mark(leaf,"post_stove",.195)
	leaf.pose(.195,.1,Acting.speaker_level(leaf,.0),.0)
	check(_readout(leaf._older.fabric).z>.0,"brother speaks with a seal")
	Acting.mark(leaf,"post_hush",.215)
	leaf.pose(.215,.12,.0,Acting.speaker_level(leaf,.34))
	check(_readout(leaf._older.fabric)==Vector4.ZERO,"previous brother releases")
	check(_readout(leaf._younger.fabric).length()>.01,"new speaker has independent contacts")
	leaf.free()


func _uniformed() -> void:
	var head := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader=preload("res://src/rendering/shaders/enemy_body.gdshader")
	head.material_override=skin
	add_child(head)
	Acting.guard_mouth(head,.0,.18)
	Acting.guard_mouth(head,.03,.63)
	var result := _readout(skin)
	check(result.is_finite() and result.x>.0 and result.y>.0,"uniformed actor follows untracked voice")
	Acting.guard_mouth(head,-.1,.0)
	check(_readout(skin)==Vector4.ZERO,"patrol reset")
	head.free()


func _run() -> void:
	guard.begin("OralDrive90")
	_campaign()
	_staged()
	_uniformed()
	for i in 8:
		await get_tree().process_frame
	guard.end("OralDrive90")
	guard.finish(passed,failed)
