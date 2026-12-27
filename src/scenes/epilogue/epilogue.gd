extends Control
## October 1942 ends at the report table. The campaign then continues
## to autumn 1943. All reenactments read the sealed run, not the museum.
const Homecoming := preload("res://src/scenes/epilogue/homecoming.gd")
var _home: Homecoming
var _home_button: Button
var _again: Button
var _visited := false
var _reported := false
var _then_letter := false

const DATA_PATH := "res://assets/data/epilogue.json"
const Report := preload("res://src/scenes/epilogue/report.gd")

const Ferry := preload("res://src/scenes/epilogue/ferry.gd")
const Fishing := preload("res://src/scenes/epilogue/fishing.gd")
const Camp := preload("res://src/scenes/epilogue/seeds.gd")
const Lida := preload("res://src/scenes/epilogue/lida.gd")
const First := preload("res://src/scenes/epilogue/first.gd")
const Visit := preload("res://src/scenes/epilogue/return_visit.gd")
const Tape := preload("res://src/scenes/epilogue/tape.gd")
const Keepsake := preload("res://src/scenes/epilogue/keepsake.gd")
const Behind := preload("res://src/scenes/epilogue/behind.gd")
const Photograph := preload("res://src/scenes/epilogue/photograph.gd")
const Apples := preload("res://src/scenes/epilogue/apples.gd")
const Years := preload("res://src/scenes/epilogue/years.gd")
const CAMP_COPY := "res://assets/data/camp.json"
const Courier := preload("res://src/scenes/epilogue/courier.gd")
const COURIER_COPY := "res://assets/data/courier.json"
const Morning := preload("res://src/scenes/epilogue/morning.gd")
const MORNING_COPY := "res://assets/data/morning.json"
const SUMMER_COPY := "res://assets/data/fishing.json"
const FERRY_COPY := "res://assets/data/ferry.json"

signal reading_closed

## Set before entering the tree only when opened as a reader in the menu.
var replay_facts: Dictionary = {}

@export var line_time: float = 5.0
## Tests point this elsewhere.
var data_path := DATA_PATH

var lines: Array = []
var data: Dictionary = {}
var _line: Label
var _summary: VBoxContainer
var _to_menu: Button
var _ended := false
var _story: Tween
var _fiction_note: Label
var _reader: ArchiveUI
var _to_archive: Button
var _reread: Button
var _advance: Button
var _page := -1
var _pages: Array = []
var _finds: Array[String] = []
var _available := 0
var _observations: Array = []
var _table: Report
var _table_button: Button
var _dream: Ferry
var _ferry_button: Button
var _fishing: Fishing
var _camp: Camp
var _camp_button: Button
var _porridge_button: Button
var _seeds_button: Button
var _farewell_button: Button
var _rain_button: Button
var _last_plot := 0
var _letter_button: Button
var _reply_button: Button
var _years_button: Button
var _years: Years
var _apples_button: Button
var _apples: Apples
var _photo_button: Button
var _photo: Photograph
var _lida: Lida
var _lida_button: Button
var _first: First
var _first_button: Button
var _visit: Visit
var _visit_button: Button
var _tape: Tape
var _tape_button: Button
var _keepsake: Keepsake
var _keepsake_button: Button
var _behind: Behind
var _behind_button: Button
var _last_postscript := -1
var _reading_controls: Control
var _camp_text: Dictionary = {}
var _courier: Courier
var _courier_button: Button
var _courier_text: Dictionary = {}
var _morning: Morning
var _morning_button: Button
var _morning_text: Dictionary = {}
var _summer_button: Button
var _summer_text: Dictionary = {}
var _river_text: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var d = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	data = d if typeof(d) == TYPE_DICTIONARY else {}
	_build()
	if not replay_facts.is_empty():
		_observations = replay_facts.scouted.duplicate()
		lines = testimony(data, replay_facts.memories, replay_facts.scouted, replay_facts.album,
				replay_facts.get("interview"))
		_pages = shown_lines()
		_build_advance()
		_next_page()
		return
	GameState.log_scene(self)
	get_tree().paused = false
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The museum persists. A new playthrough must not make him testify to
	# something he never saw, even when the album is complete.
	var available := GameState.collectible_documents()
	_available = available.size()
	_finds = known_finds(GameState.archive, available)
	_observations = GameState.last_scouted.duplicate()
	lines = testimony(data, GameState.memories, GameState.last_scouted, _finds, GameState.last_interview)
	GameState.game_finished(_finds)
	_pages = shown_lines()
	if OS.get_cmdline_user_args().has("--summary"):
		show_summary.call_deferred()
	elif data.has("table"):
		_open_table()
	else:
		_play_story()


