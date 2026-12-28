extends Node
## Progress between levels and between sessions (user://progress.json):
## which acts are open, whether the game has been finished, the Witness
## Archive across the whole game, settings (mouse, volume, window).
## The archive is kept across new games: what the witness once found stays
## in it, like a museum the player fills.
## The file is written through a temporary one and keeps the one before as .bak;
## an unreadable file is put aside as .broken, not wiped (docs/ARCHITECTURE.md,
## "Прогресс"). The marks in the run log - start, build, scenes, frames, quit -
## are written here too ("Метки в журнале запуска").

signal settings_changed

const FrameStats := preload("res://src/core/frame_stats.gd")
const SAVE_PATH := "user://progress.json"
## The actual exposure stays beside the profile. A new playthrough, a settings
## change or recovery of an older checkpoint never rewrites the photograph.
const PRINT_SIZE := Vector2i(1200, 800)
const PRINT_SUFFIX := ".first.png"
const INSCRIPTION_SUFFIX := ".note"
const INSCRIPTION_COUNT := 3
const TAPE_SUFFIX := ".tape"
const TAPE_QUESTIONS := 3
const TAPE_VERSION := 1
## The format of progress.json (its "version"; migrate()). 0 - the files before
## 27.11.2026, without the key. 2 - a mid-act checkpoint (`run`) and the
## checks that a bad value cannot change the type of a field (sanitize()).
## 3 keeps independent act checkpoints and the reader's bookmark.
const FORMAT_VERSION := 3
## Explicit per-route layout identity in new v3 saves. Version 109 never wrote
## this optional field; its positional contract is frozen in the verifier.
## Keep legacy v0-v3 saves readable, and never write over an unknown layout.
const ROUTE_LAYOUT_FIELD := "route_layout"
const CHECKPOINT_FIELD := "checkpoint_id"
const ROUTE_BOOKS := {"way":"hamlet", "road":"path78", "approach":"approach79", "return":"return80"}
const ROUTE_LAYOUTS := {"way": "hamlet-v109", "road": "path78-v109",
		"approach": "approach79-v109", "return": "return80-v109"}
## Where the playtest builder puts its stamp: override.cfg next to the pack
## (tools/make_playtest_build.py) - the build date, the commit, the pack's size and SHA-256.
const BUILD_SETTING := "application/config/playtest_build"
## Frames after a scene opens that are not counted: the first one sets the clock, the
## two after it carry the loading.
const FRAMES_SKIPPED := 2
const ITEMS_DIR := "res://assets/data/items"
const ACTS: Array[Dictionary] = [
	{"title": "Акт I. Деревня", "scene": "res://src/scenes/act1_village/act1_village.tscn"},
	{"title": "Акт II. Дорога", "scene": "res://src/scenes/act2_road/act2_road.tscn"},
	{"title": "Акт III. Партизанский отряд", "scene": "res://src/scenes/act3_garrison/act3_garrison.tscn"},
]
const MENU_SCENE := "res://src/ui/main_menu.tscn"
## "keys": action -> physical keycode, only the keys changed by the player
## (Controls, the "Управление" screen). From "fov" on - the «Удобство» screen
## (ComfortPanel; docs/ARCHITECTURE.md, «Удобство»): by default the game as
## it was before 02.12.2026.
const DEFAULT_SETTINGS := {"mouse_sensitivity": 1.0, "volume": 0.8,
		"act1_hints": true, "scenery": true, "graphics_quality": 1, "music_volume": 0.65, "fullscreen": false, "keys": {},
		"brightness": 1.0, "brightness_checked": false, "sound_delay_ms": 0,
		"fov": 75.0, "world_volume": 1.0, "invert_y": false, "crouch_toggle": false, "vibration": true,
		"reduce_motion": false, "heart_double": false, "strong_items": false, "sound_captions": false,
		"untimed_interview": false}
## Range of the brightness (the gamma lift in film_common.gdshaderinc).
const BRIGHTNESS_MIN := 0.7
const BRIGHTNESS_MAX := 1.6
## Range of the vertical field of view («Удобство»); 75 - Player.base_fov, as
## the game had it.
const FOV_MIN := 60.0
const FOV_MAX := 90.0
## «Меньше движения кадра»: this much of what moves the camera besides the
## player (Player: the panic's narrowing, starts, sway, tremble, rolls).
const MOTION_REDUCED := 0.25
## A checkpoint's place, as «Продолжить» names it.
const PLACE_RU := {
	"Street": "улица", "Center": "центр",
	"Village": "деревня", "Field": "поле", "Camp": "лагерь",
	"Start": "землянка", "Path": "дорога", "Checkpoint": "блокпост",
	"Garrison": "гарнизон", "Yard": "двор", "Exit": "выход", "Released": "лес",
}


## Tests point this elsewhere.
var save_path := SAVE_PATH
## Number of acts the player has reached (1..ACTS.size()).
var reached := 1
## Index of the act played last (for "Продолжить").
var last_act := 0
var finished := false
## Document ids found in any playthrough, in order of finding.
var archive: Array[String] = []
var archive_bookmark := ""
var archive_by_date := false
var archive_tab := 0
var _reunion_photo := false
var _reunion_meadow := false
var _first_print: Image
var _first_print_profile := ""
var _first_inscription := -1
var _tape_order: Array[int] = []
var _tape_profile := ""
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
## The mid-act checkpoint on disk (scene, schema, checkpoint, story, echo).
## Empty: «Продолжить» starts the act from its beginning.
var run: Dictionary = {}
## At most one checkpoint per scene. The active one lives only in run.
## Keeping the rest separate prevents a fresh act from inheriting another
## act's story, inventory or echoes.
var _other_runs: Dictionary = {}
## Only completed acts in this playthrough. The album can contain other lives.
## A checkpoint owns a copy, so resuming an old act restores its own context.
const RETURN_SEEN := "cellar_return"
const FIRE_SEEN := "village_fire"
const COLUMN_SEEN := "village_column"
const LONG_WAY := "res://src/scenes/long_way/chapter.tscn"
const EARLY_EVENTS := ["way_beats", "way_board", "way_book", "way_fedya", "way_doll", "way_field"]
var way: Dictionary = {}
const FOREST_ROAD := "res://src/scenes/long_way/road.tscn"
const PATH_EVENTS := ["path_letter","path_hand","path_ribbon","path_height","path_ticket"]
var road: Dictionary = {}
const APPROACH := "res://src/scenes/long_way/approach.tscn"
const WOOD_EVENTS := ["wood_home","wood_alive","wood_road","wood_children","wood_glass","wood_recalled"]
var approach: Dictionary = {}
const CROSSROADS_SEEN := "road_crossroads"
const TOY_SEEN := "road_window_toy"
const CAPTIVES := "road_captives"
const BREAD_GIVEN := "road_bread"
const BREAD_SHARED := "road_share"
const FOREST_VOICES := "road_family"
const POST_EVENTS := ["salt_cloth", "leaf_kept", "leaf_told", "leaf_quiet"]
const ROAD_EVENTS := [CAPTIVES, BREAD_GIVEN, BREAD_SHARED, FOREST_VOICES]
const VILLAGE_FINDS := ["act1_kommandantur_order", "act1_registration_notice"]
const ROAD_FIND := "act2_arbeitsamt_summons"
var memories: Array[String] = []
## Between reaching an act and its first save, Continue must not select an
## older attempt left in the Acts menu (including when quitting in the dream).
var at_entrance := false
var _entrances: Dictionary = {}
var last_scouted: Array[String] = []
## A single detail of the completed interview, pending the end card.
var last_interview := ""
## Independent of the live act and of later additions to the album. An older
## profile may be finished without having recorded these facts.
var last_epilogue: Dictionary = {}
## Which file the last load_progress() read: "" (none - a new game), the file
## itself, or its .tmp or .bak (tests).
var loaded_from := ""
## Why the progress is not written this run ("" - it is): the file is of a newer
## format, or an unreadable file could not be put aside.
var _no_save := ""
var _write_failed := false
## Keep a single normal shutdown in flight, including a repeated window close.
var _quitting := false
## The part of the game whose frames are counted ("game: frames"); "" - none.
var _frames_scene := ""
var _frames := FrameStats.new()
var _frame_usec := 0
var _frames_skip := 0
## Gamepad rumbles that passed the «Вибрация» switch so far, and the last
## one: weak, strong, seconds (tests: headless has no gamepad).
var rumbles := 0
var last_rumble := Vector3.ZERO
## What the motors were last asked for, and how often (tests: headless has no
## gamepad).
var motor_starts := 0
var last_motors := Vector3.ZERO
## The longest rumble running: its motors and when it ends (Time msec);
## after a shorter one laid over it, it comes back at _rumble_resume.
var _rumble_weak := 0.0
var _rumble_strong := 0.0
var _rumble_end := 0
var _rumble_resume := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The operating-system window close takes the same orderly exit as menu Quit.
	get_tree().auto_accept_quit = false
	log_line("start")
	log_line("build " + build_stamp())
	Controls.install_pad()
	load_progress()
	apply_settings()
	Inventory.document_collected.connect(_on_document_collected)
	# Renders: `-- --demo-progress` shows the menus as after a full game
	# (in memory only: scripted runs never save to the real file).
	if Player.is_scripted_run() and OS.get_cmdline_user_args().has("--demo-progress"):
		reached = ACTS.size()
		last_act = ACTS.size() - 1
		archive = collectible_documents()


