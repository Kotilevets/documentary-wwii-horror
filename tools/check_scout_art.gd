extends RefCounted
## Run on a live Act III, without moving the player or starting an observation.

const Art := preload("res://tools/check_field_art.gd")


static func check(level: LevelBase, verify: Callable) -> void:
	var field := level.get_node_or_null("FieldScenery") as Node3D
	verify.call(field != null, "scouting details use the field scenery switch")
	if field == null:
		return
	var enabled := GameState.flag("scenery")
	GameState.settings["scenery"] = true
	field.call("_apply_settings")
	var props := field.get_node_or_null("ScoutProps") as Node3D
	verify.call(props != null and props.get_child_count() == 4 and props.is_visible_in_tree()
			and props.find_children("*", "CollisionObject3D", true, false).is_empty()
			and props.find_children("*", "NavigationRegion3D", true, false).is_empty()
			and props.find_children("*", "Light3D", true, false).is_empty(),
			"four decorative meshes add no cover, paths or light")
	if props != null:
		for part in ["Truck", "FarTruck", "Drums", "GunNest"]:
			var piece := props.get_node_or_null(str(part)) as MeshInstance3D
			var target := "Trucks" if part in ["Truck", "FarTruck"] else str(part)
			var mark := level.get_node("Scout/" + target) as GazeTarget
			verify.call(piece != null and piece.mesh != null and piece.mesh.get_surface_count() == 1
					and piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					and piece.visibility_range_end - piece.visibility_range_end_margin
					> mark.max_distance + piece.global_position.distance_to(mark.global_position),
					"one surface in sight over the scouting range of " + str(part))
			if piece == null or piece.mesh == null:
				continue
			var faces := piece.mesh.get_faces()
			verify.call(not faces.is_empty() and faces.size() <= 4096 * 3, "triangle budget " + str(part))
			match part:
				"Truck", "FarTruck":
					verify.call(Art._hit(faces, Vector3(0.27, 2.12, -2.4), Vector3(0.27, 2.12, -1.91))
							and Art._hit(faces, Vector3(0.14, 3.0, 0.53), Vector3(0.14, 2.53, 0.53)),
							"windscreen and rounded canopy rise above " + str(part))
				"Drums":
					verify.call(Art._hit(faces, Vector3(0.12, 0.27, 0.37), Vector3(0.12, 0.27, 0.18))
							and Art._hit(faces, Vector3(-0.49, 1.31, 0.01), Vector3(0.12, 1.31, 0.01)),
							"rolled hoops and pump distinguish the drums")
				"GunNest":
					verify.call(Art._hit(faces, Vector3(0.2, 0.955, -1.83), Vector3(-0.2, 0.955, -1.83))
							and not Art._hit(faces, Vector3(0, 0.61, 2), Vector3(0, 0.61, 0)),
							"muzzle projects over the wall and the rear stays open")
		GameState.settings["scenery"] = false
		field.call("_apply_settings")
		verify.call(not props.is_visible_in_tree(), "switching off scenery hides the scouting details")
	GameState.settings["scenery"] = enabled
	field.call("_apply_settings")