func _occupied() -> bool:
	return _home != null or _table != null or _dream != null or _fishing != null or _morning != null or _courier != null or _camp != null or _years != null or _apples != null or _photo != null or _behind != null or _lida != null or _first != null or _keepsake != null or _tape != null or _visit != null


func _page_visible(shown: bool) -> void:
	_advance.visible = shown
	_line.visible = shown
	for button in [_home_button, _table_button, _ferry_button, _summer_button, _morning_button, _courier_button, _camp_button, _porridge_button, _seeds_button, _farewell_button, _rain_button, _letter_button, _reply_button, _years_button, _apples_button, _photo_button, _behind_button, _lida_button, _first_button, _keepsake_button, _tape_button, _visit_button]:
		if button:
			button.visible = shown and _page == 0


func _open_table() -> void:
	if _occupied():
		return
	if _page >= 0:
		_page_visible(false)
	_table = Report.new()
	_table.copy = data.table
	_table.observations = _observations
	if _can_cross():
		_table.dream_label = _river_text.entry
	_table.closed.connect(_table_closed)
	add_child(_table)


func _table_closed() -> void:
	var told := _table.drinking
	var crossing := _table.dream_ready
	var wait_for_news := _table.cup_finished and not crossing and _page<0
	_remove_table()
	if crossing and _can_cross():
		_open_ferry()
	elif wait_for_news and _has_news():
		_open_courier()
	else:
		_resume_reading(told)


func _can_cross() -> bool:
	if not _observations.has("Route") or not _observations.has("Intercept"):
		return false
	if _river_text.is_empty():
		var copy: Variant = JSON.parse_string(FileAccess.get_file_as_string(FERRY_COPY))
		if copy is Dictionary:
			_river_text = copy
	if _summer_text.is_empty():
		var summer: Variant = JSON.parse_string(FileAccess.get_file_as_string(SUMMER_COPY))
		if summer is Dictionary:
			_summer_text = summer
	if _morning_text.is_empty():
		var breakfast: Variant = JSON.parse_string(FileAccess.get_file_as_string(MORNING_COPY))
		if breakfast is Dictionary:
			_morning_text = breakfast
	return _river_text.has("entry")


func _open_ferry() -> void:
	if _occupied() or not _can_cross():
		return
	if _page >= 0:
		_page_visible(false)
	_dream = Ferry.new()
	_dream.words = _river_text
	_dream.closed.connect(_ferry_closed)
	add_child(_dream)


func _ferry_closed() -> void:
	var remember := _dream.remember
	_dream.queue_free()
	_dream = null
	if remember and _summer_text.has("entry"):
		_open_fishing()
	else:
		_resume_reading(true)


func _open_fishing() -> void:
	if _occupied() or not _can_cross() or not _summer_text.has("entry"):
		return
	if _page >= 0:
		_page_visible(false)
	_fishing = Fishing.new()
	_fishing.words = _summer_text
	_fishing.closed.connect(_fishing_closed)
	add_child(_fishing)


func _fishing_closed() -> void:
	var waking := _fishing.waking
	_fishing.queue_free()
	_fishing = null
	if waking and _morning_text.has("entry"):
		_open_morning()
	else:
		_resume_reading(true)


func _open_morning() -> void:
	if _occupied() or not _can_cross() or not _morning_text.has("entry"):
		return
	if _page >= 0:
		_page_visible(false)
	_morning = Morning.new()
	_morning.words = _morning_text
	_morning.closed.connect(_morning_closed)
	add_child(_morning)


func _morning_closed() -> void:
	var heard_knock := _morning.completed
	_morning.queue_free()
	_morning = null
	if heard_knock and _has_news():
		_open_courier()
	else:
		_resume_reading(true)


func _has_news() -> bool:
	if _courier_text.is_empty():
		var copy: Variant = JSON.parse_string(FileAccess.get_file_as_string(COURIER_COPY))
		if copy is Dictionary:
			_courier_text = copy
	return _courier_text.has("entry")


func _open_courier() -> void:
	if _occupied() or not _has_news():
		return
	if _page>=0:
		_page_visible(false)
	_courier = Courier.new()
	_courier.words = _courier_text
	_courier.observations = _observations.duplicate()
	_courier.closed.connect(_courier_closed)
	add_child(_courier)


