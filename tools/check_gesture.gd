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
		verify.call(food != null and food.visible and arm._right.wrist.get_bone_count() == 16
				and arm._right.skin.skin.get_bind_count() == 16,
				"the grip carries the authored bread mesh and five articulated digits")
		arm._begin(Gesture.Action.EAT, 0.36, "bread")
		arm._pose(0.25)
		verify.call(food != null and food == arm._carried and arm._props.size() == 1
				and is_equal_approx(food.scale.x, 0.052), "eating reuses the prop at bite size")
		arm._begin(Gesture.Action.OPEN_LATCH, 0.54)
		arm._pose(0.6)
		var opened := arm._right.wrist.rotation_degrees.z
		var hook := arm._right.wrist.get_bone_pose_rotation(2)
		arm._pose(0.9)
		verify.call(hook.angle_to(arm._right.wrist.get_bone_pose_rotation(2)) > 0.6,
				"the hooked index finger straightens as the latch is released")
		arm._begin(Gesture.Action.CLOSE_LATCH, 0.54)
		arm._pose(0.6)
		verify.call(opened - arm._right.wrist.rotation_degrees.z > 50.0 and arm._carried == null,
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
			verify.call(arm._gauze.scale.z > first and arm._left.wrist != arm._right.wrist
					and arm._left.skin.mesh == arm._right.skin.mesh,
					"the cloth advances with the real timer over the left cuff")
		boy.wound.binding = 0.0
		arm._process(0.0)
		verify.call(not arm.visible and not arm.is_processing(), "interrupted binding stops both hands")
		boy.wound.binding = binding
		_wire(level, arm, verify)
	else:
		arm._begin(Gesture.Action.OPEN_LATCH, 0.54)
		arm._pose(0.5)
		var depth := -arm._right.wrist.position.z
		verify.call(depth > boy.camera.near and depth < 0.54
				and arm._right.sleeve.position.is_equal_approx(arm._right.wrist.position),
				"the sleeve meets the wrist in front of the lens")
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
	arm._notification(Node.NOTIFICATION_PAUSED)
	verify.call(not arm.visible and arm.is_processing(), "the pause menu hides a live gesture")
	arm._notification(Node.NOTIFICATION_UNPAUSED)
	verify.call(arm.visible, "returning from pause restores only the active gesture")
	GameState.settings["reduce_motion"] = true
	arm._refresh()
	arm._begin(Gesture.Action.CLOSE_LATCH, 0.54)
	verify.call(not arm.visible and not arm.is_processing(), "reduced motion stops the active gesture and suppresses the next")
	arm._stop()
	GameState.settings["reduce_motion"] = previous
	verify.call(before == boy.camera.transform and ray == boy.interact_ray.transform,
			"cosmetic hands leave the camera and interaction ray unchanged")


static func _wire(level: LevelBase, arm: Gesture, verify: Callable) -> void:
	var gap := level.get_node("Layout/FieldWire/WireGap") as WireGap
	var boy := level.player
	verify.call(gap.interacted.is_connected(arm._under_wire.bind(gap)),
			"the real wire gap announces an accepted crossing")
	# Rehearse the accepted state without starting the movement or cutting him.
	var before := boy.global_transform
	var head := boy.head.transform
	var bleeding := boy.wound.bleeding
	for side in [1.0, -1.0]:
		gap.busy = true
		boy.crawling = true
		boy.head.position.y = WireGap.CRAWL_EYE
		boy.head.rotation.x = deg_to_rad(-33.0)
		boy.global_transform = Transform3D(gap.global_basis * Basis.from_scale(Vector3(side, 1, side)), gap.side_point(side))
		arm._under_wire(boy, gap)
		var planted := arm._right.wrist.global_position
		var passing := arm._left.wrist.global_position
		boy.global_position = gap.side_point(side).lerp(gap.side_point(-side), 1.0 / 12.0)
		arm._process(0.0)
		verify.call(arm.visible and arm._mirror.visible and not arm._gauze.visible
				and arm._right.wrist.global_position.distance_to(planted) < 0.001
				and arm._left.wrist.global_position.y > passing.y + 0.045,
				"one palm stays planted while the other reaches under the wire (side %d)" % side)
		var fingers := arm._left.wrist.get_bone_pose_rotation(8)
		arm._process(1.0)
		verify.call(arm._left.wrist.get_bone_pose_rotation(8).is_equal_approx(fingers),
				"the hands cannot outrun a slower crawl")
		boy.crawling = false
		gap.busy = false
		arm._process(0.0)
		verify.call(not arm.visible and not arm.is_processing() and boy.wound.bleeding == bleeding,
				"ending the crawl leaves neither arm on screen and does not change the wound")
	boy.head.transform = head
	boy.global_transform = before
