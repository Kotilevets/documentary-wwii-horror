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
		["Hearths"],
		["Bunks", "VillageStreet"],
	]
	for part in expected[act]:
		var chunk := field.get_node_or_null(str(part)) as MeshInstance3D
		verify.call(chunk != null and chunk.mesh != null and chunk.mesh.get_surface_count() == 1
				and chunk.mesh.get_aabb().has_volume() and chunk.visibility_range_end > 0.0
				and chunk.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				label + " bounded mesh " + str(part))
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


static func _crown_state(root: Node3D, moving: bool) -> bool:
	if root == null or root.get_child_count() == 0:
		return false
	for child in root.get_children():
		var stand := child as MultiMeshInstance3D
		if stand == null or (stand.material_override is ShaderMaterial) != moving:
			return false
	return true