func _courier_closed() -> void:
	var go_out := _courier.completed
	_courier.queue_free()
	_courier = null
	if go_out and _has_camp():
		_open_camp()
	else:
		_resume_reading(true)


func _has_camp() -> bool:
	if _camp_text.is_empty():
		var copy: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMP_COPY))
		if copy is Dictionary:
			_camp_text = copy
	return _camp_text.has("entry")


func _open_camp(by_stove := false, by_bench := false, send_off := false, night := false) -> void:
	if _occupied() or not _has_camp():
		return
	var visit := Camp.new()
	visit.by_stove = by_stove
	visit.by_bench = by_bench
	visit.send_off = send_off
	if send_off:
		visit.plot = _last_plot
	if night:
		visit.night_plot = _last_plot
	_enter_camp(visit)


func _open_letter(write := false) -> void:
	if _occupied() or not _has_camp():
		return
	var visit := Camp.new()
	visit.letter_plot = _last_plot
	visit.write_reply = write
	visit.postscript = _last_postscript
	_enter_camp(visit)


func _enter_camp(visit: Camp) -> void:
	if _page>=0:
		_page_visible(false)
	_camp = visit
	_camp.words = _camp_text
	_camp.observations = _observations.duplicate()
	_camp.closed.connect(_camp_closed)
	add_child(_camp)


func _camp_closed() -> void:
	# Only this reading remembers the plot, never write into the campaign.
	if _camp.planted:
		_last_plot = _camp.plot
	if _camp.postscript>=0:
		_last_postscript = _camp.postscript
	var more := _camp.next_letter
	var write := _camp.next_reply
	var later := _camp.next_years
	_camp.queue_free()
	_camp = null
	if later:
		if _page<0 and not _visited:
			_open_home(true)
		else:
			_open_years()
	elif more and _page < 0 and not _reported:
		# The letter opens in spring. Finish the boy's October account first.
		_then_letter = true
		_resume_reading(true)
	elif more or write:
		_open_letter(write)
	else:
		_resume_reading(true)


func _open_years() -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_years = Years.new()
	_years.plot = _last_plot
	_years.postscript = _last_postscript
	_years.closed.connect(_years_closed)
	add_child(_years)


func _years_closed() -> void:
	var more := _years.next_apples
	_years.queue_free()
	_years = null
	if more:
		_open_apples()
	else:
		_resume_reading(true)


func _open_apples() -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_apples = Apples.new()
	_apples.plot = _last_plot
	_apples.gift = maxi(0,_last_postscript)
	_apples.closed.connect(_apples_closed)
	add_child(_apples)


func _apples_closed() -> void:
	var more := _apples.next_photo
	_apples.queue_free()
	_apples = null
	if more:
		_open_photo()
	else:
		_resume_reading(true)


func _open_photo(resume_pose := false) -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_photo = Photograph.new()
	_photo.resume_pose = resume_pose
	_photo.plot = _last_plot
	_photo.closed.connect(_photo_closed)
	add_child(_photo)


func _photo_closed() -> void:
	var remember := _photo.next_memory
	_photo.queue_free()
	_photo = null
	if remember:
		_open_behind(true)
	else:
		_resume_reading(true)


func _open_behind(from_photo := false) -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_behind = Behind.new()
	_behind.plot = _last_plot
	_behind.from_photo = from_photo
	_behind.closed.connect(_behind_closed)
	add_child(_behind)


func _behind_closed() -> void:
	var next := _behind.next_lida
	var pose := _behind.resume_pose
	_behind.queue_free()
	_behind = null
	if next:
		_open_lida(pose)
	elif pose:
		_open_photo(true)
	else:
		_resume_reading(true)


func _open_lida(from_photo := false) -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_lida = Lida.new()
	_lida.from_photo = from_photo
	_lida.closed.connect(_lida_closed)
	add_child(_lida)


func _lida_closed() -> void:
	var pose := _lida.resume_pose
	var more := _lida.next_first
	_lida.queue_free()
	_lida = null
	if more:
		_open_first(pose)
	elif pose:
		_open_photo(true)
	else:
		_resume_reading(true)


func _open_first(from_photo := false, sign_after := false) -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_first = First.new()
	_first.from_photo = from_photo
	_first.sign_after = sign_after
	_first.closed.connect(_first_closed)
	add_child(_first)


