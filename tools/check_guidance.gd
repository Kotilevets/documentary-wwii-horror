extends RefCounted
## Probe the actual guide against the live level. No frames elapse while the
## player is away from the start, so no pickup, trigger or checkpoint fires.

static func check(level: LevelBase, verify: Callable) -> void:
	var guide := level.get_node("ActGuide/Hints")
	var boy := level.player
	var origin := boy.global_position
	var pad: bool = guide._pad
	guide._pad = true
	match GameState.act_index(level.scene_file_path):
		0: _village(level, guide, verify)
		1: _road(level, guide, verify)
		2: _garrison(level, guide, verify)
	boy.global_position = origin
	guide._pad = pad
	guide._process(0.0)


static func _village(level: LevelBase, guide: Node, verify: Callable) -> void:
	var boy := level.player
	var hatch := level.get_node("IzbaA/CellarHatch") as HideSpot
	boy.global_position = hatch.global_position + Vector3.BACK
	guide._village(null)
	verify.call(guide._reticle and guide._detail.contains("точку") and guide._detail.contains("A"),
			"the last step to the hatch teaches aiming with the current controls")
	var door := level.get_node("IzbaDoor") as IzbaDoor
	var was_open := door.is_open
	door.is_open = false
	guide._escape(door.latch)
	verify.call(guide._target == door.latch.global_position and guide._detail.contains("Открыть"),
			"a shut door after the search points at its moving latch")
	door.is_open = true
	guide._escape(null)
	verify.call(guide._pin == "Выход", "an open door no longer prompts the latch")
	door.is_open = was_open
	boy.global_position = (level.get_node("Spawns/Doorway") as Node3D).global_position
	guide._escape(null)
	verify.call(guide._target.x < 0 and guide._target.z < 0, "the first outdoor leg bends away from the road")
	boy.global_position = (level.get_node("Barn") as Node3D).global_position
	guide._escape(null)
	verify.call(guide._target == (level.get_node("Barn/Gate") as Node3D).global_position,
			"the barn is left through its gate, not its back wall")


static func _road(level: LevelBase, guide: Node, verify: Callable) -> void:
	var boy := level.player
	boy.global_position = Vector3(4, 0, -49)
	guide._road(null)
	verify.call(guide._target.x < 4.9 and guide._target.z > -40,
			"the road side of the hedge cannot advertise the bandage through the wall")
	boy.global_position = Vector3(3.8, 0, -37.5)
	guide._road(null)
	verify.call(guide._target.x > 9.5 and guide._target.z > -40 and guide._target.z < -35,
			"the turn crosses between the last two rows of stoves")
	boy.global_position = Vector3(10.5, 0, -37.5)
	guide._road(null)
	verify.call(guide._target.x > 9.5 and guide._target.z < -44, "the approach clears the final stove")
	boy.global_position = Vector3(10.5, 0, -45)
	guide._road(null)
	verify.call(guide._pin == "К изгороди" and guide._detail.contains("LB")
			and guide._target.z > -46.0 and guide._target.x < 8.0,
			"no detour through a live wire for a bandage, and the guide teaches crouching")
	var gap := level.get_node("Layout/FieldWire/WireGap") as WireGap
	boy.global_position = gap.side_point(-1)
	guide._road(gap)
	verify.call(guide._detail.contains("Вернуться"), "looking back through the gap is clearly a return")
	boy.global_position = (level.get_node("Spawns/Camp") as Node3D).global_position
	guide._road(null)
	verify.call(guide._detail.contains("прожектора"), "the camp explains why crouching alone fails")


static func _garrison(level: LevelBase, guide: Node, verify: Callable) -> void:
	var boy := level.player
	boy.global_position = (level.get_node("Spawns/Path") as Node3D).global_position
	guide._garrison(null)
	verify.call(guide._pin == "Вход", "a runner without papers returns through the dugout doorway")
	boy.global_position = (level.get_node("Spawns/Garrison") as Node3D).global_position
	var found := level.get("scouted") as Array
	var previous := found.duplicate()
	found.clear()
	guide._pin = ""
	guide._scouting(false)
	verify.call(guide._detail.contains("машины") and guide._detail.contains("бочки")
			and guide._detail.contains("пулемётное") and guide._pin.is_empty(),
			"the briefing returns without announcing a route through the exit")
	found.append("Trucks")
	guide._scouting(false)
	verify.call(not guide._detail.contains("машины") and guide._detail.contains("бочки"),
			"completed observations disappear from the reminder")
	guide._scouting(true)
	verify.call(guide._target.x < 11.0 and absf(guide._target.z + 72) < 1.0,
			"in a restricted yard the guide points through the gap in the fence")
	boy.global_position = (level.get_node("Spawns/Exit") as Node3D).global_position
	guide._scouting(false)
	verify.call(guide._heading.contains("закончится"), "the gate warns before ending an incomplete scouting run")
	found.append("Drums")
	found.append("GunNest")
	guide._scouting(false)
	verify.call(guide._pin == "Выход" and guide._heading.contains("все три"),
			"with all three observations the gate is an unambiguous objective")
	found.assign(previous)
