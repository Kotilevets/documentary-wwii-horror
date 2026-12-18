extends RefCounted
## Run once per live act. No file writes and no timing assumptions.

static func check(level: LevelBase, verify: Callable) -> void:
	var act := GameState.act_index(level.scene_file_path)
	var field := level.get_node_or_null("FieldScenery") as Node3D
	var label := "Act %d scenery" % (act + 1)
	verify.call(field != null and act >= 0 and act < 3, label + " is attached")
	if field == null or act < 0 or act > 2:
		return
	var details := GameState.flag("scenery")
	var quiet := GameState.flag("reduce_motion")
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	field.call("_apply_settings")
	var expected := [
		["InsideIzba", "IzbaWoodwork", "Neighbour", "BarnTimber"],
		["Hearths", "CampDishes"],
		["Bunks", "VillageStreet"],
	]
	for part in expected[act]:
		var chunk := field.get_node_or_null(str(part)) as MeshInstance3D
		verify.call(chunk != null and chunk.mesh != null and chunk.mesh.get_surface_count() == 1
				and chunk.mesh.get_aabb().has_volume() and chunk.visibility_range_end > 0.0
				and chunk.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				label + " bounded mesh " + str(part))
		if chunk != null and chunk.mesh != null:
			var faces := chunk.mesh.get_faces()
			verify.call(not faces.is_empty() and faces.size() <= 4096 * 3, label + " triangle budget " + str(part))
			if part == "CampDishes":
				verify.call(chunk.position.x + chunk.mesh.get_aabb().end.x < -5.07,
						"dishes and linen stay behind the camp wire")
			_openings(str(part), faces, verify)
	verify.call(field.find_children("*", "CollisionObject3D", true, false).is_empty()
			and field.find_children("*", "NavigationRegion3D", true, false).is_empty(),
			label + " has no new collision or navigation")
	var crowns := field.get("_crowns") as Node3D
	var plume := field.get_node_or_null("ChimneyWisp") as CPUParticles3D
	var sway := GameState.graphics_quality() > 0
	verify.call(_crown_state(crowns, sway), label + " crown wind respects quality")
	if act == 0:
		verify.call(plume != null and plume.visible == sway and plume.amount == 24
				and plume.position.y > 4.65, "a narrow wisp starts above the flue")
	var count := field.get_child_count()
	GameState.settings["reduce_motion"] = true
	field.call("_apply_settings")
	verify.call(field.visible and not field.is_processing() and _crown_state(crowns, false)
			and (plume == null or (not plume.visible and plume.speed_scale == 0.0)),
			label + " keeps the village still in reduced motion")
	GameState.settings["scenery"] = false
	field.call("_apply_settings")
	verify.call(not field.visible and _crown_state(crowns, false), label + " switches off independently of trunks")
	GameState.settings["scenery"] = details
	GameState.settings["reduce_motion"] = quiet
	field.call("_apply_settings")
	verify.call(field.get_child_count() == count and field.visible == details, label + " toggles without duplication")


## Check rendered triangles in each batch's local coordinates. Physics
## rays would miss this artwork even if a plank covered a whole opening.
static func _openings(part: String, faces: PackedVector3Array, verify: Callable) -> void:
	match part:
		"InsideIzba":
			verify.call(_hit(faces, Vector3(-1.33, 1.48, 1.22), Vector3(-1.33, 1.25, 1.22))
					and not _hit(faces, Vector3(-1.7, 1.46, 0.25), Vector3(-1.7, 0.8, 1.2))
					and not _hit(faces, Vector3(-1.1, 1.46, 0.25), Vector3(-1.1, 0.77, 1.15)),
					"lamp hangs above the table and both pickups stay in view")
		"IzbaWoodwork":
			verify.call(_hit(faces, Vector3(0.13, 3.58, -3.2), Vector3(0.13, 3.58, -2.6))
					and not _hit(faces, Vector3(-1.5, 1.5, -3), Vector3(-1.5, 1.5, -2))
					and not _hit(faces, Vector3(1.5, 1.4, -3), Vector3(1.5, 1.4, -2)),
					"loft vent leaves the front window and doorway clear")
		"BarnTimber":
			verify.call(_hit(faces, Vector3(-4, 1.4, 2.03), Vector3(-2, 1.4, 2.03))
					and not _hit(faces, Vector3(-4, 1.4, 0), Vector3(-2, 1.4, 0)),
					"open barn gates lie against the walls")
		"Hearths":
			verify.call(_hit(faces, Vector3(-7.1, 1.04, 4.4), Vector3(-7.56, 1.04, 4.4))
					and not _hit(faces, Vector3(-7.1, 0.58, 4.4), Vector3(-7.78, 0.49, 4.4)),
					"oven arch frames the bread without closing the opening")
			verify.call(_hit(faces, Vector3(7.5, 1.487, 4.49), Vector3(8.15, 1.487, 4.49))
					and not _hit(faces, Vector3(7.5, 1.42, 4.49), Vector3(8.15, 1.42, 4.49)),
					"kettle has an open handle above its lid")
		"CampDishes":
			verify.call(_hit(faces, Vector3(0.35, 0.35, 0.71), Vector3(0.17, 0.35, 0.71))
					and _hit(faces, Vector3(0.35, 0.74, 0.28), Vector3(0.0, 0.74, 0.28)),
					"linen hangs below the empty bowls")
		"VillageStreet":
			verify.call(_hit(faces, Vector3(-8.1, 7, -25), Vector3(-8.1, 5.2, -25))
					and _hit(faces, Vector3(-5, 3.7, -25), Vector3(-6, 3.7, -25))
					and not _hit(faces, Vector3(0, 1.4, 24), Vector3(0, 1.4, -34)),
					"two-storey command post has a roof and upper windows off the road")


static func _hit(faces: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


static func _crown_state(root: Node3D, moving: bool) -> bool:
	if root == null or root.get_child_count() == 0:
		return false
	for child in root.get_children():
		var stand := child as MultiMeshInstance3D
		if stand == null or (stand.material_override is ShaderMaterial) != moving:
			return false
	return true