func _first_closed() -> void:
	var pose := _first.resume_pose
	var sign_it := _first.next_keepsake
	_first.queue_free()
	_first = null
	if sign_it:
		_open_keepsake(pose)
	elif pose:
		_open_photo(true)
	else:
		_resume_reading(true)


func _open_keepsake(from_photo := false) -> void:
	if _occupied() or not _has_camp():
		return
	if not GameState.has_first_print():
		_open_first(from_photo,true)
		return
	if _page>=0:
		_page_visible(false)
	_keepsake = Keepsake.new()
	_keepsake.from_photo = from_photo
	_keepsake.closed.connect(_keepsake_closed)
	add_child(_keepsake)


func _keepsake_closed() -> void:
	var pose := _keepsake.resume_pose
	var record := _keepsake.next_tape
	_keepsake.queue_free()
	_keepsake = null
	if record:
		_open_tape(pose)
	elif pose:
		_open_photo(true)
	else:
		_resume_reading(true)


func _open_tape(from_photo := false, for_visit := false) -> void:
	if _occupied() or not _has_camp():
		return
	if _page>=0:
		_page_visible(false)
	_tape = Tape.new()
	_tape.from_photo = from_photo
	_tape.for_visit = for_visit
	_tape.closed.connect(_tape_closed)
	add_child(_tape)


func _tape_closed() -> void:
	var pose := _tape.resume_pose
	var visit := _tape.next_visit
	_tape.queue_free()
	_tape = null
	if visit:
		_open_visit(pose)
	elif pose:
		_open_photo(true)
	else:
		_resume_reading(true)


func _open_visit(from_photo := false) -> void:
	if _occupied() or not _has_camp():
		return
	if GameState.family_tape().is_empty():
		_open_tape(from_photo,true)
		return
	if _page>=0:
		_page_visible(false)
	_visit = Visit.new()
	_visit.from_photo = from_photo
	_visit.closed.connect(_visit_closed)
	add_child(_visit)


func _visit_closed() -> void:
	var pose := _visit.resume_pose
	_visit.queue_free()
	_visit = null
	if pose:
		_open_photo(true)
	else:
		_resume_reading(true)


func _resume_reading(told: bool) -> void:
	if _page >= 0:
		_page_visible(true)
		_advance.grab_focus()
	elif _visited:
		show_summary()
	elif _reported:
		_after_report()
	else:
		# Skipping the scene retains the written account. If he has already
		# given his report, go directly to the next memory.
		_play_story(1 if told and _pages.size() > 1 else 0)


func _remove_table() -> void:
	if _table != null:
		_table.hide()
		_table.queue_free()
		_table = null


func _play_story(start := 0) -> void:
	if _pages.is_empty():
		show_summary()
		return
	_story = create_tween()
	_story.tween_interval(.01)
	for i in range(start, _pages.size()):
		if _is_archive_help(str(_pages[i])):
			continue
		_story.tween_callback(_set_line.bind(str(_pages[i]), i))
		_story.tween_property(_line, "modulate:a", 1.0, 1.2)
		_story.tween_interval(line_time)
		_story.tween_property(_line, "modulate:a", 0.0, 1.2)
	_story.finished.connect(_after_report)


func _after_report() -> void:
	if _story and _story.is_running():
		_story.kill()
	_reported = true
	if _then_letter:
		_then_letter = false
		_line.hide()
		_open_letter()
	elif data.has("homecoming") and not _visited:
		_open_home()
	else:
		show_summary()


func _open_home(then_years := false) -> void:
	if _occupied():
		return
	if _story and _story.is_running():
		_story.kill()
	_line.hide()
	if _page>=0:
		_page_visible(false)
	_summary.hide()
	_home = Homecoming.new()
	var facts := GameState.last_epilogue if replay_facts.is_empty() else replay_facts
	_home.memories = facts.get("memories",[]).duplicate()
	_home.closed.connect(_home_closed.bind(then_years))
	add_child(_home)


func _home_closed(then_years: bool) -> void:
	_home.hide()
	_home.queue_free()
	_home = null
	_visited = true
	if then_years:
		_open_years()
	elif _page>=0:
		_page_visible(true)
		_home_button.grab_focus()
	elif _ended:
		_summary.show()
		_again.grab_focus()
	else:
		show_summary()


## Ignore unrelated ids in old saves. Preserve collection order for the index.
static func known_finds(archive: Array, available: Array) -> Array[String]:
	var result: Array[String] = []
	for id in archive:
		if id is String and available.has(id) and not result.has(id):
			result.append(id)
	return result


