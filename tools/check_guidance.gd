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
	var lid := boy.camera.global_position.direction_to(hatch.global_position)
	verify.call((-boy.camera.global_basis.z).angle_to(lid) < deg_to_rad(GameState.FOV_MIN * 0.5),
			"the hatch opens in view even with the narrowest field of view")
	verify.call(guide._can_offer_pickup(), "the table is available during the quiet evening")
	level.again = true
	verify.call(not guide._can_offer_pickup(), "a retry prioritizes the hatch over the table")
	level.again = false
	boy.global_position = hatch.global_position + Vector3.BACK
	guide._village(null)
	verify.call(guide._reticle and guide._detail.contains("точку") and guide._detail.contains("A"),
			"the last step to the hatch teaches aiming with the current controls")
	var door := level.get_node("IzbaDoor") as IzbaDoor
	var was_open := door.is_open
	door.is_open = false
	guide._village(door.latch)
	verify.call(guide._heading.contains("Не открывайте") and guide._pin == "Люк",
			"aiming at the latch before the search points back to the hatch")
	guide._escape(door.latch)
	verify.call(guide._target == door.latch.global_position and guide._detail.contains("Открыть"),
			"a shut door after the search points at its moving latch")
	door.is_open = true
	guide._escape(null)
	verify.call(guide._pin == "Выход", "an open door no longer prompts the latch")
	boy.global_position = hatch.global_position + Vector3.FORWARD
	guide._escape(null)
	verify.call(guide._target.x < door.global_position.x and guide._target.z > door.global_position.z + door.leaf_length,
			"from behind the leaf, step away from the wall before turning")
	boy.global_position = hatch.global_position
	guide._escape(null)
	verify.call(guide._target.x > door.global_position.x and guide._target.z > door.global_position.z + door.leaf_length,
			"from the hatch the route clears the tip of the leaf")
	boy.global_position = guide._target
	guide._escape(null)
	verify.call(guide._target.z < door.global_position.z and guide._target.x > door.global_position.x,
			"the marker turns through the doorway once aligned")
	door.is_open = was_open
	boy.global_position = (level.get_node("Spawns/Doorway") as Node3D).global_position
	guide._escape(null)
	verify.call(guide._target.x < 0 and guide._target.z < 0, "the first outdoor leg bends away from the road")
	boy.global_position = (level.get_node("Barn") as Node3D).global_position
	guide._escape(null)
	verify.call(guide._target == (level.get_node("Barn/Gate") as Node3D).global_position,
			"the barn is left through its gate, not its back wall")
	_search(level, guide, verify, hatch)


static func _search(level: LevelBase, guide: Node, verify: Callable, hatch: HideSpot) -> void:
	var story := level.get_node("Invasion") as InvasionSequence
	var boy := level.player
	var start := story.soldier.global_position
	var dog_start := story.dog.global_position
	var beat := story.beat
	var toggle := GameState.flag("crouch_toggle")
	var latched := boy._crouch_latched
	var phase := PanicSystem.beat_phase
	boy.global_position = hatch.global_position
	boy.is_hidden = true
	guide._process(0.0)
	verify.call(guide._detail.contains("Start"), "a player already in hiding can find practice on the pad")
	story.beat = InvasionSequence.Beat.LINGER
	story.soldier.global_position = story.leave_point.global_position
	guide._process(0.0)
	verify.call(not guide._rhythm and guide._heading.contains("не выходите") and guide._detail.contains("RT"),
			"the soldier behind the corner allows a breath, not an exit")
	story.dog.global_position = story.dog_wait.global_position
	guide._process(0.0)
	verify.call(guide._rhythm and not guide._warning.is_empty(), "a closer dog still makes holding necessary")
	story.beat = InvasionSequence.Beat.RETURN
	PanicSystem.beat_phase = 0.7
	guide._breath_result("exhale", 0.45)
	PanicSystem.beat_phase = 0.3
	guide._process(0.0)
	verify.call(guide._warning.contains("Повторный") and guide._detail.contains("Рано"),
			"the return and early release stay visible after the next beat")
	guide._breath_result("exhale", 0.45)
	guide._process(0.0)
	verify.call(guide._detail.contains("Поздно") and guide._detail.contains("RT"),
			"a late release still tells the player what to hold")
	story.soldier.global_position = start
	story.dog.global_position = dog_start
	story.beat = InvasionSequence.Beat.ESCAPE
	GameState.settings["crouch_toggle"] = true
	boy._crouch_latched = false
	guide._process(0.0)
	verify.call(guide._detail.contains("Нажмите LB") and guide._detail.contains("затем нажмите A")
			and guide._warning.is_empty(), "crouch before lifting the lid")
	boy._crouch_latched = true
	guide._process(0.0)
	verify.call(not guide._detail.contains("LB") and guide._detail.contains("выйти"),
			"the guide never toggles a crouched player back up")
	boy._crouch_latched = latched
	GameState.settings["crouch_toggle"] = toggle
	boy.is_hidden = false
	PanicSystem.beat_phase = phase
	story.beat = beat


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
