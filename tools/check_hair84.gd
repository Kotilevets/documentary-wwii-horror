extends Node
## A lock follows one head. Its chart survives both model quality levels.
const Walkers := preload("res://src/rendering/neighbours77.gd")
const ACTORS := [
	"fishing_father", "before_neighbors", "road_refuge", "dugout_commander",
	"morning_commander", "courier_actor", "courier_boy", "camp_mother",
	"camp_worker", "orchard_friend", "old_friends", "camp_photographer",
	"first_family", "lida_family"
]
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


func _lock_count(mesh: ArrayMesh, skinned: bool) -> int:
	if mesh.get_surface_count()!=1:
		return -1
	var data := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var count := 0
	if uv.size()!=positions.size() or normals.size()!=positions.size():
		return -1
	for i in positions.size():
		if tones[i].a<.881 or tones[i].a>.932:
			continue
		if not positions[i].is_finite() or not uv[i].is_finite() or not normals[i].is_normalized():
			return -1
		if skinned:
			if data[Mesh.ARRAY_BONES][4*i]!=1 or data[Mesh.ARRAY_WEIGHTS][4*i]<.999:
				return -1
		count+=1
	return count


func _staged(actor: Node3D) -> int:
	var total := 0
	for part: MeshInstance3D in actor.find_children("Locks","MeshInstance3D",true,false):
		if not part.get_active_material(0) is ShaderMaterial:
			return -1
		var amount := _lock_count(part.mesh,false)
		if amount<100:
			return -1
		total+=amount
	return total


func _walkers(tier: int) -> void:
	for role in Walkers.STATURE:
		var mesh := Walkers.Tailor.new().sew(role,1,tier)
		var total := _lock_count(mesh,true)
		check(total>100 and total<12000,role+" locks on head, "+str(total)+" vertices")
	var sashka := Walkers.Tailor.new().sew("boy",0,tier,"Сашка")
	var vera := Walkers.Tailor.new().sew("girl",1,tier,"Вера")
	check(_lock_count(sashka,true)>100 and _lock_count(vera,true)>100,"fringe and headscarf")
	for role in Walkers.People.Role.size():
		var mesh := Walkers.People.Pattern.new().make(role,tier)
		check(_lock_count(mesh,true)>100,"street cut "+str(role))


func _run() -> void:
	var old: int = GameState.graphics_quality()
	var coarse := {}
	for tier in [0,2]:
		GameState.settings["graphics_quality"] = tier
		_walkers(tier)
		for role: String in ACTORS:
			guard.begin(role)
			var script := load("res://src/rendering/"+role+".gd") as GDScript
			var actor = script.new()
			if role=="road_refuge":
				var stand := Node3D.new()
				add_child(stand)
				actor.attach(stand)
				actor = stand
			else:
				add_child(actor)
				match role:
					"camp_worker": actor.dress(0)
					"before_neighbors": actor.build()
					"dugout_commander","morning_commander": pass
					_: actor.build(tier)
			var points := _staged(actor)
			var label := "%s tier %d, %d strand vertices" % [role,tier,points]
			check(points>100,label)
			if tier==0:
				coarse[role] = points
			else:
				check(points>=int(coarse[role]),role+" no extra geometry at low quality")
			actor.free()
			await get_tree().process_frame
	GameState.settings["graphics_quality"] = old
	guard.finish(passes,failures)
