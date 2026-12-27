extends Node3D
## Check actual compressed vertex colours and rig charts, including the profile.
## A headless pass cannot measure the screen-space filter or shadow maps.
const Face := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
const CAST := {
	"mother": preload("res://src/rendering/camp_mother.gd").FACE_ADULT,
	"refuge": preload("res://src/rendering/camp_mother.gd").WEAVE,
	"courier": preload("res://src/rendering/courier_actor.gd").FACE,
	"boy": preload("res://src/rendering/courier_boy.gd").FACE,
	"dugout": preload("res://src/rendering/dugout_commander.gd").FACE,
	"father": preload("res://src/rendering/fishing_father.gd").FACE,
	"family": preload("res://src/rendering/lida_family.gd").Relative.FAMILY_FACE,
	"orchard": preload("res://src/rendering/orchard_friend.gd").FACE,
	"neighbours": Actor.FABRIC,
	"village": preload("res://src/rendering/village_people.gd").Cloth,
	"road": preload("res://src/rendering/road_captives.gd").CLOTH,
}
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


func _geometry(arrays: Array, street: bool, label: String) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var chart: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ears := Vector2i.ZERO
	var skin := 0
	var eye := 0
	var hair := 0
	var mouth := 0
	var nail := 0
	var palm := 0
	var excluded := 0
	for i in colors.size():
		var ink := colors[i]
		if street and ink.a>=.65:
			if ink.a>.659 and ink.a<.6664:
				palm += 1
			elif ink.a>=.6664 and ink.a<.67:
				nail += 1
			else:
				excluded += 1
			continue
		var zone := ink.g if street else ink.b
		if zone<=.201:
			mouth += 1
		elif zone>=.65:
			eye += 1
		elif zone>=.36:
			hair += 1
		elif zone>=.244 and zone<=.26:
			skin += 1
			var mm := chart[i] if street else Vector2(points[i].x,points[i].y)*1000.
			if absf(mm.y-3.)<22. and absf(mm.x)>=95.:
				ears[int(mm.x>0.)] += 1
	print("MASK ",label," ",[skin,ears,mouth,hair,eye,palm,nail,excluded])
	check(skin>150 and ears.x>6 and ears.y>6,label+" both ear rims")
	check(eye>=242 and hair>25 and mouth>20,label+" separate cornea, hair and mouth")
	if not street:
		return
	var isolated := true
	for i in range(0,ids.size(),3):
		var a := colors[ids[i]].a
		for j in [1,2]:
			var b := colors[ids[i+j]].a
			if (a<.65)!=(b<.65) or (a<.681)!=(b<.681):
				isolated = false
	check(isolated and excluded>300,label+" no triangles crossing clothing boundary")
	check(nail==0 if label=="guard" else (nail>0 and palm>100),label+" nails and gloves")


func _material(code: String, label: String, grey: bool) -> void:
	var shader := Shader.new()
	shader.code = code
	var ok := not shader.get_shader_uniform_list().is_empty()
	for output in ["SSS_STRENGTH","SSS_TRANSMITTANCE_COLOR","SSS_TRANSMITTANCE_DEPTH"]:
		ok = ok and code.count(output)==1
	ok = ok and (code.contains("sss_mode_skin")!=grey)
	ok = ok and (code.contains("vec4(.38,.38,.38,transport89.y)") == grey)
	check(ok,label+" diffusion and transmission")


func _run() -> void:
	guard.begin("Scatter89")
	for label in CAST:
		_material(CAST[label],label,label in ["road","village"])
	_material(preload("res://src/player/hand_skin87.gdshader").code,"player hands",false)
	_material(preload("res://src/rendering/shaders/cast_hand87.gdshader").code,"actor hands",false)
	_material(preload("res://src/rendering/shaders/enemy_body.gdshader").code,"patrol",true)
	for i in 5:
		var mesh := Face.make(Shape.SECTIONS.Head,i,i==1)
		_geometry(mesh.surface_get_arrays(0),false,"portrait "+str(i))
	for role in ["boy","mother","teacher","guard"]:
		var actor := Actor.new()
		add_child(actor)
		actor.build(role,1)
		_geometry(actor._actor.piece.mesh.surface_get_arrays(0),true,role)
		actor.free()
	guard.end("Scatter89")
	guard.finish(passes,failures)
