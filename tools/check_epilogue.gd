extends RefCounted
## Pure checks on the live transition card and all current archive routes.
## Do not instantiate the epilogue here: its _ready marks the game finished.

const Epilogue := preload("res://src/scenes/epilogue/epilogue.gd")
const DOCUMENTS := ["act1_kommandantur_order", "act1_registration_notice", "act2_arbeitsamt_summons"]


static func check(level: LevelBase, verify: Callable) -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Epilogue.DATA_PATH))
	var act := GameState.act_index(level.scene_file_path)
	var bridge := str(source.get("transitions", {}).get(level.next_level, ""))
	var card := level._end_card_text()
	verify.call(not bridge.is_empty() and card.begins_with(level.ending_title + "\n" + bridge),
			"act %d previews its actual next scene" % (act + 1))
	var font := level.caption.get_theme_font("font")
	var pixels := level.caption.get_theme_font_size("font_size")
	verify.call(font.get_string_size(bridge, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x <= 800.0,
			"act %d bridge fits a single line" % (act + 1))
	if act == 1:
		var before_replay := GameState.archive.duplicate()
		GameState.archive.assign(["act2_arbeitsamt_summons"])
		var replay := level._end_card_text()
		verify.call(replay.contains("В этот раз найдено 0 из 1") and replay.ends_with("1 из 1"),
				"an empty satchel on replay cannot erase a previous discovery on the end card")
		GameState.archive.assign(before_replay)
	if act != 0:
		return
	var before := source.duplicate(true)
	var available := GameState.collectible_documents()
	var endings := {}
	var coherent := true
	var order_independent := true
	for mask in 8:
		var archive: Array[String] = []
		for i in DOCUMENTS.size():
			if (mask & (1 << i)) != 0:
				archive.append(DOCUMENTS[i])
		var ids := Epilogue.known_finds(archive, available)
		var pages := Epilogue.story_lines(source, 0, ids.size(), ids)
		endings[pages[1]] = true
		archive.reverse()
		archive.append("ref_chgk")
		archive.append("not_a_document")
		if not ids.is_empty():
			archive.append(ids[0])
		var other := Epilogue.known_finds(archive, available)
		order_independent = order_independent and Epilogue.story_lines(source, 0, other.size(), other) == pages
		var complete := Epilogue.story_lines(source, 3, ids.size(), ids)
		coherent = coherent and pages.size() == 3 and pages.front() != complete.front() \
				and pages.slice(1) == complete.slice(1) and (pages.back() == source.empty_archive) == (mask == 0)
	verify.call(endings.size() == 8, "eight distinct outcomes for the three finds, including none")
	verify.call(coherent, "the scout's return, archive route and empty-archive notice remain independent")
	verify.call(order_independent, "duplicate, unknown and reference ids and discovery order cannot change the ending")
	verify.call(source == before, "the author's lines, variants and dedication were not mutated")
	var old := {"lines": ["one", "two"], "dedication": "three"}
	verify.call(Epilogue.story_lines(old, 3, 1, [DOCUMENTS[0]]) == old.lines, "legacy epilogue data stays playable")
