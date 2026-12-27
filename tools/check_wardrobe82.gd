extends Node
## Both cuts of the same campaign have to agree on Vera and Sashka.
const Actor := preload("res://src/rendering/neighbours77.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func _valid_skin(mesh: ArrayMesh) -> bool:
	if mesh.get_surface_count()!=1:
		return false
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if points.size()*4!=bones.size() or bones.size()!=weights.size():
		return false
	var eyes := 0
	for i in points.size():
		if not points[i].is_finite() or not normals[i].is_finite():
			return false
		var sum := 0.
		for j in 4:
			var at := 4*i+j
			if bones[at]<0 or bones[at]>=13:
				return false
			sum += weights[at]
		if absf(sum-1.)>.0001:
			return false
		if tones[i].a<.65 and tones[i].g>.64:
			eyes += 1
			if bones[4*i]!=1:
				return false
	return eyes>10


func _run() -> void:
	guard.begin("Wardrobe")
	var models := {}
	for book in ["hamlet","path78","approach79","return80"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/"+book+".json"))
		for role in data.cast:
			var id := 1 if role in ["visitor","little"] else 0
			var actual: String = {"little":"girl","visitor":"mother"}.get(role,role)
			var p := Actor.new()
			add_child(p)
			var label: String = data.cast[role]
			var period: String = data.episodes[-1].period
			p.set_meta("costume",[period,label])
			p.build(actual,id)
			var mesh: ArrayMesh = p._actor.piece.mesh
			if models.has(label):
				check(models[label]==mesh,label+" retains the same clothes")
			else:
				check(_valid_skin(mesh),label+" has one animated surface")
			models[label] = mesh
			p.position.z += .1
			p.pose(.035,.76,.44,.2,Vector3(0,1.33,-2.))
			check(p._actor.get_bone_count()==13 and p._actor.get_bone_pose(1).is_finite(),"head turns with the body")
			if book=="hamlet":
				p.set_meta("costume",["Июнь 1941 года · до войны",label])
				p.build(actual,id)
				check(mesh!=p._actor.piece.mesh and _valid_skin(p._actor.piece.mesh),label+" changes into the summer cut")
			p.free()
	check(models["Нюра"]!=models["Вера"] and models["Нюра"]!=models["Дуня"],"distinct children")
	var caretaker := Actor.new()
	add_child(caretaker)
	caretaker.set_meta("costume",["Октябрь 1942 года","Сторожиха"])
	caretaker.build("teacher",2)
	check(not caretaker._has_book and _valid_skin(caretaker._actor.piece.mesh) and caretaker._actor.piece.mesh!=models["Лиза"],"railway caretaker without a schoolbook")
	caretaker.free()
	check(_valid_skin(Actor.Tailor.new().sew("guard",0,0)),"low quality guard")
	check(_valid_skin(Actor.Tailor.new().sew("mother",0,0)),"low quality headscarf")
	guard.end("Wardrobe")
	guard.finish(passes,failures)