static func testimony(source: Dictionary, memories: Array, scouted: Array, album: Array,
		interview: Variant = null) -> Array:
	var finds := known_finds(memories, album)
	var seen := known_finds(scouted, ["Trucks", "Drums", "GunNest"])
	var text := story_lines(source, seen.size(), finds.size(), finds)
	if text.is_empty():
		return text
	seen.sort()
	var reports: Dictionary = source.get("reports", {})
	var key := "+".join(seen)
	if reports.has(key):
		text[0] = reports[key]
	# The boy can describe the handoff even if he saw none of the map sites.
	var extra := Report.extra_line(source.get("table", {}), scouted)
	if not extra.is_empty():
		text[0] = extra if seen.is_empty() else str(text[0]) + "\n" + extra
	if finds.is_empty() and not album.is_empty() and source.has("past_archive"):
		text[-1] = source.past_archive
	var old := {
		"way_beats":"Два коротких. Мы с дядей Федей так ещё до войны стучали. Я и теперь каждый раз жду, что он ответит.",
		"way_board":"Длинный, короткий. У реки доски о воду так хлопали. Как будто кто-то с того берега знал наш с дядей Федей стук.",
		"way_book":"Тетрадь из амбара я всё искал за пазухой. Дом на той странице уцелел. Даже оба окна.",
		"way_fedya":"Дядя Федя обещал досказать про медведя. Я уже три конца придумал. А какой у него был, не знаю.",
		"way_doll":"Потом я всем куклам глядел в глаза. А вдруг опять попадётся та, с разными пуговицами.",
		"way_field":"Когда сверху опять загудело, я нащупал локоть Петьки. А рядом со мной была одна трава."
	}
	var journey := {
		"path_letter":"На записке из вагона я разобрал Садовую. А у номера хвостик такой. Похоже на тринадцать.",
		"path_hand":"У окна вагона я видел два перевязанных пальца. Лица не помню. Руку и сейчас могу нарисовать.",
		"path_ribbon":"У третьей печи справа я оглянулся. Дунину ленту видно. Если отец придёт с дороги, он заметит.",
		"path_height":"На дощечке у третьей печи три Митькиных зарубки. Нижнюю я сам добавил. Это Дунин рост.",
		"path_ticket":"У меня в кармане полбилета. Там три числа столбиком. Вчера складывал и сегодня. По-разному выходит."
	}
	var october := {
		"wood_home":"Малышам я помог написать «мы дома». А сам всё думаю, можно ли теперь про нас так сказать.",
		"wood_alive":"Мы с ребятами написали «мы живы». Буквы на картонках были. Я бы и маме так написал, если бы знал куда.",
		"wood_road":"Я рассказал Егору про машины, а надо было ещё про деда. Три раза его отсылали от будки. Уехал ли он тогда за картошкой?",
		"wood_children":"Про Вериного Пашу я знал, что он вернулся. Про второго я так ничего и не узнал.",
		"wood_glass":"Всё держал в кармане то зелёное стёклышко с рынка. Сквозь него можно было увидеть лето даже в октябре.",
		"wood_recalled":"Три вечера подряд я вспоминал день до мелочей. А лицо сторожа так и не смог вспомнить."
	}
	if "leaf_kept" in memories:
		october.wood_children = "Тогда, у Егора, я по именам детей перечислял. В комендатуре я впервые был рад, что могу промолчать."
	elif "leaf_told" in memories:
		october.wood_children = "Я всего-то сказал, что ребят было двое. А вспоминал, как долго мы искали двоих с одним именем."
	# Prepend the three acts in reverse order, between the scout's report
	# and the pages about the documents he brought back.
	var note := GameState.interview_id(interview, scouted)
	var office: Dictionary = source.get("interview", {})
	if not note.is_empty() and office.has(note):
		text.insert(1, office[note])
	if scouted.has("Route") and scouted.has("Intercept") and source.has("intercept_memory"):
		text.insert(1, source.intercept_memory)
	if scouted.has("Route") and scouted.has("MillRadio") and source.has("mill_memory"):
		text.insert(1, source.mill_memory)
	for memory in ["leaf_kept", "leaf_told", "leaf_quiet", "salt_cloth"]:
		if memories.has(memory) and source.has(memory):
			text.insert(1, source[memory])
	for event in ["wood_recalled","wood_children","wood_road","wood_alive","wood_home","wood_glass"]:
		if memories.has(event):
			text.insert(1,october[event])
	if memories.has(GameState.FOREST_VOICES) and source.has("road_family"):
		text.insert(1, source.road_family)
	if memories.has(GameState.CROSSROADS_SEEN) and source.has("crossroads"):
		text.insert(1, source.crossroads)
	for moment in [GameState.BREAD_SHARED, GameState.BREAD_GIVEN, GameState.CAPTIVES]:
		if memories.has(moment) and source.has(moment):
			text.insert(1, source[moment])
			break
	for event in ["path_height","path_ribbon","path_letter","path_hand","path_ticket"]:
		if memories.has(event):
			text.insert(1,journey[event])
	if memories.has(GameState.TOY_SEEN) and source.has("window_toy"):
		text.insert(1, source.window_toy)
	if memories.has(GameState.COLUMN_SEEN) and source.has("village_column"):
		text.insert(1, source.village_column)
	if memories.has(GameState.RETURN_SEEN) and source.has("cellar"):
		text.insert(1, source.cellar)
	if memories.has(GameState.FIRE_SEEN) and source.has("village_fire"):
		text.insert(1, source.village_fire)
	for event in ["way_fedya","way_book","way_doll","way_field","way_board","way_beats"]:
		if memories.has(event):
			text.insert(1, old[event])
	return text