## A line in the run log (user://logs/godot.log) with the local time.
## Godot itself writes no time and nothing at a normal exit, so playtest logs
## are matched to the tester's notes by these lines (docs/ARCHITECTURE.md,
## "Метки в журнале запуска").
static func log_text(what: String, datetime: Dictionary) -> String:
	return "game: %s %04d-%02d-%02d %02d:%02d:%02d" % [what, datetime.year, datetime.month, datetime.day,
			datetime.hour, datetime.minute, datetime.second]


static func log_line(what: String) -> void:
	print(log_text(what, Time.get_datetime_dict_from_system()))


## Which build runs: the playtest builder's stamp, or "sources" (the editor, the
## tests, renders: no override.cfg with a stamp).
static func build_stamp() -> String:
	var stamp := str(ProjectSettings.get_setting(BUILD_SETTING, "")).strip_edges()
	return stamp if stamp != "" else "sources"


## A scene has opened: the main menu, an act, the dream, the epilogue. The frames of
## the part before it go to the log first, then this one's are counted.
## Not in headless runs and renders: the tests open scenes hundreds of times.
func log_scene(scene: Node) -> void:
	if Player.is_scripted_run():
		return
	var scene_name := scene.scene_file_path.get_file().get_basename()
	if scene_name == "":
		scene_name = str(scene.name)
	_log_frames()
	log_line("scene " + scene_name)
	start_frames(scene_name)


## Starts counting the frames of a part of the game anew (log_scene; tests).
func start_frames(scene_name: String) -> void:
	_frames_scene = scene_name
	_frames = FrameStats.new()
	_frame_usec = 0
	_frames_skip = FRAMES_SKIPPED


## The "frames" line of the part counted so far ("" if no frame was counted), and
## the counting stops.
func take_frames() -> String:
	var line := ""
	if _frames_scene != "" and _frames.count > 0:
		line = "frames %s %s" % [_frames_scene, _frames.summary()]
	_frames_scene = ""
	return line


func _log_frames() -> void:
	var line := take_frames()
	if line != "":
		log_line(line)


## The time between frames by the real clock (not the game's, which pauses and
## scales); frames while the window is not in focus are not counted.
func _process(_delta: float) -> void:
	# The longer rumble, back after a short one over it (rumble()).
	if _rumble_resume > 0 and Time.get_ticks_msec() >= _rumble_resume:
		_rumble_resume = 0
		var left := (_rumble_end - Time.get_ticks_msec()) / 1000.0
		if left > 0.02:
			_start_rumble(_rumble_weak, _rumble_strong, left)
	if _frames_scene == "":
		return
	if DisplayServer.get_name() != "headless" and not get_window().has_focus():
		_frame_usec = 0
		return
	var now := Time.get_ticks_usec()
	if _frame_usec > 0:
		if _frames_skip > 0:
			_frames_skip -= 1
		else:
			_frames.add((now - _frame_usec) / 1000.0)
	_frame_usec = now


## "Выход" in the main menu.
func quit_game() -> void:
	_request_quit(false)


## Only on final process shutdown: release the two scene-owned continuous
## players before Godot destroys its mixer. The ordinary transition/mix,
## tracks and samples are untouched. A short always-running timer lets the
## audio server finish releasing playback refs (also while the menu is paused).
func _request_quit(window_closed: bool) -> void:
	if _quitting:
		return
	_quitting = true
	_log_frames()
	log_line("quit (window closed)" if window_closed else "quit")
	var scene := get_tree().current_scene
	var draining := false
	if is_instance_valid(scene):
		for title in ["Undertone", "Tension"]:
			var player := scene.get_node_or_null(title) as AudioStreamPlayer
			if player == null or player.stream == null:
				continue
			player.set_process(false)
			player.stop()
			player.stream = null
			draining = true
	if draining:
		await get_tree().create_timer(0.15, true).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit(true)


func act_index(scene_path: String) -> int:
	for i in ACTS.size():
		if ACTS[i].scene == scene_path:
			return i
	return -1


## A level has started: open it, remember it for "Продолжить".
func act_started(scene_path: String) -> void:
	last_scouted.clear()
	last_interview = ""
	act_reached(scene_path)


## The act is open and "Продолжить" leads to it (also called by the dream
## between acts for the act after it). Not an act - nothing happens.
func act_reached(scene_path: String) -> void:
	var i := act_index(scene_path)
	if i < 0:
		return
	if run.get("scene", "") != scene_path:
		_store_current_run()
	last_act = i
	reached = maxi(reached, i + 1)
	save()


func game_finished(album: Array) -> void:
	last_epilogue = _clean_epilogue({"memories": memories, "scouted": last_scouted,
			"interview": last_interview, "album": album}, archive)
	last_scouted.clear()
	last_interview = ""
	finished = true
	approach = {}
	reached = ACTS.size()
	at_entrance = false
	_entrances.erase(ACTS.back().scene)
	_store_current_run()
	save()


## Optional in both a release checkpoint and a saved ending. Older profiles
## keep their original pages. Never use free text from the progress file.
static func interview_id(value: Variant, scouted: Array = []) -> String:
	if not value is String:
		return ""
	# The bag can already be on the desk even if he missed the handoff.
	if value in ["seal_kept", "seal_admitted"]:
		return value if scouted.has("Dispatch") else ""
	if value in ["corrected", "quiet", "typewriter", "portrait", "kettle"]:
		return value
	return ""


## Reject an incomplete record instead of inventing a different ending.
## Only small lists of known ids survive. Never load text from progress.json.
## A waybill and the conclusion drawn from it occupy a single place in
## memory. Only the release checkpoint may contain the result of reading it.
static func released_order(story: Dictionary) -> String:
	if story.get("stage") != "RELEASED":
		return ""
	var seen: Array = story.get("scouted", [])
	if story.get("dispatch_delivered") != true and not seen.has("Dispatch"):
		return ""
	if seen.has("Route") and seen.has("Waybill"):
		return ""
	var expected := "Route" if story.get("heard_seven") == true else "Waybill"
	return expected if seen.has(expected) else ""


static func _clean_epilogue(raw: Variant, found: Array) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var documents := VILLAGE_FINDS + [ROAD_FIND]
	var allowed := {"album": documents, "memories": documents + [RETURN_SEEN, FIRE_SEEN, COLUMN_SEEN, TOY_SEEN, CROSSROADS_SEEN] + EARLY_EVENTS + PATH_EVENTS + ROAD_EVENTS + WOOD_EVENTS + POST_EVENTS,
			"scouted": ["Trucks", "Drums", "GunNest", "Radio", "Seven", "Dispatch", "Waybill", "Route", "MillRadio", "Intercept"]}
	var result := {}
	for field in allowed:
		var values: Variant = raw.get(field)
		if not values is Array or values.size() > allowed[field].size():
			return {}
		var ids: Array[String] = []
		for id in values:
			if not id is String or not allowed[field].has(id) or ids.has(id):
				return {}
			ids.append(id)
		result[field] = ids
	if result.memories.filter(func(id: String) -> bool: return id.begins_with("leaf_")).size() > 1:
		return {}
	if not result.scouted.has("Route") and (result.scouted.has("MillRadio") or result.scouted.has("Intercept")):
		return {}
	if result.scouted.has("Waybill") and result.scouted.has("Route"):
		return {}
	for id in documents:
		if result.album.has(id) and not found.has(id):
			return {}
		if result.memories.has(id) and not result.album.has(id):
			return {}
	var note := interview_id(raw.get("interview"), result.scouted)
	if not note.is_empty():
		result["interview"] = note
	return result


