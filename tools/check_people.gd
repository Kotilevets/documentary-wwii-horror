extends RefCounted
## Inspect the real wardrobe, independent of whether the patrol skin is up.

static func check(level: LevelBase, verify: Callable) -> void:
	if GameState.act_index(level.scene_file_path) != 2:
		return
	var actor := level.get_node("OfficeScene/Investigator/Visual") as Node3D
	var helmet := actor.get_node("Helmet") as MeshInstance3D
	var coat := actor.get_node("Coat") as MeshInstance3D
	var shell := actor.get_node("Shell") as InvestigatorShell
	verify.call(helmet.mesh is ArrayMesh and helmet.mesh.get_surface_count() == 1
			and is_equal_approx(helmet.position.y + helmet.mesh.get_aabb().end.y,
			PhantomFigure.HELMET_TOP), "helmet preserves the peripheral sight probe")
	var brim := INF
	var nape := INF
	var points: PackedVector3Array = helmet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in points:
		if point.z < -0.14:
			brim = minf(brim, point.y)
		if point.z > 0.14:
			nape = minf(nape, point.y)
	verify.call(is_finite(brim) and is_finite(nape) and brim > nape + 0.06,
			"rolled helmet skirt clears the eyes and protects the nape")
	var cloth := coat.mesh.surface_get_arrays(0)
	var tints: PackedColorArray = cloth[Mesh.ARRAY_COLOR]
	var light := false
	var dark := false
	for tint in tints:
		light = light or tint.r > tint.g + 0.25
		dark = dark or tint.g > tint.r + 0.25
	verify.call(coat.mesh.get_surface_count() == 1 and light and dark,
			"folded lapels and recessed seams share one coat surface")
	var glasses := shell.get_node_or_null("Spectacles") as MeshInstance3D
	verify.call(glasses != null and glasses.mesh.get_surface_count() == 1
			and glasses.mesh.get_aabb().size.z > 0.12 and not shell.plates().has(glasses),
			"wire rims and temple arms stay on the face when the shell falls")
	var chips := shell.plates().filter(func(piece: MeshInstance3D) -> bool:
		return piece.mesh is ArrayMesh and piece.position.y >= 1.5)
	verify.call(chips.size() == 12 and chips[0].mesh == chips[1].mesh
			and chips[0].mesh.get_aabb().size.x < chips[3].mesh.get_aabb().size.x,
			"twelve independent mask chips share a profile per row and taper at the chin")
	_face(actor, level.get_node("YardGuard/Visual"), verify)
	var left := actor.get_node("ArmL") as MeshInstance3D
	var right := actor.get_node("ArmR") as MeshInstance3D
	var band := actor.get_node("Armband") as MeshInstance3D
	var folded_l := left.transform * left.mesh.get_aabb()
	var folded_r := right.transform * right.mesh.get_aabb()
	verify.call(folded_l.end.x > 0.03 and folded_r.position.x < -0.03
			and folded_l.position.z < -0.26 and folded_r.position.z < -0.24
			and band.position.is_equal_approx(left.transform * (Vector3.UP * 0.16)),
			"the investigator folds his hands in front of the belt and keeps the band on his sleeve")
	var pose := actor.get_node_or_null("InterviewPose")
	verify.call(pose != null and not pose.is_processing() and not shell.is_shattered,
			"no independent head motion under the plaster")


static func _face(actor: Node3D, guard: Node3D, verify: Callable) -> void:
	var head := actor.get_node("Head") as MeshInstance3D
	var other := guard.get_node("Head") as MeshInstance3D
	var data := head.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var eyes := Vector2i.ZERO
	var lips := false
	for i in points.size():
		var p := points[i]
		if p.z > -0.075 or tones[i].g < 0.82:
			continue
		if absf(absf(p.x) - 0.042) < 0.009 and absf(p.y - 0.027) < 0.005:
			eyes[int(p.x > 0.0)] += 1
		if absf(p.x) < 0.022 and absf(p.y + 0.042) < 0.003:
			lips = true
	var wardrobe := preload("res://src/rendering/figure_mesh.gd")
	verify.call(head.mesh != other.mesh and head.mesh == wardrobe._shared["Head4"]
			and other.mesh == wardrobe._shared["Head0"], "the investigator and patrol use distinct cached faces")
	verify.call(head.mesh.get_surface_count() == 1 and eyes.x > 0 and eyes.y > 0 and lips,
			"the gaze and closed lips share one surface under the wire rims")
	var tip := head.mesh.get_aabb().position.z
	verify.call(tip > -0.13 and tip < -0.12, "modelled nose clears the flat police mask")