static func story_lines(source: Dictionary, observations: int, documents: int, finds: Array = []) -> Array:
	var text: Array = source.get("lines", []).duplicate()
	var returns: Array = source.get("returns", [])
	if not text.is_empty() and observations >= 0 and returns.size() == 3:
		var variant := 0 if observations == 0 else (2 if observations >= 3 else 1)
		text[0] = returns[variant]
	if text.size() >= 2 and documents == 0 and source.has("empty_archive"):
		text[-1] = source["empty_archive"]
	elif text.size() == 3 and documents > 0 and documents == finds.size():
		# Match the exact set, irrespective of the order in which the player
		# visited the acts. Unwritten combinations retain the default ending.
		var ids := finds.duplicate()
		ids.sort()
		for ending in source.get("evidence_endings", []):
			var wanted: Array = ending.get("finds", []).duplicate()
			wanted.sort()
			var pages: Array = ending.get("lines", [])
			if wanted == ids and pages.size() == 2:
				text[1] = pages[0]
				text[2] = pages[1]
				break
	return text


## The lines, then the dedication if the author has written one; an empty one
## takes no time and no frame.
func shown_lines() -> Array:
	# Use a copy so re-opening the summary cannot append the dedication twice.
	var out := lines.duplicate()
	var dedication := str(data.get("dedication", "")).strip_edges()
	if dedication != "":
		out.append(dedication)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if _occupied():
		return
	if _page >= 0:
		if event.is_action_pressed("ui_cancel"):
			_finish_reading()
		elif event.is_action_pressed("interact"):
			if _home_button != null and _home_button.has_focus():
				_open_home()
			elif _table_button != null and _table_button.has_focus():
				_open_table()
			elif _ferry_button != null and _ferry_button.has_focus():
				_open_ferry()
			elif _summer_button != null and _summer_button.has_focus():
				_open_fishing()
			elif _morning_button != null and _morning_button.has_focus():
				_open_morning()
			elif _courier_button != null and _courier_button.has_focus():
				_open_courier()
			elif _camp_button != null and _camp_button.has_focus():
				_open_camp()
			elif _porridge_button != null and _porridge_button.has_focus():
				_open_camp(true)
			elif _seeds_button != null and _seeds_button.has_focus():
				_open_camp(false,true)
			elif _farewell_button != null and _farewell_button.has_focus():
				_open_camp(false,false,true)
			elif _rain_button != null and _rain_button.has_focus():
				_open_camp(false,false,false,true)
			elif _visit_button != null and _visit_button.has_focus():
				_open_visit()
			elif _tape_button != null and _tape_button.has_focus():
				_open_tape()
			elif _keepsake_button != null and _keepsake_button.has_focus():
				_open_keepsake()
			elif _first_button != null and _first_button.has_focus():
				_open_first()
			elif _lida_button != null and _lida_button.has_focus():
				_open_lida()
			elif _behind_button != null and _behind_button.has_focus():
				_open_behind()
			elif _photo_button != null and _photo_button.has_focus():
				_open_photo()
			elif _apples_button != null and _apples_button.has_focus():
				_open_apples()
			elif _years_button != null and _years_button.has_focus():
				_open_years()
			elif _reply_button != null and _reply_button.has_focus():
				_open_letter(true)
			elif _letter_button != null and _letter_button.has_focus():
				_open_letter()
			else:
				_next_page()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not _ended and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		if event.is_action_pressed("ui_cancel"):
			show_summary()
		else:
			_after_report()
		get_viewport().set_input_as_handled()


