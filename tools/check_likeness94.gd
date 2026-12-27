extends Node3D
## Inspect the actual shader parameters, including re-used materials.
const Portrait := preload("res://src/rendering/portrait.gd")
const Rig := preload("res://src/rendering/neighbours77.gd")
const Roster := preload("res://src/rendering/patrol_roster.gd")
const Cast := Portrait.Cast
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


func _read(mat: ShaderMaterial) -> Array:
	var result := []
	for param in ["bias94","frame94","relief94","support94","wear_age94","sculpt92","iris87","groom88","complexion87"]:
		result.append(mat.get_shader_parameter(param))
	return result


func _families() -> void:
	var mat := ShaderMaterial.new()
	var identities := {}
	for face in Portrait.Cast.size():
		Portrait.bind_skin(mat,face)
		var values := _read(mat)
		var bias: Vector4 = values[0]
		var shape: Vector4 = values[1]
		var detail: Vector4 = values[2]
		check(bias.is_finite() and bias.length()>0. and bias.abs()[bias.abs().max_axis_index()]<=1.7 and
				absf(bias.y)<=.85 and shape.length()<5. and absf(detail.z)<1.2 and detail.x==float(face+1)
				and not identities.has(bias),"measured profile "+str(Portrait.Cast.keys()[face]))
		identities[bias] = true
	for pair in [["kolya",Cast.YOUTH,Cast.MILLER],["lida",Cast.GIRL,Cast.ELDER],
			["lida_brother",Cast.BOY,Cast.NEIGHBOUR]]:
		Portrait.bind_skin(mat,pair[1],pair[0])
		var young := _read(mat)
		Portrait.bind_skin(mat,pair[2],pair[0])
		var older := _read(mat)
		check(young[2]==older[2] and young[0].normalized().is_equal_approx(older[0].normalized()) and
				young[3].w==older[3].w and young[3].x<older[3].x and young[4]<older[4],
				str(pair[0])+" axes and side survive ageing")
		Portrait.individualise94(mat,pair[0])
		check(_read(mat)==older,"no accumulated offset "+str(pair[0]))


func _secondary() -> void:
	var mat := ShaderMaterial.new()
	for tag in Portrait.Likeness.SECONDARY:
		var face := Portrait.identity("girl",tag)
		Portrait.bind_skin(mat,face)
		var base := _read(mat)
		var key := Portrait.Likeness.role_key(tag,"girl",1)
		Portrait.bind_skin(mat,face,key)
		var alt := _read(mat)
		Portrait.bind_skin(mat,face)
		check(base==_read(mat) and base[1]!=alt[1] and base[5]!=alt[5] and base[6]!=alt[6]
				and base[7].w!=alt[7].w and base[8].z!=alt[8].z,
				"shared atlas, independent features and clean rebind "+tag)


func _guards() -> void:
	var seen := {}
	var head := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://src/rendering/shaders/enemy_body.gdshader")
	head.material_override = skin
	Portrait.bind_skin(head.material_override,Cast.SOLDIER)
	var base := head.material_override
	for key in Roster.CAST:
		Roster.dress(head,key)
		var values := _read(head.material_override)
		var years: float = Roster.CAST[key][Roster.GROOMING].x
		check(not seen.has(values[0]) and is_equal_approx(values[4],clampf((years-9.)/68.,.05,.95))
				and values[2].x>18., "independent guard "+str(key))
		seen[values[0]]=true
	check(_read(base)[2].x==Cast.SOLDIER+1,"original material still isolated")
	head.free()


func _cast() -> void:
	var seen := {}
	for book in ["hamlet","path78","approach79","return80"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/"+book+".json"))
		for role in data.cast:
			var title: String = data.cast[role]
			var actual: String = {"little":"girl","visitor":"mother"}.get(role,role)
			var actor := Rig.new()
			add_child(actor)
			actor.set_meta("costume",["Май 1941",title])
			actor.build(actual,1)
			var start := _read(actor._actor.fabric)
			actor.pronounce("way_0_1",.625,.94)
			actor.pose(1.33,.0,.93,.01,Vector3(0,1.31,-2.))
			var stable := _read(actor._actor.fabric)==start
			actor.set_meta("costume",["Сентябрь 1943",title])
			actor.build(actual,2)
			var finish := _read(actor._actor.fabric)
			check(start==finish and stable and seen.get(start[0],title)==title,
					"%s %s stable through speech and costume" % [book,title])
			seen[start[0]]=title
			actor.free()
	check(seen.size()>=20,"distinct named speakers in four route books")


func _run() -> void:
	guard.begin("Likeness94")
	_families()
	_secondary()
	_guards()
	_cast()
	for i in 12:
		await get_tree().process_frame
	guard.end("Likeness94")
	guard.finish(passed,failed)
