extends RefCounted
## Compare the JSON decision order to the live save cleaners. No disk saves.
const State := preload("res://src/core/game_state.gd")
const Mark := preload("res://src/scenes/epilogue/bookmark80.gd")
const BOOKS := ["hamlet","path78","approach79","return80"]


static func _clean(save: Dictionary, book: String) -> Dictionary:
	if book=="return80":
		return Mark.clean(save)
	return State.clean_way(save,book!="hamlet",book=="approach79")


static func _released_fixtures() -> bool:
	var layouts := {"hamlet":"way", "path78":"road", "approach79":"approach", "return80":"return"}
	var records: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/route_saves_v109.json"))
	if not records is Array or records.size() < 10:
		printerr("FAIL missing released save fixtures")
		return false
	for fixture in records:
		var book: String = fixture.book
		var key: String = layouts[book]
		var legacy: Dictionary = fixture.state
		var expected := _clean(legacy, book)
		var stamped := State.route_for_disk(legacy, key)
		if expected.is_empty() or stamped.get(State.ROUTE_LAYOUT_FIELD) != State.ROUTE_LAYOUTS[key] or _clean(stamped, book) != expected:
			printerr("FAIL backward-compatible layout stamp: ", fixture.name)
			return false
		if legacy.has(State.ROUTE_LAYOUT_FIELD):
			printerr("FAIL stamping mutated an existing in-memory save")
			return false
		stamped[State.ROUTE_LAYOUT_FIELD] = "unknown-future-layout"
		if not _clean(stamped, book).is_empty():
			printerr("FAIL accepted unknown layout: ", fixture.name)
			return false
		var profile := {}
		profile[key] = stamped
		if key != "return" and State.incompatible_routes(profile) != [key]:
			printerr("FAIL unknown layout did not trigger profile write guard")
			return false
	print("RELEASED SAVE FIXTURES ", records.size(), " legacy/current/future")
	return true


static func _motion_contract() -> bool:
	var route_controller := preload("res://src/scenes/long_way/chapter.gd")
	if route_controller.conversation_fov(75., 4., 91., true) != 75. or route_controller.conversation_fov(75., 4., 91., false) >= 75.:
		printerr("FAIL reduced-motion conversation lens")
		return false
	print("REDUCED MOTION dialogue lens verified")
	return true


static func check() -> bool:
	if not _released_fixtures() or not _motion_contract():
		return false
	for book in BOOKS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/"+book+".json"))
		var width: int = data.episodes.size()
		var visits := 0
		# Two opposite routes. Also exercise the three partial prologue
		# prefixes accepted by clean_way when entering Act I directly.
		for run in (5 if book=="hamlet" else 2):
			var save := Mark.fresh(93) if book=="return80" else {
				"leg":0,"step":0,"seed":93,"choices":"-".repeat(width),"scraps":"-".repeat(width)}
			if book=="approach79":
				save.merge({"seen":"-------","recall":"---"})
			var start := 3 if run>=2 else 0
			if run>=2:
				save.choices = "1".repeat(run-2).rpad(width,"-")
			for n in range(start,width):
				var steps: Array = data.episodes[n].steps
				save.leg = n
				for i in steps.size():
					save.step = i
					var checked := _clean(save,book)
					if checked.is_empty() or checked.choices!=save.choices:
						printerr("FAIL rejected save ",book," ",n,"/",i," ",save.choices)
						return false
					visits += 1
					var step: Dictionary = steps[i]
					if step.has("condition") and save.choices[int(step.condition)]=="1":
						step = step.other
					if step.has("options"):
						var slot := int(step.get("choice",n))
						save.choices[slot] = str(run%2)
						if book=="hamlet" and n==5 and step.game=="tracks" and _clean(save,book).is_empty():
							printerr("FAIL cancelled tracks answer")
							return false
				save.done = true
				if not _clean(save,book).get("done",false):
					printerr("FAIL broken end of episode ",book," ",n)
					return false
				save.done = false
				save.step = steps.size()
				if not _clean(save,book).is_empty():
					printerr("FAIL nonexistent step accepted ",book," ",n)
					return false
		print("SAVES ",book," | positions ",visits)
	return true