func found() -> Vector2i:
	return Vector2i(_finds.size(), _available)


func show_summary() -> void:
	if _ended or _home != null:
		return
	_ended = true
	_remove_table()
	if _story != null and _story.is_running():
		_story.kill()
	_line.visible = false
	var f := found()
	_summary.add_child(MenuStyle.label(str(data.get("archive_line", "%d / %d")) % [f.x, f.y], 34, MenuStyle.BRIGHT))
	for id in _finds:
		var doc := ArchiveDB.get_document(id)
		_summary.add_child(MenuStyle.label("• " + ArchiveUI._loc(doc.get("title", {}), id), 24))
	if data.has("homecoming"):
		_again = _summary_button(data.homecoming, _open_home)
	if not _pages.is_empty():
		_reread = MenuStyle.button("Перечитать эпилог", 30)
		_reread.pressed.connect(_next_page)
		_summary.add_child(_reread)
		_build_advance()
	if not _finds.is_empty() or data.has("homecoming"):
		_to_archive = MenuStyle.button("Перелистать архив", 30)
		_to_archive.pressed.connect(_open_archive)
		_summary.add_child(_to_archive)
	_to_menu = MenuStyle.button("Главное меню", 30)
	_to_menu.pressed.connect(func() -> void: get_tree().change_scene_to_file(GameState.MENU_SCENE))
	_summary.add_child(_to_menu)
	_summary.visible = true
	_to_menu.grab_focus()


func _summary_button(title: String, action: Callable) -> Button:
	var button := MenuStyle.button(title,30)
	button.pressed.connect(action)
	_summary.add_child(button)
	return button


func _build_advance() -> void:
	# Keep the passage and its controls on the same centre at every aspect ratio.
	_reading_controls = Control.new()
	_reading_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reading_controls)
	_reading_controls.set_anchors_preset(Control.PRESET_CENTER)
	_reading_controls.size = Vector2(1920,1080)
	_reading_controls.position = (size-_reading_controls.size)*.5
	_advance = MenuStyle.button("", 27)
	_advance.position = Vector2(700, 515)
	_advance.pressed.connect(_next_page)
	_advance.hide()
	_reading_controls.add_child(_advance)
	if not data.has("table"):
		return
	if data.has("homecoming"):
		_home_button = _entry(data.homecoming,_open_home)
	_table_button = _entry(data.table["return"],_open_table)
	if _can_cross():
		_ferry_button = _entry(_river_text.entry,_open_ferry)
		if _summer_text.has("entry"):
			_summer_button = _entry(_summer_text.entry,_open_fishing)
		if _morning_text.has("entry"):
			_morning_button = _entry(_morning_text.entry,_open_morning)
	if _has_news():
		_courier_button = _entry(_courier_text.entry,_open_courier)
		if _has_camp():
			_camp_button = _entry(_camp_text.entry,_open_camp)
			_porridge_button = _entry(Camp.copy().entry,_open_camp.bind(true))
			_seeds_button = _entry(Camp.story().entry,_open_camp.bind(false,true))
			_farewell_button = _entry(Camp.Farewell.copy().entry,_open_camp.bind(false,false,true))
			_rain_button = _entry(Camp.Rain.copy().entry,_open_camp.bind(false,false,false,true))
			_letter_button = _entry(Camp.Mail.copy().entry,_open_letter)
			_reply_button = _entry(Camp.Reply.story().entry,_open_letter.bind(true))
			_years_button = _entry(Years.story().entry,_open_years)
			_apples_button = _entry(Apples.story().entry,_open_apples)
			_photo_button = _entry(Photograph.story().entry,_open_photo)
			_behind_button = _entry(Behind.story().entry,_open_behind)
			_lida_button = _entry(Lida.story().entry,_open_lida)
			_first_button = _entry(First.story().entry,_open_first)
			_keepsake_button = _entry(Keepsake.story().entry,_open_keepsake)
			_tape_button = _entry(Tape.story().entry,_open_tape)
			_visit_button = _entry(Visit.story().entry,_open_visit)
	# Keep the final entry above the bottom margin even if all chapters
	# are available. Shorter lists stay closer to the centre.
	var entries := _reading_controls.get_child_count()-1
	var spacing := 33 if entries>=23 else 34 if entries>=22 else 36 if entries>=21 else 38 if entries>=20 else 40 if entries>=19 else 42 if entries>=18 else 44 if entries>=17 else 46
	var top := mini(515,(1026 if entries>=19 else 1015)-spacing*entries)
	for i in entries+1:
		var control := _reading_controls.get_child(i) as Button
		if entries>=18:
			# Flat text buttons need no vertical theme padding.
			for state in ["normal","pressed","hover","hover_pressed","disabled"]:
				control.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		if entries>=17:
			control.add_theme_font_size_override("font_size",22 if entries>=21 else 23 if entries>=20 else 24 if entries>=18 else 25)
			control.reset_size()
		control.position = Vector2(700,top+spacing*i)


