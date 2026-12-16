extends RefCounted
## Run once per newly opened act, with the player idle. No live input, scene
## change, inventory spending, sounds or writes to the user profile.

const Gesture := preload("res://src/player/reach_gesture.gd")


static func check(level: LevelBase, verify: Callable) -> void:
	var boy := level.player
	var arm := boy.camera.get_node_or_null("ReachGesture") as Gesture
	verify.call(arm != null and not arm.visible, "idle gesture stays out of view")
	if arm == null or arm.visible:
		return
	var before := boy.camera.transform
	var ray := boy.interact_ray.transform
	var previous := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	var act := GameState.act_index(level.scene_file_path)
	if act == 0:
		arm._begin(Gesture.Action.PICKUP, 0.1, "bread")
		verify.call(not arm.visible, "a surface inside the near reach suppresses the hand")
		arm._begin(Gesture.Action.PICKUP, 0.54, "bread")
		arm._pose(0.45)
		var food := arm._carried
		verify.call(food != null and food.visible and arm._joints.size() == 15,
				"the grip carries the authored bread mesh and five articulated digits")
		arm._begin(Gesture.Action.EAT, 0.36, "bread")
		arm._pose(0.25)
		verify.call(food != null and food == arm._carried and arm._props.size() == 1
				and is_equal_approx(food.scale.x, 0.052), "eating reuses the prop at bite size")
		arm._begin(Gesture.Action.OPEN_LATCH, 0.54)
		arm._pose(0.6)
		var opened := arm._wrist.rotation_degrees.z
		arm._begin(Gesture.Action.CLOSE_LATCH, 0.54)
		arm._pose(0.6)
		verify.call(opened - arm._wrist.rotation_degrees.z > 50.0 and arm._carried == null,
				"closing and opening the latch turn the wrist in opposite directions")
	elif act == 1:
		arm._begin(Gesture.Action.PICKUP, 0.54, "bandage")
		arm._pose(0.45)
		verify.call(arm._carried != null and arm._carried.visible, "bandage appears in hand")
		var binding := boy.wound.binding
		boy.wound.binding = Wound.BIND_TIME * 0.6
		boy.binding_started.emit()
		arm._process(0.0)
		var pair := arm._mirror != null and arm._mirror.visible and arm._gauze.visible
		verify.call(pair, "two arms and a strip of cloth appear together")
		if pair:
			var first := arm._gauze.scale.z
			boy.wound.binding = Wound.BIND_TIME * 0.25
			arm._process(0.0)
			verify.call(arm._gauze.scale.z > first and arm._left_wrist.get_child_count() == 5,
					"the cloth advances with the real timer over the left cuff")
		boy.wound.binding = 0.0
		arm._process(0.0)
		verify.call(not arm.visible and not arm.is_processing(), "interrupted binding stops both hands")
		boy.wound.binding = binding
	else:
		arm._begin(Gesture.Action.OPEN_LATCH, 0.54)
		arm._pose(0.5)
		var depth := -arm._wrist.position.z
		verify.call(depth > boy.camera.near and depth < 0.54
				and arm._sleeve.position.is_equal_approx(arm._wrist.position), "the sleeve meets the wrist in front of the lens")
		arm._process(Gesture.SECONDS)
		verify.call(not arm.visible and not arm.is_processing(), "gesture is dormant between actions")
	var safe := true
	for node in arm.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		safe = safe and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
				and part.gi_mode == GeometryInstance3D.GI_MODE_DISABLED and part.mesh != null
	verify.call(safe and arm.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"the rig has no shadow casters, indirect light or physics bodies")
	arm._begin(Gesture.Action.OPEN_LATCH, 0.54)
	GameState.settings["reduce_motion"] = true
	arm._refresh()
	arm._begin(Gesture.Action.CLOSE_LATCH, 0.54)
	verify.call(not arm.visible and not arm.is_processing(), "reduced motion stops the active gesture and suppresses the next")
	arm._stop()
	GameState.settings["reduce_motion"] = previous
	verify.call(before == boy.camera.transform and ray == boy.interact_ray.transform,
			"cosmetic hands leave the camera and interaction ray unchanged")
