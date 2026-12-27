extends Node3D
## Exercise the same shared surfaces as the game, including both mesh densities.
const Family := preload("res://src/rendering/village_people.gd")
const Neighbor := preload("res://src/rendering/neighbours77.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Wall := preload("res://src/rendering/garrison_leaf.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
const Guard := preload("res://src/ai/enemy.tscn")
const Maps := preload("res://src/rendering/hand_maps91.gd")
const Portrait := preload("res://src/rendering/portrait.gd")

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


func _bound(mat: ShaderMaterial, face: int) -> bool:
	var available := {}
	for entry in mat.shader.get_shader_uniform_list():
		available[entry.name]=true
	for item in [&"hand_color91",&"hand_normal91",&"hand_material91",&"hand_seed91"]:
		if not available.has(item): return false
	return mat.get_shader_parameter(&"hand_color91")==Maps.COLOR_MAP and \
			mat.get_shader_parameter(&"hand_normal91")==Maps.NORMAL_MAP and \
			mat.get_shader_parameter(&"hand_material91")==Maps.MATERIAL_MAP and \
			mat.get_shader_parameter(&"hand_seed91")==float(face)


func _skinned(mesh: ArrayMesh, label: String, hands := 2, opening := 0) -> void:
	var a := mesh.surface_get_arrays(0)
	var bytes: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ink: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ok: bool = mesh.get_surface_count()==1 and bytes.size()==uv.size()*8 and uv.size()==a[Mesh.ARRAY_TEX_UV2].size()
	# Count individual strips. Each hand contributes a palm and five
	# complete digits. A separate wrist can add another short palm strip.
	var starts := [0,0,0,0,0,0]
	var tips := [0,0,0,0,0,0]
	var prior := 0
	var movable := 0
	var mapped := 0
	for i in uv.size():
		var offset := i*8
		var code := bytes.decode_half(offset+6)
		var id := roundi(code)
		if code!=float(id) or id< -1 or id>5:
			ok=false
			break
		if id!=0:
			mapped+=1
			var x := bytes.decode_half(offset)
			var z := bytes.decode_half(offset+2)
			var phase := bytes.decode_half(offset+4)
			var zone := maxi(0,id)
			var nail := ink[i].a>.665
			ok = ok and absf(x*x+z*z-1.)<.003
			if id>0:
				ok = ok and phase>=-.201 and phase<3.37 and absf(ink[i].a-.665)<.004
				if nail: ok=ok and phase>2.3 and z>.0
			else:
				ok = ok and phase>=.0 and phase<=1.
			if prior!=id:
				starts[zone]+=1
				if id==1 and absf(uv[i].y)>8.: movable+=1
			if phase>.99 and id<0 or id>0 and nail: tips[zone]+=1
		prior=id
	for j in 6:
		ok = ok and (starts[j]==hands if j else starts[j]>=hands) and tips[j]>=hands
	ok = ok and movable==opening and (mapped==0)==(hands==0)
	check(ok,"%s, %d mapped, %d moving grips"%[label,mapped,movable])


func _rigged(quality: int) -> void:
	var suffix := " tier "+str(quality)
	for role in Family.Role.size():
		var model := Family.Pattern.new().make(role,quality)
		var gloved := role in [Family.Role.ESCORT,Family.Role.REAR]
		_skinned(model,"crossing "+str(Family.Role.keys()[role])+suffix,0 if gloved else 2)
	for role: String in Neighbor.STATURE:
		_skinned(Neighbor.Tailor.new().sew(role,1,quality),"neighbor "+role+suffix,0 if role=="guard" else 2)
	for i in Road.PLACES.size():
		var opening := 1 if i==0 else 2 if i==1 else 0
		_skinned(Road.Tailor.new().cut(i,quality,true),"road "+str(i)+suffix,2,opening)
	_skinned(Wall.Seamstress.new().cut(3,quality),"leaflet"+suffix,2,2)
	_skinned(Wall.Seamstress.new().cut(1,quality),"lookout"+suffix)
	_skinned(Road.Tailor.new().cut(0,quality),"homecoming"+suffix)


func _stage(part: MeshInstance3D, face: int, palms: int, label: String) -> void:
	var mat := part.material_override as ShaderMaterial
	var a := part.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var phase: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var ink: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ok: bool = _bound(mat,face) and mat.get_shader_parameter(&"hand_age91")==Portrait.AGE87[face]
	var front := [0,0,0,0,0,0]
	var back := [0,0,0,0,0,0]
	var tips := [0,0,0,0,0,0]
	for i in phase.size():
		if face==Portrait.Cast.EGOR:
			if ink[i].g>=.78 or ink[i].b>.88: continue
		elif absf(ink[i].a-.12)>.004: continue
		var id := roundi(phase[i].y)
		if id==0 or id>5 or id< -1:
			ok=false
			break
		var zone := maxi(0,id)
		ok = ok and absf(uv[i].length_squared()-1.)<.001 and phase[i].x>=.0 and phase[i].x<=3.361
		if uv[i].y>.90: back[zone]+=1
		if uv[i].y<-.90: front[zone]+=1
		if phase[i].x>(2.99 if id>0 else .99) and uv[i].y>.9: tips[zone]+=1
	for j in 6:
		ok = ok and mini(front[j],back[j])>=palms and tips[j]>=palms
	check(ok,label+" palm, pads, five dorsal tips and age")


func _refuge(quality: int) -> void:
	var pair := Refuge.Travellers.new()
	add_child(pair)
	pair.sit(quality)
	pair.listen(2.,.12,1.9)
	var suffix := " tier "+str(quality)
	_stage(pair._clasp.get_child(0),Portrait.Cast.MOTHER,1,"mother clasp"+suffix)
	_stage(pair._embrace.get_child(0),Portrait.Cast.MOTHER,1,"mother embrace"+suffix)
	_stage(pair._body.get_child(-1),Portrait.Cast.GIRL,2,"girl"+suffix)
	pair.free()


func _interview() -> void:
	for folded: bool in [true,false]:
		var man := Guard.instantiate() as Enemy
		man.kind=Enemy.Kind.OFFICER
		man.passive=true
		if folded:
			var shell := InvestigatorShell.new()
			shell.name="Shell"
			man.get_node("Visual").add_child(shell)
		add_child(man)
		for side in ["ArmL","ArmR"]:
			var part := man.get_node("Visual/"+side) as MeshInstance3D
			if folded:
				_stage(part,Portrait.Cast.EGOR,1,"interview "+side)
			else:
				check(part.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]==null and
						part.material_override.get_shader_parameter(&"hand_color91")!=Maps.COLOR_MAP,
						"patrol leather "+side)
		man.free()