func _entry(title: String, open: Callable) -> Button:
	var button := MenuStyle.button(title,27)
	button.pressed.connect(open)
	button.hide()
	_reading_controls.add_child(button)
	return button


## Read at the player's pace after the timed sequence (including a skip).
## Use the same pages, without calling game_finished or recomputing the ending.
func _next_page() -> void:
	if _page + 1 >= _pages.size():
		_finish_reading()
		return
	_page += 1
	_summary.hide()
	_set_line(str(_pages[_page]), _page)
	_line.modulate.a = 1.0
	_line.show()
	var finish := "К итогам" if replay_facts.is_empty() else "В главное меню"
	var action := finish if _page + 1 == _pages.size() else "Дальше"
	MenuStyle.set_text(_advance, "%d / %d     %s" % [_page + 1, _pages.size(), action])
	_page_visible(true)
	_advance.grab_focus()


func _finish_reading() -> void:
	_page = -1
	_page_visible(false)
	if not replay_facts.is_empty():
		reading_closed.emit()
		return
	_summary.show()
	_reread.grab_focus()


func _open_archive() -> void:
	if not _summary.visible or not Flicker.allow_swap():
		return
	if _reader == null:
		_reader = ArchiveUI.new()
		_reader.recapture_mouse = false
		_reader.closed.connect(_back_to_summary)
		add_child(_reader)
	_summary.hide()
	_reader.open_journal()


func _back_to_summary() -> void:
	_summary.show()
	_to_archive.grab_focus()


func _is_archive_help(text: String) -> bool:
	var original: Array = data.get("lines", [])
	return text == data.get("empty_archive", "") or text == data.get("past_archive", "") \
			or (data.has("archive_line") and original.size() == 3 and text == original[2])


func _set_line(text: String, index: int) -> void:
	# Attribution belongs to the fictional story only. Never label the
	# author's dedication or archive help as a character's memory.
	_fiction_note.visible = index < lines.size() and not _is_archive_help(text)
	# The fullest report includes three memories in addition to the orders.
	_line.add_theme_font_size_override("font_size", 27 if index == 0 and text.count("\n") >= 3 else 34)
	var half_width := 720.0 if index == 0 and text.count("\n") >= 2 else 600.0
	if index == 0 and text.count("\n") >= 3:
		half_width = 786.0
	# The reader lists the optional memories below the first passage.
	var shift := int(_advance.position.y)-659 if _page>=0 and _reading_controls!=null else 0
	_line.offset_top = -100+shift
	_line.offset_bottom = 100+shift
	_line.offset_left = -half_width
	_line.offset_right = half_width
	_fiction_note.size.x = 2.0 * half_width
	_line.text = text
	_line.modulate.a = 0.0


func _build() -> void:
	add_child(MenuStyle.backdrop())
	_line = MenuStyle.label("", 34, MenuStyle.BRIGHT)
	add_child(_line)
	_line.set_anchors_preset(Control.PRESET_CENTER)
	_line.offset_top = -100
	_line.offset_bottom = 100
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.modulate.a = 0.0
	_fiction_note = MenuStyle.label(str(data.get("fiction_note", "")), 22)
	_fiction_note.position = Vector2(0, -38)
	_fiction_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_child(_fiction_note)
	_summary = VBoxContainer.new()
	_summary.position = Vector2(160, 252)
	_summary.add_theme_constant_override("separation", 12)
	_summary.visible = false
	add_child(_summary)
