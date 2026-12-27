extends Node
## Check the live meshes, including subclasses reusing a parent's sleeves.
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


func _stitched(actor: Node3D) -> int:
	var total := 0
	for item: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if not item.mesh is ArrayMesh or item.mesh.get_surface_count()==0:
			continue
		var mat := item.get_active_material(0)
		if mat is ShaderMaterial:
			if not mat.shader.code.contains("costume_panel("):
				continue
		elif not (mat is StandardMaterial3D and mat.vertex_color_use_as_albedo):
			continue
		var data := item.mesh.surface_get_arrays(0)
		if data[Mesh.ARRAY_TEX_UV2]==null:
			continue
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		if uv.size()!=points.size() or normals.size()!=points.size():
			return -1
		for i in uv.size():
			if uv[i].y<.5:
				continue
			if not uv[i].is_finite() or not points[i].is_finite() or not normals[i].is_finite():
				return -1
			total += 1
	return total


func _run() -> void:
	var old: int = GameState.graphics_quality()
	var coarse := {}
	for tier in [0,2]:
		GameState.settings["graphics_quality"] = tier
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
			var points := _stitched(actor)
			var label := "%s tier %d, %d sewn vertices" % [role,tier,points]
			check(points>600,label)
			if tier==0:
				coarse[role] = points
			else:
				check(points>=int(coarse[role]),role+" no extra geometry at low quality")
			actor.free()
			await get_tree().process_frame
	GameState.settings["graphics_quality"] = old
	guard.finish(passes,failures)