func _arm(part: MeshInstance3D, face: int, label: String) -> void:
	var arrays := part.mesh.surface_get_arrays(0)
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var ink: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tagged := 0
	var ok := _bound(part.material_override,face)
	for i in uv2.size():
		var skin := absf(ink[i].a-.12)<.004
		ok = ok and skin==(uv2[i].y<-.5)
		tagged+=int(skin)
	check(ok and tagged>40, label+" exposed forearm skin")


func _forearms() -> void:
	var father := preload("res://src/rendering/fishing_father.gd").new()
	var courier := preload("res://src/rendering/courier_actor.gd").new()
	add_child(father)
	add_child(courier)
	father.build(1)
	courier.build(1)
	for i in 2:
		_arm(father._upper[i].get_child(0),Portrait.Cast.FATHER,"father elbow "+str(i))
		_arm(father._lower[i].get_child(0),Portrait.Cast.FATHER,"father wrist "+str(i))
		_arm(courier._arms[i].get_child(0),Portrait.Cast.YOUTH,"courier wrist "+str(i))
	father.free()
	courier.free()


func _live() -> void:
	var actor := Neighbor.new()
	add_child(actor)
	actor.set_meta("costume",["","Лиза"])
	actor.build("neighbour",1)
	check(_bound(actor._actor.fabric,Portrait.Cast.LIZA),"named identity and tint")
	actor.free()
	for code: String in [Family.Cloth,Road.CLOTH,Road.CLOTH.replace("vec3(m)","vec3(.69,.544,.401)*m")]:
		var cloth := Shader.new()
		cloth.code=code
		var child := Family.Walker.new()
		add_child(child)
		child.fit(Family.Role.CHILD,cloth,0,Family.Pattern.new().make(Family.Role.CHILD,0))
		check(_bound(child.fabric,Portrait.Cast.GIRL) and code.contains("silver_hand91("),"silver material and shader")
		child.free()
	_skinned(Road.Tailor.new().slice(),"bread stays unmarked",0)


func _run() -> void:
	guard.begin("StreetHands91")
	_forearms()
	for quality in [0,1]:
		_rigged(quality)
		_refuge(quality)
	_interview()
	_live()
	await get_tree().process_frame
	guard.end("StreetHands91")
	guard.finish(passes,failures)
