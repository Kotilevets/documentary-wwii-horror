extends Node

const CROWNS := preload("res://src/rendering/forest_crowns.gd")
const TOTALS := [8, 170, 124]
var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS  " if ok else "FAIL  ", label)


func _ready() -> void:
	for i in GameState.ACTS.size():
		var packed := load(GameState.ACTS[i].scene) as PackedScene
		var level := packed.instantiate() as LevelBase
		level.play_intro = false
		add_child(level)
		var parent := level.get_node("Forest" if i == 0 else "Layout") as Node3D
		var forest := parent.get_node_or_null("ForestCrowns") as Node3D
		check(forest != null, "Act %d has a forest" % (i + 1))
		if forest != null:
			_validate(parent, forest, TOTALS[i])
		level.queue_free()
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(failed)


func _validate(layout: Node3D, crowns: Node3D, expected: int) -> void:
	var stumps := {}
	for item in layout.get_children():
		var trunk := item as CSGCylinder3D
		if trunk != null and trunk.height >= 9.0 and trunk.use_collision:
			stumps[trunk.position - Vector3.UP * trunk.height * 0.5] = trunk.height
	check(stumps.size() == expected, "%d unchanged trunk colliders" % expected)
	# The dummy renderer returns identity for all transform reads. Check its
	# input and each instance count, plus the actual GPU copy if available.
	var groups := CROWNS.placements(layout)
	var anchored := true
	var varied := true
	var total := 0
	var above_eyes := true
	var simple := true
	for item in crowns.get_children():
		var stand := item as MultiMeshInstance3D
		if stand == null:
			simple = false
			continue
		var mm := stand.multimesh
		simple = simple and stand.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
				and stand.get_child_count() == 0 and mm.mesh.get_surface_count() == 1
		var box := mm.mesh.get_aabb()
		varied = varied and box.size.x > 2.0 and box.size.z > 2.0
		var poses: Array = groups[str(stand.name).trim_prefix("Crown").to_int()]
		if poses.size() != mm.instance_count:
			anchored = false
			continue
		for j in mm.instance_count:
			total += 1
			var pose: Transform3D = poses[j]
			if DisplayServer.get_name() != "headless":
				anchored = anchored and mm.get_instance_transform(j).is_equal_approx(pose)
			above_eyes = above_eyes and (pose * box.position).y > 2.2
			anchored = anchored and stumps.has(pose.origin) and (pose * box.end).y > stumps[pose.origin]
			stumps.erase(pose.origin)
	check(anchored and total == expected and stumps.is_empty(), "one crown over each trunk")
	check(above_eyes, "branches stay above eye level")
	check(varied and crowns.get_child_count() in [2, 3, 4], "varied silhouettes, up to four batches")
	check(simple, "visual meshes only, no shadows or collision children")
	CROWNS.attach(layout)
	check(layout.get_node("ForestCrowns") == crowns, "repeated setup keeps the original crowns")