## Called only after SceneTree accepts the next scene. Leave the old checkpoint
## intact. A pickup after that checkpoint counts only if he finished the act.
func carry_forward(act: int, documents: Array, story: Dictionary) -> void:
	if act == 0:
		memories.clear()
		if way.get("leg", -1) == 10:
			for tag in way_tags(way):
				memories.append(tag)
		elif run.get("scene","")==ACTS[0].scene:
			# After the first handoff 'way' is gone. Replaying the escape
			# must carry the decisions of that checkpoint, not the album.
			for tag in run.get("village_days",[]):
				if tag in EARLY_EVENTS and tag not in memories:
					memories.append(tag)
		way = {}
		road = {}
		if story.get("saw_return", false):
			memories.append(RETURN_SEEN)
		if story.get("saw_fire", false):
			memories.append(FIRE_SEEN)
		if story.get("saw_column", false):
			memories.append(COLUMN_SEEN)
		for id in VILLAGE_FINDS:
			if documents.has(id):
				memories.append(id)
	elif act == 1:
		road = {}
		approach = {}
		memories.erase(ROAD_FIND)
		memories.erase(TOY_SEEN)
		memories.erase(CROSSROADS_SEEN)
		for event in ROAD_EVENTS:
			memories.erase(event)
		# Distinguish seeing the wire, acting, and staying to see what happened.
		if story.get("gave_bread", false):
			memories.append(BREAD_SHARED if story.get("saw_share", false) else BREAD_GIVEN)
		elif story.get("saw_captives", false):
			memories.append(CAPTIVES)
		if story.get("heard_family", false):
			memories.append(FOREST_VOICES)
		if documents.has(ROAD_FIND):
			memories.append(ROAD_FIND)
		if story.get("saw_toy", false):
			memories.append(TOY_SEEN)
		if story.get("saw_crossroads", false):
			memories.append(CROSSROADS_SEEN)
	else:
		return
	at_entrance = true
	_entrances[ACTS[act + 1].scene] = memories.duplicate()


func has_entrance(i: int) -> bool:
	return is_open(i) and _entrances.has(ACTS[i].scene)


func resume_entrance(i: int) -> void:
	if not has_entrance(i):
		return
	_store_current_run()
	memories = _clean_memories(_entrances[ACTS[i].scene], i)
	at_entrance = true


static func _clean_memories(raw: Variant, act: int) -> Array[String]:
	var result: Array[String] = []
	if raw is Array and act > 0:
		for id in VILLAGE_FINDS + [RETURN_SEEN, FIRE_SEEN, COLUMN_SEEN] + EARLY_EVENTS + PATH_EVENTS:
			if raw.has(id):
				result.append(id)
		if act == 2:
			for id in [ROAD_FIND, TOY_SEEN, CROSSROADS_SEEN] + ROAD_EVENTS + WOOD_EVENTS:
				if raw.has(id):
					result.append(id)
	return result


func is_open(i: int) -> bool:
	return i >= 0 and i < ACTS.size()


