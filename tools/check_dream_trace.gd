extends RefCounted
## Run on a disposable, live NightDream. Advance just the memory's clock
## so that checks do not depend on rendering speed or the audio driver.

static func check(dream, verify: Callable) -> void:
	var saved := GameState.memories.duplicate()
	var room := dream.get_node("Layout/Room") as Node3D
	var heard: Array[String] = []
	var points: Array[Vector3] = []
	var listen := func(id: String, sound: AudioStreamPlayer3D) -> void:
		if sound.get_parent() == dream and id in ["step_boot_board", "enemy_pivot"]:
			heard.append(id)
			points.append(sound.global_position)
			sound.stop()
			sound.queue_free()
	Sfx.played.connect(listen)
	GameState.memories.erase(GameState.RETURN_SEEN)
	dream.apply_stage(1)
	dream._advance_return(9.0)
	verify.call(heard.is_empty() and not room.has_node("Leaving"),
			"without the second search the house has no boot tracks or returning footsteps")
	GameState.memories.append(GameState.RETURN_SEEN)
	dream.apply_stage(1)
	dream._advance_return(1.5)
	var leaving := room.get_node_or_null("Leaving") as Node3D
	var returning := room.get_node_or_null("Returning") as Node3D
	verify.call(heard.size() == 3 and points[2].z < points[0].z
			and leaving != null and leaving.visible and returning != null and not returning.visible,
			"the boots and their tracks lead out through the door")
	dream._advance_return(1.25)
	verify.call(heard.size() == 3, "the empty passage stays quiet before the turn")
	dream.apply_stage(2)
	dream._advance_return(0.3)
	verify.call(heard.size() == 4 and heard.back() == "enemy_pivot" and points[3] == points[2],
			"the turn on the heel survives a quick loop through the passage")
	dream._advance_return(2.0)
	dream._advance_return(10.0)
	verify.call(heard.size() == 8 and points[7].z > points[5].z and points[5].z > points[3].z
			and dream.figure == null and dream.hatch == null,
			"boots come back inside once, with no new pursuer or hiding place")
	verify.call(returning != null and returning.visible and leaving != null and not leaving.visible
			and returning.get_child_count() > 0
			and (returning.get_child(-1) as Node3D).position.distance_to(dream.layout.bread.position) < 0.06,
			"a muddy sole takes the bread's place on the table")
	dream.layout.set_tracks(3)
	verify.call(returning != null and not returning.visible and leaving != null and not leaving.visible,
			"the last room clears the tracks for the figure and the hatch")
	dream.layout.set_tracks(2)
	Sfx.played.disconnect(listen)
	GameState.memories.assign(saved)
