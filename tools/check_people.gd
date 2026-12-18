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