## Every document id a pickup in the game can give.
func collectible_documents() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(ITEMS_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		var path := ITEMS_DIR.path_join(f.trim_suffix(".remap"))
		if path.get_extension() != "tres":
			continue
		var item := load(path) as ItemData
		if item != null and item.document_id != "" and not out.has(item.document_id):
			out.append(item.document_id)
	return out


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	apply_settings()
	save()


static func _can_bookmark(id: String, found: Array) -> bool:
	return found.has(id) and ArchiveDB.has_document(id) and ArchiveDB.get_document(id).get("type") != "reference"


func save_archive_view(id: String, by_date: bool, tab: int) -> void:
	var bookmark := id if _can_bookmark(id, archive) else ""
	var page := tab if bookmark != "" and tab in [0, 1, 2] else 0
	if bookmark == archive_bookmark and by_date == archive_by_date and page == archive_tab:
		return
	archive_bookmark = bookmark
	archive_by_date = by_date
	archive_tab = page
	save()


## A family keepsake, independent of evidence, story flags and the bookmark.
## Returns true only on first placement. save_warning() reports write failures.
func keep_reunion_photo(plot := 0) -> bool:
	if _reunion_photo:
		return false
	_reunion_photo = true
	_reunion_meadow = plot==1
	save()
	return true


func has_reunion_photo() -> bool:
	return _reunion_photo


func reunion_in_meadow() -> bool:
	return _reunion_meadow


func has_first_print() -> bool:
	return _first_print != null and _first_print_profile == save_path


func first_print() -> Image:
	return _first_print.duplicate() if has_first_print() else null


func has_family_album() -> bool:
	return has_reunion_photo() or has_first_print() or not family_tape().is_empty()


func family_tape() -> Array[int]:
	if _tape_profile != save_path:
		return []
	return _tape_order.duplicate()


## Only the order of the pre-recorded exchanges. A count byte prevents a
## truncated tape from becoming a shorter, apparently valid one.
static func _tape_record(order: Array[int]) -> PackedByteArray:
	if order.is_empty() or order.size() > TAPE_QUESTIONS:
		return PackedByteArray()
	var data := PackedByteArray([TAPE_VERSION, order.size()])
	for n in order:
		if n < 0 or n >= TAPE_QUESTIONS or order.count(n) != 1:
			return PackedByteArray()
		data.append(n)
	return data


static func _read_tape(path: String) -> Array[int]:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 3 or file.get_length() > TAPE_QUESTIONS + 2:
		return []
	var data := file.get_buffer(file.get_length())
	var order: Array[int] = []
	for i in range(2, data.size()):
		order.append(data[i])
	if data != _tape_record(order):
		return []
	return order


static func _tape_protected(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	return file == null or (file.get_length() > 0 and file.get_8() > TAPE_VERSION)


func keep_family_tape(order: Array[int], replace := false) -> bool:
	if _real_file_kept() or _no_save != "" or _tape_profile != save_path:
		return false
	var data := _tape_record(order)
	if data.is_empty() or (not replace and not _tape_order.is_empty()):
		return false
	var path := save_path + TAPE_SUFFIX
	var previous := _read_tape(path)
	# Don't replace a different selection made since opening this profile.
	var active := previous if not previous.is_empty() else _read_tape(path + ".bak")
	if active != _tape_order:
		return false
	if previous == order:
		return true
	if _tape_protected(path) or (not previous.is_empty() and _tape_protected(path + ".bak")):
		return false
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(data)
	file.close()
	if _read_tape(tmp) != order:
		DirAccess.remove_absolute(tmp)
		return false
	# An unreadable primary must never displace a usable backup.
	if not previous.is_empty() and DirAccess.rename_absolute(path, path + ".bak") != OK:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		if not previous.is_empty():
			DirAccess.rename_absolute(path + ".bak", path)
		DirAccess.remove_absolute(tmp)
		return false
	_tape_order = order.duplicate()
	return true


func first_inscription() -> int:
	return _first_inscription if has_first_print() else -1


## A note only names a choice from the game and the exact PNG it belongs to.
## Do not accept arbitrary text or a note copied beside a different exposure.
static func _read_inscription(path: String) -> int:
	var file := FileAccess.open(path + INSCRIPTION_SUFFIX, FileAccess.READ)
	# 64 ASCII characters of PNG digest, a colon and one decimal digit.
	if file == null or file.get_length() != 66:
		return -1
	var record := file.get_buffer(66).get_string_from_ascii()
	var digest := FileAccess.get_sha256(path)
	for i in INSCRIPTION_COUNT:
		if record == "%s:%d" % [digest, i]:
			return i
	return -1


func _matches_print(image: Image) -> bool:
	if image == null or image.get_size() != PRINT_SIZE or image.get_format() != _first_print.get_format():
		return false
	# A preview may add mipmaps. Only the original exposure is in the PNG.
	if image.has_mipmaps():
		image = image.duplicate()
		image.clear_mipmaps()
	return image.get_data() == _first_print.get_data()


## If the camera was used again between choosing a caption and placing
## the print, never attach the earlier handwriting to the new picture.
func keep_first_inscription(index: int, replace := false, expected: Image = null) -> bool:
	if _real_file_kept() or _no_save != "" or not has_first_print() or index < 0 or index >= INSCRIPTION_COUNT:
		return false
	if (_first_inscription >= 0 and not replace) or (expected != null and not _matches_print(expected)):
		return false
	var photo := save_path + PRINT_SUFFIX
	var disk := _read_print(photo)
	if disk == null:
		photo += ".bak"
		disk = _read_print(photo)
	if not _matches_print(disk) or _read_inscription(photo) != _first_inscription:
		return false
	if _first_inscription == index:
		return true
	var digest := FileAccess.get_sha256(photo)
	if digest.is_empty():
		return false
	var path := photo + INSCRIPTION_SUFFIX
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var record := "%s:%d" % [digest, index]
	file.store_string(record)
	file.close()
	if FileAccess.get_file_as_string(tmp) != record or DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	_first_inscription = index
	return true


## Only the explicit replacement action in the viewfinder passes replace=true.
## Do not publish a result to the album until the complete file is in place.
func keep_first_print(image: Image, replace := false) -> bool:
	if _real_file_kept() or _no_save != "" or image == null or image.is_empty() or image.get_size() != PRINT_SIZE \
			or image.get_format() not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8]:
		return false
	var path := save_path + PRINT_SUFFIX
	var previous := _read_print(path)
	if not replace and (has_first_print() or previous != null or _read_print(path + ".bak") != null):
		return false
	var bytes := image.save_png_to_buffer()
	if bytes.is_empty():
		return false
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		return false
	# Never rotate a damaged image over the last good one.
	if previous != null and DirAccess.rename_absolute(path, path + ".bak") != OK:
		DirAccess.remove_absolute(tmp)
		return false
	# Rotate the corresponding note, even if a retake has identical pixels.
	# When the active PNG was unreadable its backup and note stay together.
	var note := path + INSCRIPTION_SUFFIX
	var backup_note := path + ".bak" + INSCRIPTION_SUFFIX
	var moved_note := previous != null and FileAccess.file_exists(note)
	var err := OK
	if moved_note:
		err = DirAccess.rename_absolute(note, backup_note)
	else:
		var obsolete := backup_note if previous != null else note
		if FileAccess.file_exists(obsolete):
			err = DirAccess.remove_absolute(obsolete)
	if err != OK or DirAccess.rename_absolute(tmp, path) != OK:
		if previous != null:
			DirAccess.rename_absolute(path + ".bak", path)
			if moved_note and err == OK:
				DirAccess.rename_absolute(backup_note, note)
		DirAccess.remove_absolute(tmp)
		return false
	_first_print = image.duplicate()
	_first_print.clear_mipmaps()
	_first_print_profile = save_path
	_first_inscription = -1
	return true


static func _read_print(path: String) -> Image:
	# Reject a truncated or oversized PNG before asking the codec for memory.
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 57 or file.get_length() > PRINT_SIZE.x * PRINT_SIZE.y * 5:
		return null
	file.big_endian = true
	if file.get_buffer(16).hex_encode() != "89504e470d0a1a0a0000000d49484452" \
			or file.get_32() != PRINT_SIZE.x or file.get_32() != PRINT_SIZE.y \
			or file.get_8() != 8 or file.get_8() not in [2, 6]:
		return null
	file.seek_end(-12)
	if file.get_buffer(12).hex_encode() != "0000000049454e44ae426082":
		return null
	file.seek(0)
	var image := Image.new()
	if image.load_png_from_buffer(file.get_buffer(file.get_length())) != OK:
		return null
	return image if image.get_size() == PRINT_SIZE else null


func apply_settings() -> void:
	var keys = settings.get("keys", {})
	Controls.apply_keys(keys if typeof(keys) == TYPE_DICTIONARY else {})
	RenderingServer.global_shader_parameter_set("g_brightness", brightness())
	var vol := clampf(float(settings.get("volume", 0.8)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(0, vol <= 0.001)
	# «Удобство»: the world after the muffle, the teal pass's tint; a beat shown
	# is drawn by HeartCue, and off it leaves nothing behind (even on the pause).
	Sfx.set_world_volume(world_volume())
	RenderingServer.global_shader_parameter_set("g_strong_items", 1.0 if flag("strong_items") else 0.0)
	if not flag("heart_double"):
		RenderingServer.global_shader_parameter_set("g_beat_dim", 0.0)
	if not flag("vibration"):
		_stop_rumble()
	if DisplayServer.get_name() != "headless":
		# Scale only the world buffer. Captions, documents and menus stay native.
		get_viewport().scaling_3d_scale = 0.8 if graphics_quality() == 0 else 1.0
		var fs: bool = settings.get("fullscreen", false)
		var mode := DisplayServer.window_get_mode()
		if fs and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not fs and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	settings_changed.emit()


## The player's brightness: 1.0 - the picture as graded, more - lighter shadows.
func brightness() -> float:
	return clampf(float(settings.get("brightness", 1.0)), BRIGHTNESS_MIN, BRIGHTNESS_MAX)


## The brightness screen has not been confirmed yet: the menu shows it first.
func needs_brightness_check() -> bool:
	return not bool(settings.get("brightness_checked", false))


## Multiplier for the player's mouse look.
func mouse_factor() -> float:
	return clampf(float(settings.get("mouse_sensitivity", 1.0)), 0.2, 3.0)


## «Задержка звука»: what wireless headphones add and the engine cannot see
## (HeartbeatAudio.lead_time; docs/ARCHITECTURE.md, «Удар слышен в такт»).
const SOUND_DELAY_MAX_MS := 300.0


## The player's extra sound delay, in seconds (0..0.3).
func sound_delay() -> float:
	return clampf(float(settings.get("sound_delay_ms", 0)), 0.0, SOUND_DELAY_MAX_MS) / 1000.0


## «Удобство» (docs/ARCHITECTURE.md): the vertical field of view, degrees.
func fov() -> float:
	return clampf(float(settings.get("fov", 75.0)), FOV_MIN, FOV_MAX)


## «Громкость окружения»: the World bus after the hiding place's muffle, 0..1.
func world_volume() -> float:
	return clampf(float(settings.get("world_volume", 1.0)), 0.0, 1.0)


## Old profiles use the original resolution and inexpensive distance fog.
func graphics_quality() -> int:
	var value = settings.get("graphics_quality", 1)
	return int(value) if _valid_quality(value) else 1


static func _valid_quality(value: Variant) -> bool:
	return _is_num(value) and float(value) in [0.0, 1.0, 2.0]


## A yes/no setting; anything but true or false in the file reads as its default.
func flag(key: String) -> bool:
	var v = settings.get(key)
	if typeof(v) == TYPE_BOOL:
		return v
	return bool(DEFAULT_SETTINGS.get(key, false))


## How much of the camera's own motion is shown: 1, or MOTION_REDUCED with
## «Меньше движения кадра».
func motion_scale() -> float:
	return MOTION_REDUCED if flag("reduce_motion") else 1.0


## Gamepad rumble: every rumble of the game goes through here, so that
## «Вибрация: нет» stills all of it. A shorter rumble over a longer one does
## not cut it short: both at the stronger motors, then the longer one again
## for what is left of it.
func rumble(weak: float, strong: float, sec: float) -> void:
	if not flag("vibration") or sec <= 0.0:
		return
	rumbles += 1
	last_rumble = Vector3(weak, strong, sec)
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	if end >= _rumble_end:
		_rumble_weak = weak
		_rumble_strong = strong
		_rumble_end = end
		_rumble_resume = 0
		_start_rumble(weak, strong, sec)
	else:
		_start_rumble(maxf(weak, _rumble_weak), maxf(strong, _rumble_strong), sec)
		_rumble_resume = end


func _start_rumble(weak: float, strong: float, sec: float) -> void:
	motor_starts += 1
	last_motors = Vector3(weak, strong, sec)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		Input.start_joy_vibration(pads[0], weak, strong, sec)


func _stop_rumble() -> void:
	_rumble_end = 0
	_rumble_resume = 0
	for pad in Input.get_connected_joypads():
		Input.stop_joy_vibration(pad)


## Distinguish a resumable in-memory checkpoint from a durable save.
func save_warning() -> String:
	if _no_save.begins_with("unknown route layout:"):
		return "Сохранённый маршрут другой версии. Исходный профиль не изменяется; запись отключена."
	if _no_save != "":
		return "Запись отключена. Новые изменения останутся только до закрытия игры."
	if _write_failed:
		return "Не удалось записать прогресс. При закрытии игры изменения могут пропасть."
	return ""


## Renders and headless runs neither write the player's real progress nor put it aside.
func _real_file_kept() -> bool:
	return save_path == SAVE_PATH and Player.is_scripted_run()


## Written whole to <file>.tmp and checked, then the old file becomes <file>.bak and
## the new one takes its place: a write cut short leaves the last good progress.
func save() -> void:
	if _real_file_kept() or _no_save != "":
		return
	_write_failed = true
	var text := JSON.stringify({
		"version": FORMAT_VERSION, "reached": reached, "last_act": last_act, "finished": finished,
		"archive": archive, "settings": settings, "run": run, "story": _story_of(run),
		"other_runs": _other_runs,
		"epilogue": last_epilogue, "way": route_for_disk(way, "way"),
		"road": route_for_disk(road, "road"), "approach": route_for_disk(approach, "approach"),
		"at_entrance": at_entrance, "entrances": _entrances,
		"album": {"bookmark": archive_bookmark, "by_date": archive_by_date, "tab": archive_tab,
				"reunion_photo": _reunion_photo, "reunion_meadow": _reunion_meadow},
	}, "  ")
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("GameState: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return
	f.store_string(text)
	f.close()
	# A full disk leaves less than was given: then the old file stays as it was.
	if FileAccess.get_file_as_string(tmp) != text:
		push_warning("GameState: %s was not written whole; %s is left as it was" % [tmp, save_path])
		DirAccess.remove_absolute(tmp)
		return
	if FileAccess.file_exists(save_path):
		var err := DirAccess.rename_absolute(save_path, save_path + ".bak")
		if err != OK:
			push_warning("GameState: cannot move %s to .bak (%s); it is left as it was" % [save_path,
					error_string(err)])
			return
	var moved := DirAccess.rename_absolute(tmp, save_path)
	_write_failed = moved != OK
	if moved != OK:
		push_warning("GameState: cannot move %s to %s (%s); the next start reads it there" % [tmp,
				save_path, error_string(moved)])


## The progress in `path`, or null if there is none to read there: no file, an empty
## one, one cut short, not a JSON object. Without an error in the log: an unreadable
## file is expected here.
static func read_progress(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return json.data if typeof(json.data) == TYPE_DICTIONARY else null


## An older file brought to FORMAT_VERSION, one step after another. 0 -> 1 (27.11.2026):
## the same keys, only "version" is new. 1 -> 2 (11.12.2026): a mid-act `run`
## and a top-level `story` (the same dict as `run.story`). A run already in an
## older file is kept. 2 -> 3 preserves the active checkpoint in place.
static func migrate(d: Dictionary, version: int) -> Dictionary:
	var out := d.duplicate(true)
	if version < 2:
		if typeof(out.get("run")) != TYPE_DICTIONARY:
			out["run"] = {}
		var story = out.get("story")
		if typeof(story) != TYPE_DICTIONARY:
			out["story"] = _story_of(out.get("run", {}))
	if version < 3:
		out["other_runs"] = {}
		out["album"] = {}
	out["version"] = FORMAT_VERSION
	return out


static func _story_of(saved: Variant) -> Dictionary:
	if typeof(saved) != TYPE_DICTIONARY:
		return {}
	var story = (saved as Dictionary).get("story", {})
	return story if typeof(story) == TYPE_DICTIONARY else {}


## The file, else its .tmp (a write that could not be moved into place: always newer
## than .bak), else its .bak. An unreadable file is put aside as .broken, so that the
## next save cannot push the good .bak out with it.
func load_progress() -> void:
	reset()
	loaded_from = ""
	_no_save = ""
	_write_failed = false
	if not _real_file_kept():
		_tape_profile = save_path
		_tape_order = _read_tape(save_path + TAPE_SUFFIX)
		if _tape_order.is_empty():
			_tape_order = _read_tape(save_path + TAPE_SUFFIX + ".bak")
		_first_print_profile = save_path
		var photo := save_path + PRINT_SUFFIX
		_first_print = _read_print(photo)
		if _first_print == null:
			photo += ".bak"
			_first_print = _read_print(photo)
		if _first_print != null:
			_first_inscription = _read_inscription(photo)
	var from := save_path
	var d = read_progress(save_path)
	if d == null and FileAccess.file_exists(save_path) and not _real_file_kept():
		var broken := save_path + ".broken"
		if DirAccess.rename_absolute(save_path, broken) == OK:
			log_line("%s unreadable, kept as %s" % [save_path.get_file(), broken.get_file()])
		else:
			_no_save = "cannot move %s aside" % save_path.get_file()
			log_line(_no_save + ": progress is not saved this run")
	if d == null:
		for other in [save_path + ".tmp", save_path + ".bak"]:
			d = read_progress(other)
			if d != null:
				from = other
				log_line("progress read from " + other.get_file())
				break
	if d == null:
		return
	loaded_from = from.get_file()
	var version := int(d["version"]) if _is_num(d.get("version")) else 0
	if version > FORMAT_VERSION:
		# An older build must not wipe what it cannot read: read what it knows, keep the file.
		if _no_save == "":
			_no_save = "%s is version %d, newer than this build (%d)" % [from.get_file(), version,
					FORMAT_VERSION]
			log_line(_no_save + ": not overwritten")
	else:
		d = migrate(d, version)
	var dropped: Array = []
	var clean := sanitize(d, dropped)
	if not dropped.is_empty():
		log_line("progress: dropped " + ", ".join(dropped))
	reached = int(clean["reached"])
	last_act = int(clean["last_act"])
	finished = bool(clean["finished"])
	archive.assign(clean["archive"])
	last_epilogue = clean.epilogue
	var bad_layout := incompatible_routes(d)
	if not bad_layout.is_empty() and _no_save == "":
		_no_save = "unknown route layout: " + ", ".join(bad_layout)
		log_line(_no_save + ": original profile is not overwritten")
	way = clean_way(d.get("way"))
	road = clean_way(d.get("road"),true)
	approach = clean_way(d.get("approach"),true,true)
	archive_bookmark = clean.album.bookmark
	archive_by_date = clean.album.by_date
	archive_tab = clean.album.tab
	_reunion_photo = clean.album.reunion_photo
	_reunion_meadow = clean.album.reunion_meadow
	settings = clean["settings"]
	run = clean["run"]
	_other_runs = clean["other_runs"]
	_entrances.clear()
	var starts = d.get("entrances")
	if starts is Dictionary:
		for i in range(1, ACTS.size()):
			var scene := str(ACTS[i].scene)
			if starts.get(scene) is Array:
				_entrances[scene] = _clean_memories(starts[scene], i)
	at_entrance = run.is_empty() and has_entrance(last_act) and is_same(d.get("at_entrance"), true)
	memories = _clean_memories(_entrances[ACTS[last_act].scene] if at_entrance else run.get("memories"), last_act)


## Forget everything (tests; not offered in the menu).
func reset() -> void:
	last_scouted.clear()
	last_interview = ""
	last_epilogue = {}
	way = {}
	road = {}
	approach = {}
	memories.clear()
	_entrances.clear()
	at_entrance = false
	reached = 1
	last_act = 0
	finished = false
	archive.clear()
	archive_bookmark = ""
	archive_by_date = false
	archive_tab = 0
	_reunion_photo = false
	_reunion_meadow = false
	_first_print = null
	_first_print_profile = ""
	_first_inscription = -1
	_tape_order.clear()
	_tape_profile = ""
	settings = DEFAULT_SETTINGS.duplicate(true)
	run = {}
	_other_runs.clear()
	Controls.apply_keys({})


static func _is_num(v: Variant) -> bool:
	return (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and is_finite(float(v))


static func _is_bool(v: Variant) -> bool:
	return typeof(v) == TYPE_BOOL


## A progress file reduced to fields this build understands, each of the type
## it must be. A bad value is left out (`dropped` names it) and the default
## stands. Never raises: a cut-off file, a string where a number belongs, a
## future version's extra keys. `dropped` is filled by the caller; this
## function does not keep one of its own.
static func sanitize(d: Dictionary, dropped: Array) -> Dictionary:
	var out := {
		"reached": 1, "last_act": 0, "finished": false,
		"archive": [] as Array[String],
		"settings": DEFAULT_SETTINGS.duplicate(true),
		"run": {},
	}
	if _is_num(d.get("reached")):
		out["reached"] = clampi(int(d["reached"]), 1, ACTS.size())
	elif d.has("reached"):
		dropped.append("reached")
	var reached_now := int(out["reached"])
	if _is_num(d.get("last_act")):
		out["last_act"] = clampi(int(d["last_act"]), 0, reached_now - 1)
	elif d.has("last_act"):
		dropped.append("last_act")
	if _is_bool(d.get("finished")):
		out["finished"] = d["finished"]
	elif d.has("finished"):
		dropped.append("finished")
	out["archive"] = _clean_archive(d.get("archive"), dropped)
	out["epilogue"] = _clean_epilogue(d.get("epilogue"), out.archive) if out.finished else {}
	out["settings"] = _clean_settings(d.get("settings"), dropped)
	out["run"] = _clean_run(d.get("run"), dropped)
	out["other_runs"] = _clean_other_runs(d.get("other_runs"), out.run, dropped)
	out["album"] = _clean_album(d.get("album"), out.archive)
	return out


static func _clean_album(raw: Variant, found: Array) -> Dictionary:
	var clean := {"bookmark": "", "by_date": false, "tab": 0, "reunion_photo": false, "reunion_meadow": false}
	if typeof(raw) != TYPE_DICTIONARY:
		return clean
	clean.reunion_photo = is_same(raw.get("reunion_photo"), true)
	clean.reunion_meadow = clean.reunion_photo and is_same(raw.get("reunion_meadow"), true)
	if _is_bool(raw.get("by_date")):
		clean.by_date = raw.by_date
	var id: Variant = raw.get("bookmark")
	if typeof(id) == TYPE_STRING and _can_bookmark(id, found):
		clean.bookmark = id
		if _is_num(raw.get("tab")) and float(raw.tab) in [0.0, 1.0, 2.0]:
			clean.tab = int(raw.tab)
	return clean


static func _clean_other_runs(raw: Variant, active: Dictionary, dropped: Array) -> Dictionary:
	var out := {}
	if raw == null:
		return out
	if typeof(raw) != TYPE_DICTIONARY:
		dropped.append("other_runs")
		return out
	# Never take a scene path from a slot key. Ignore an invalid slot on its
	# own, preserving the active checkpoint and all other valid scenes.
	for act in ACTS:
		var path := str(act.scene)
		if not raw.has(path) or active.get("scene", "") == path:
			continue
		var slot := _clean_run(raw[path], dropped)
		if slot.get("scene", "") == path:
			out[path] = slot
		else:
			dropped.append("other_runs." + path.get_file())
	return out


static func _clean_archive(raw: Variant, dropped: Array) -> Array[String]:
	var out: Array[String] = []
	if raw == null:
		return out
	if typeof(raw) != TYPE_ARRAY:
		dropped.append("archive")
		return out
	for id in raw:
		if typeof(id) == TYPE_STRING:
			if not out.has(id):
				out.append(id)
		else:
			dropped.append("archive.item")
	return out


static func _clean_settings(raw: Variant, dropped: Array) -> Dictionary:
	var out := DEFAULT_SETTINGS.duplicate(true)
	if raw == null:
		return out
	if typeof(raw) != TYPE_DICTIONARY:
		dropped.append("settings")
		return out
	var s: Dictionary = raw
	if _is_num(s.get("mouse_sensitivity")):
		out["mouse_sensitivity"] = clampf(float(s["mouse_sensitivity"]), 0.2, 3.0)
	elif s.has("mouse_sensitivity"):
		dropped.append("settings.mouse_sensitivity")
	if _is_num(s.get("volume")):
		out["volume"] = clampf(float(s["volume"]), 0.0, 1.0)
	elif s.has("volume"):
		dropped.append("settings.volume")
	if _is_num(s.get("brightness")):
		out["brightness"] = clampf(float(s["brightness"]), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	elif s.has("brightness"):
		dropped.append("settings.brightness")
	if _is_num(s.get("sound_delay_ms")):
		out["sound_delay_ms"] = clampf(float(s["sound_delay_ms"]), 0.0, SOUND_DELAY_MAX_MS)
	elif s.has("sound_delay_ms"):
		dropped.append("settings.sound_delay_ms")
	if _is_num(s.get("fov")):
		out["fov"] = clampf(float(s["fov"]), FOV_MIN, FOV_MAX)
	elif s.has("fov"):
		dropped.append("settings.fov")
	if _is_num(s.get("world_volume")):
		out["world_volume"] = clampf(float(s["world_volume"]), 0.0, 1.0)
	elif s.has("world_volume"):
		dropped.append("settings.world_volume")
	if _is_num(s.get("music_volume")):
		out["music_volume"] = clampf(float(s["music_volume"]), 0.0, 1.0)
	elif s.has("music_volume"):
		dropped.append("settings.music_volume")
	if _valid_quality(s.get("graphics_quality")):
		out["graphics_quality"] = int(s["graphics_quality"])
	elif s.has("graphics_quality"):
		dropped.append("settings.graphics_quality")
	for key in DEFAULT_SETTINGS:
		if typeof(DEFAULT_SETTINGS[key]) != TYPE_BOOL:
			continue
		if _is_bool(s.get(key)):
			out[key] = s[key]
		elif s.has(key):
			dropped.append("settings." + key)
	out["keys"] = _clean_keys(s.get("keys"), dropped)
	return out


static func _clean_keys(raw: Variant, dropped: Array) -> Dictionary:
	if raw == null:
		return {}
	if typeof(raw) != TYPE_DICTIONARY:
		dropped.append("settings.keys")
		return {}
	var out := {}
	for action in raw:
		var name := str(action)
		var known := false
		for row in Controls.ACTIONS:
			if row[0] == name:
				known = true
				break
		if not known:
			dropped.append("settings.keys." + name)
			continue
		if not _is_num(raw[action]):
			dropped.append("settings.keys." + name)
			continue
		out[name] = int(raw[action])
	return out


## A bad scene, a bad item path, or a checkpoint that is not an object: no
## mid-act resume. The rest of the progress stays.
static func _clean_run(raw: Variant, dropped: Array) -> Dictionary:
	if raw == null:
		return {}
	if typeof(raw) != TYPE_DICTIONARY:
		dropped.append("run")
		return {}
	if (raw as Dictionary).is_empty():
		return {}
	var scene: Variant = (raw as Dictionary).get("scene", "")
	if typeof(scene) != TYPE_STRING or _act_of(str(scene)) < 0:
		dropped.append("run.scene")
		return {}
	if not _is_num(raw.get("schema")) or float(raw["schema"]) != 1.0:
		dropped.append("run.schema")
		return {}
	var cp = (raw as Dictionary).get("checkpoint", {})
	if typeof(cp) != TYPE_DICTIONARY:
		dropped.append("run.checkpoint")
		return {}
	var cleaned: Variant = _clean_checkpoint(cp, dropped)
	if cleaned == null:
		return {}
	var story = (raw as Dictionary).get("story", {})
	if typeof(story) != TYPE_DICTIONARY:
		dropped.append("run.story")
		story = {}
	var echo = (raw as Dictionary).get("echo", {})
	if typeof(echo) != TYPE_DICTIONARY:
		dropped.append("run.echo")
		echo = {}
	var state := _clean_story(story, dropped)
	var act := _act_of(str(scene))
	if not _valid_place(act, cleaned, state):
		dropped.append("run.place")
		return {}
	var mill: bool = state.scouted.has("MillRadio")
	var intercept: bool = state.scouted.has("Intercept")
	if state.scouted.has("Waybill") or state.scouted.has("Route") or mill or intercept:
		var order := released_order(state) if act == 2 else ""
		state.scouted = state.scouted.filter(func(id: String) -> bool: return id not in ["Waybill", "Route", "MillRadio", "Intercept"])
		if not order.is_empty():
			var passes := PassRules.load_data()
			if PassRules.is_valid(PassRules.find(passes, state.get("pass", "")), passes):
				state.scouted.append(order)
				if mill and order == "Route":
					state.scouted.append("MillRadio")
				if intercept and order == "Route":
					state.scouted.append("Intercept")
	if act == 2 and state.stage == "RELEASED":
		if state.get("saw_leaf") == true and story.get("leaf_reply") in ["kept","told","quiet"]:
			state["leaf_reply"] = story.leaf_reply
		var note := interview_id(story.get("interview"), state.scouted)
		if not note.is_empty():
			state["interview"] = note
	var cleaned_run := {
		"scene": str(scene),
		"schema": int((raw as Dictionary)["schema"]),
		"checkpoint": cleaned,
		"story": state,
		"memories": _clean_memories(raw.get("memories"), _act_of(str(scene))),
		"echo": _clean_echo(echo, dropped),
		"saved_at": int((raw as Dictionary)["saved_at"]) if _is_num((raw as Dictionary).get("saved_at")) else 0,
	}
	if act==0 and raw.get("village_days") is Array:
		cleaned_run.village_days = EARLY_EVENTS.filter(func(id): return id in raw.village_days)
	return cleaned_run


static func _valid_place(act: int, cp: Dictionary, state: Dictionary) -> bool:
	var i := int(cp.index)
	var marker := str(cp.marker)
	if act == 0:
		return i == -1 and marker == "" and state.get("beat", "") == "ESCAPE"
	if act == 1:
		var road := ["Village", "Field", "Camp"]
		return i >= 0 and i < road.size() and marker == road[i]
	var stage := str(state.get("stage", ""))
	var places := {"DUGOUT":"Start", "ROAD":"Start", "GARRISON":"Garrison",
			"INTERROGATION":"Checkpoint", "RELEASED":"Released"}
	if act != 2 or i != -1 or places.get(stage, "") != marker or marker == "":
		return false
	var pass_id := str(state.get("pass", ""))
	if pass_id == "":
		return stage in ["INTERROGATION", "RELEASED"]
	if stage == "GARRISON":
		var data := PassRules.load_data()
		return PassRules.is_valid(PassRules.find(data, pass_id), data)
	return pass_id in ["pass_a", "pass_b", "pass_c", "pass_d"]


static func _clean_checkpoint(cp: Dictionary, dropped: Array) -> Variant:
	if not _is_num(cp.get("index")) or float(cp.index) != floorf(float(cp.index)):
		dropped.append("run.checkpoint.index")
		return null
	var index := int(cp.get("index", -1))
	if index < -1:
		dropped.append("run.checkpoint.index")
		return null
	var items: Array = []
	var raw_items = cp.get("items", [])
	if typeof(raw_items) != TYPE_ARRAY:
		dropped.append("run.checkpoint.items")
		return null
	var paths := {}
	var dir := DirAccess.open(ITEMS_DIR)
	if dir != null:
		for f in dir.get_files():
			var file := f.trim_suffix(".remap")
			if file.get_extension() == "tres":
				paths[ITEMS_DIR.path_join(file)] = true
	for entry in raw_items:
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() < 2:
			dropped.append("run.checkpoint.items")
			return null
		if typeof(entry[0]) != TYPE_STRING or not paths.has(entry[0]) or not _is_num(entry[1]):
			dropped.append("run.checkpoint.items")
			return null
		var path := str(entry[0])
		paths.erase(path)
		if float(entry[1]) < 1 or float(entry[1]) > 64 or float(entry[1]) != floorf(float(entry[1])):
			dropped.append("run.checkpoint.items")
			return null
		items.append([path, int(entry[1])])
	var documents: Array[String] = []
	for id in _string_list(cp.get("documents", []), "run.checkpoint.documents", dropped):
		documents.append(id)
	var taken: Array[String] = []
	for id in _string_list(cp.get("taken", []), "run.checkpoint.taken", dropped):
		taken.append(id)
	var marker := str(cp.get("marker", "")) if typeof(cp.get("marker", "")) == TYPE_STRING else ""
	if cp.has("marker") and typeof(cp.get("marker")) != TYPE_STRING:
		dropped.append("run.checkpoint.marker")
		return null
	var hunger := 0.0
	if _is_num(cp.get("hunger")):
		hunger = clampf(float(cp["hunger"]), 0.0, 1.0)
	elif cp.has("hunger"):
		dropped.append("run.checkpoint.hunger")
	var bleeding := false
	if _is_bool(cp.get("bleeding")):
		bleeding = cp["bleeding"]
	elif cp.has("bleeding"):
		dropped.append("run.checkpoint.bleeding")
	var bled := 0.0
	if _is_num(cp.get("bled_for")):
		bled = maxf(float(cp["bled_for"]), 0.0)
	elif cp.has("bled_for"):
		dropped.append("run.checkpoint.bled_for")
	return {
		"index": index, "marker": marker, "items": items, "documents": documents, "taken": taken,
		"hunger": hunger, "bleeding": bleeding, "bled_for": bled,
	}


static func _clean_story(story: Dictionary, dropped: Array) -> Dictionary:
	var out := {}
	if typeof(story.get("stage", "")) == TYPE_STRING:
		out["stage"] = story.get("stage", "")
	elif story.has("stage"):
		dropped.append("run.story.stage")
	if typeof(story.get("beat", "")) == TYPE_STRING:
		out["beat"] = story.get("beat", "")
	elif story.has("beat"):
		dropped.append("run.story.beat")
	if typeof(story.get("pass", "")) == TYPE_STRING:
		out["pass"] = story.get("pass", "")
	elif story.has("pass"):
		dropped.append("run.story.pass")
	if _is_num(story.get("suspicion")):
		out["suspicion"] = clampf(float(story["suspicion"]), 0.0, 1.0)
	elif story.has("suspicion"):
		dropped.append("run.story.suspicion")
	out["scouted"] = _string_list(story.get("scouted", []), "run.story.scouted", dropped)
	for field in ["saw_return", "saw_fire", "saw_column", "saw_crossroads", "saw_toy",
			"saw_captives", "gave_bread", "saw_share", "heard_family", "revealed", "street_damage", "heard_seven",
			"dispatch_delivered", "took_cloth", "saw_leaf"]:
		if _is_bool(story.get(field)):
			out[field] = story[field]
	return out


static func _clean_echo(echo: Dictionary, dropped: Array) -> Dictionary:
	var out := {"scene": "", "keys": [] as Array[String], "cool": 0.0, "since": -1.0}
	if typeof(echo.get("scene", "")) == TYPE_STRING:
		out["scene"] = echo.get("scene", "")
	elif echo.has("scene"):
		dropped.append("run.echo.scene")
	out["keys"] = _string_list(echo.get("keys", []), "run.echo.keys", dropped)
	if _is_num(echo.get("cool")):
		out["cool"] = maxf(float(echo["cool"]), 0.0)
	elif echo.has("cool"):
		dropped.append("run.echo.cool")
	if _is_num(echo.get("since")):
		out["since"] = float(echo["since"])
	elif echo.has("since"):
		dropped.append("run.echo.since")
	return out


static func _string_list(raw: Variant, field: String, dropped: Array) -> Array[String]:
	var out: Array[String] = []
	if raw == null:
		return out
	if typeof(raw) != TYPE_ARRAY:
		dropped.append(field)
		return out
	for id in raw:
		if typeof(id) == TYPE_STRING:
			out.append(id)
		else:
			dropped.append(field)
	return out


static func _act_of(scene_path: String) -> int:
	for i in ACTS.size():
		if ACTS[i].scene == scene_path:
			return i
	return -1


## Remember a mid-act checkpoint. Enemies are not part of it: a reload
## starts them on their rounds again.
func save_run(scene_path: String, schema: int, checkpoint: Dictionary, story_state: Dictionary, echo: Dictionary) -> void:
	var prior: Array = run.get("village_days",[]) if run.get("scene","")==scene_path else []
	_other_runs.erase(scene_path)
	_entrances.erase(scene_path)
	at_entrance = false
	run = {
		"scene": scene_path,
		"memories": memories.duplicate(),
		"schema": schema,
		"checkpoint": checkpoint.duplicate(true),
		"story": story_state.duplicate(true),
		"echo": echo.duplicate(true),
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	if scene_path==ACTS[0].scene:
		if way.get("leg",-1)==10:
			run.village_days = way_tags(way)
		elif not prior.is_empty():
			run.village_days = prior.duplicate()
	save()


func clear_run() -> void:
	if run.is_empty():
		return
	run = {}
	at_entrance = last_act > 0
	if at_entrance:
		_entrances[ACTS[last_act].scene] = memories.duplicate()
	save()


func _store_current_run() -> void:
	var scene := str(run.get("scene", ""))
	if _act_of(scene) >= 0:
		_other_runs[scene] = run
	run = {}


## Called only after SceneTree accepted a fresh start. act_started() saves
## the switch when the level enters the tree.
func start_fresh(i: int) -> void:
	if not is_open(i):
		return
	memories.clear()
	at_entrance = false
	_store_current_run()
	_other_runs.erase(ACTS[i].scene)
	_entrances.erase(ACTS[i].scene)
	if i == 0:
		way = {}
	elif i == 1:
		road = {}
	elif i == 2:
		approach = {}


func _checkpoint_for(i: int) -> Dictionary:
	if not is_open(i):
		return {}
	var path := str(ACTS[i].scene)
	return run if run.get("scene", "") == path else _other_runs.get(path, {})


func has_checkpoint(i: int) -> bool:
	return not _checkpoint_for(i).is_empty()


func has_resumable_run() -> bool:
	return not run.is_empty() and _act_of(str(run.get("scene", ""))) == last_act


## «Продолжить: Акт II. Дорога, поле» when a checkpoint names a place.
func continue_title() -> String:
	if last_act == 0 and not way.is_empty() and not has_checkpoint(0):
		return way_title()
	if last_act==1 and run.is_empty() and not road.is_empty():
		return road_title()
	if last_act==2 and run.is_empty() and not approach.is_empty():
		return approach_title()
	var i := clampi(last_act, 0, maxi(reached - 1, 0))
	return "Продолжить: " + (str(ACTS[i].title) if at_entrance else checkpoint_title(i))


func checkpoint_title(i: int) -> String:
	if not is_open(i):
		return ""
	var saved := _checkpoint_for(i)
	var title := str(ACTS[i].title)
	if saved.is_empty():
		return title
	var cp: Dictionary = saved.get("checkpoint", {})
	var place := str(PLACE_RU.get(str(cp.get("marker", "")), ""))
	if place == "блокпост":
		place = "допрос"
	if place == "":
		var story_d: Dictionary = saved.get("story", {})
		place = str({
			"DUGOUT": "землянка", "ROAD": "дорога", "CHECKPOINT": "блокпост",
			"GARRISON": "гарнизон", "INTERROGATION": "допрос", "RELEASED": "лес",
		}.get(str(story_d.get("stage", "")), ""))
		if place == "" and str(story_d.get("beat", "")) == "ESCAPE":
			place = "после обыска"
	return title if place == "" else "%s, %s" % [title, place]


## Put the checkpoint into the statics a level reads, and return its scene.
## Does not change the scene. Called after resume_checkpoint() accepted the switch.
func prepare_resume() -> String:
	if not has_resumable_run():
		return ""
	memories = _clean_memories(run.get("memories"), last_act)
	at_entrance = false
	var scene_path := str(run.get("scene", ""))
	var cp: Dictionary = (run.get("checkpoint", {}) as Dictionary).duplicate(true)
	cp["scene"] = scene_path
	cp["from_disk"] = true
	LevelBase._checkpoint = cp
	LevelBase._resume_after_intro = true
	LevelBase._retry_opening = false
	var echo = run.get("echo", {})
	if typeof(echo) == TYPE_DICTIONARY:
		TraumaEcho.import_state(echo)
	return scene_path


func resume_checkpoint(i: int) -> Error:
	var selected := _checkpoint_for(i)
	if selected.is_empty():
		return ERR_DOES_NOT_EXIST
	# SceneTree loads the next scene before detaching the menu, and calls
	# _ready on the next frame. On failure keep both the profile and statics.
	var err := get_tree().change_scene_to_file(ACTS[i].scene)
	if err != OK:
		return err
	_store_current_run()
	run = selected
	_other_runs.erase(ACTS[i].scene)
	last_act = i
	reached = maxi(reached, i + 1)
	prepare_resume()
	return OK


func _on_document_collected(id: String) -> void:
	if not archive.has(id):
		archive.append(id)
		save()


func way_title() -> String:
	if way.leg == 10:
		return "Продолжить · Обыск в избе"
	return ("Продолжить · До войны  %d/3" % (way.leg+1) if way.leg < 3
			else "Продолжить · Деревня  %d/7" % (way.leg-2))


func road_title() -> String:
	if road.leg == 8:
		return "Продолжить · Ночная дорога"
	return "Продолжить · Дорога  %d/8" % (road.leg+1)


func remember_road() -> void:
	if road.get("leg",-1)!=8:
		return
	# Freeze the memories into the native field save. Older checkpoints
	# keep their own choices even when another journey has been started.
	for event in PATH_EVENTS:
		memories.erase(event)
	for pair in [[2,"path_letter","path_hand"],[7,"path_ribbon","path_height"]]:
		var digit: String = road.choices[pair[0]]
		if digit!="-":
			memories.append(pair[1+int(digit)])
	if road.scraps[2]=="1":
		memories.append("path_ticket")


func approach_title() -> String:
	if approach.leg==9:
		return "Продолжить · Гарнизон"
	return "Продолжить · Отряд  %d/9" % (approach.leg+1)


func remember_approach() -> void:
	if approach.get("leg",-1)!=9:
		return
	for event in WOOD_EVENTS:
		memories.erase(event)
	for pair in [[6,"wood_home","wood_alive"],[8,"wood_road","wood_children"]]:
		var digit: String = approach.choices[pair[0]]
		if digit!="-":
			memories.append(pair[1+int(digit)])
	if approach.scraps[2]=="1" and approach.seen.contains("1"):
		memories.append("wood_glass")
	if approach.recall=="111":
		memories.append("wood_recalled")


## An absent identity is the released 109/earlier positional layout. The
## optional marker lets future builds distinguish a migrated route from a
## similarly shaped but reordered one. Unknown values are not guessed.
static func route_layout_matches(value: Variant, key: String) -> bool:
	return value is Dictionary and ROUTE_LAYOUTS.has(key) and (
		not value.has(ROUTE_LAYOUT_FIELD) or
		is_same(value[ROUTE_LAYOUT_FIELD], ROUTE_LAYOUTS[key]))


## Stable step keys are the original, unique clip IDs of the primary branch.
## A completed route uses a distinct terminal key. We never guess by proximity.
static var _route_episodes_cache := {}


static func route_episodes(key: String) -> Array:
	if not ROUTE_BOOKS.has(key):
		return []
	if not _route_episodes_cache.has(key):
		var book: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/" + ROUTE_BOOKS[key] + ".json"))
		_route_episodes_cache[key] = book.get("episodes", []) if book is Dictionary else []
	return _route_episodes_cache[key]


static func checkpoint_id(state: Dictionary, episodes: Array) -> String:
	var leg := int(state.get("leg", -1))
	var step := int(state.get("step", -1))
	if leg == episodes.size() and step == 0 and not episodes.is_empty():
		return "@complete"
	if leg < 0 or leg >= episodes.size() or step < 0 or step >= episodes[leg].steps.size():
		return ""
	return str(episodes[leg].steps[step].get("clip", ""))


## The chapter index still owns its choices/scraps. Only a uniquely located
## step inside that SAME chapter can be mapped; never transfer choices to
## another episode or treat a removed step as a completed one.
static func resolve_checkpoint(state: Dictionary, episodes: Array) -> Dictionary:
	if not state.has(CHECKPOINT_FIELD):
		return state.duplicate(true) # released position-only profiles
	var marker: Variant = state[CHECKPOINT_FIELD]
	if not marker is String or marker.is_empty() or episodes.is_empty():
		return {}
	if typeof(state.get("leg")) not in [TYPE_INT, TYPE_FLOAT] or typeof(state.get("step")) not in [TYPE_INT, TYPE_FLOAT]:
		return {}
	if int(state.leg) != state.leg or int(state.step) != state.step or state.step < 0:
		return {}
	var leg := int(state.leg)
	var result := state.duplicate(true)
	if marker == "@complete":
		return result if leg == episodes.size() and state.step == 0 else {}
	if leg < 0 or leg >= episodes.size():
		return {}
	var found := -1
	for chapter in episodes.size():
		var steps: Array = episodes[chapter].steps
		for i in steps.size():
			if steps[i].get("clip") != marker:
				continue
			if chapter != leg or found != -1:
				return {}
			found = i
	if found < 0 or (state.get("done", false) == true and found != int(state.step)):
		return {}
	result.step = found
	return result


static func route_for_disk(state: Dictionary, key: String) -> Dictionary:
	if state.is_empty() or not route_layout_matches(state, key):
		return state.duplicate(true)
	var stamped := state.duplicate(true)
	stamped[ROUTE_LAYOUT_FIELD] = ROUTE_LAYOUTS[key]
	var marker := checkpoint_id(state, route_episodes(key))
	if not marker.is_empty():
		stamped[CHECKPOINT_FIELD] = marker
	return stamped


static func incompatible_routes(profile: Dictionary) -> Array[String]:
	var invalid: Array[String] = []
	for key in ["way", "road", "approach"]:
		var value: Variant = profile.get(key)
		if value is Dictionary and not value.is_empty():
			if not route_layout_matches(value, key) or (value.has(CHECKPOINT_FIELD) and clean_way(value, key != "way", key == "approach").is_empty()):
				invalid.append(key)
	return invalid


static func clean_way(value: Variant, forest := false, third := false) -> Dictionary:
	var route_key := "approach" if third else ("road" if forest else "way")
	if not route_layout_matches(value, route_key) or not value.has_all(["leg","step","seed","choices","scraps"]):
		return {}
	if value.has(CHECKPOINT_FIELD):
		value = resolve_checkpoint(value, route_episodes(route_key))
		if value.is_empty():
			return {}
	for key in ["leg","step","seed"]:
		if typeof(value[key]) not in [TYPE_FLOAT,TYPE_INT] or value[key]<0 or value[key]>2147483647 or value[key]!=int(value[key]):
			return {}
	var n := int(value.leg)
	var episodes := route_episodes(route_key)
	var count := episodes.size()
	if count != (9 if third else (8 if forest else 10)) or n > count:
		return {} # episode-level decisions still use the released order
	var stops: int = 1 if n == count else episodes[n].steps.size()
	if value.step >= stops:
		return {}
	for key in ["choices","scraps"]:
		if not value[key] is String or value[key].length()!=count:
			return {}
		for digit in value[key]:
			if digit not in ["0","1","-"]:
				return {}
	var clean := {"leg":n,"step":int(value.step),"seed":int(value.seed),
		"choices":str(value.choices),"scraps":str(value.scraps)}
	if value.has("listened"):
		var heard: Variant = value.listened
		if not heard is String or heard.length()!=count:
			return {}
		for i in count:
			if heard[i] not in ["-","0","1"] or (i>n and heard[i]!="-"):
				return {}
		clean.listened = heard
	if third:
		for key in ["recall","seen"]:
			var flags = value.get(key)
			if not flags is String or flags.length()!=(3 if key=="recall" else 7):
				return {}
			for flag in flags:
				if flag not in ["-","0","1"]:
					return {}
			clean[key] = flags
		if value.has("question_set"):
			var pages: Variant = value.question_set
			if not pages is String or pages.length()!=3:
				return {}
			for i in 3:
				if pages[i] not in ["-","+"] or pages[i]=="+" and clean.recall[i]=="-":
					return {}
			clean.question_set = pages
	if n<count:
		# A skipped prologue can be a prefix of up to three answers.
		# After that, all previous chapters of this act must be resolved.
		var choices_at: Array[int] = []
		for episode in episodes:
			var choice_at := -1
			for pos in episode.steps.size():
				var step: Dictionary = episode.steps[pos]
				if step.has("options"):
					if choice_at != -1:
						return {}
					choice_at = pos
			if choice_at == -1:
				return {}
			choices_at.append(choice_at)
		for i in count:
			if not forest and n>=3 and i<3:
				if i>0 and clean.choices[i-1]=="-" and clean.choices[i]!="-":
					return {}
				continue
			# The tracks puzzle opens on the same step as the choice.
			# Old saves after cancelling it can already contain that answer.
			if not forest and n==5 and i==5 and clean.step==choices_at[5]:
				continue
			var answered: bool = i<n or i==n and clean.step>choices_at[i]
			if answered!=(clean.choices[i]!="-"):
				return {}
	if n<count and clean.step==stops-1 and value.get("done",false)==true:
		clean.done = true
	return clean


static func way_tags(progress: Dictionary) -> Array[String]:
	var tags: Array[String] = []
	if progress.choices[2] != "-":
		tags.append("way_beats" if progress.choices[2]=="0" else "way_board")
	if progress.choices[9] != "-":
		tags.append("way_book" if progress.choices[9]=="0" else "way_fedya")
	if progress.scraps[7]=="1":
		tags.append("way_doll")
	if progress.choices[3]=="0":
		tags.append("way_field")
	return tags
