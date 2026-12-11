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
## The format of progress.json (its "version"; migrate()). 0 - the files before
## 27.11.2026, without the key. 2 - a mid-act checkpoint (`run`) and the
## checks that a bad value cannot change the type of a field (sanitize()).
const FORMAT_VERSION := 3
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
const DEFAULT_SETTINGS := {"mouse_sensitivity": 1.0, "volume": 0.8, "fullscreen": false, "keys": {},
		"brightness": 1.0, "brightness_checked": false, "sound_delay_ms": 0,
		"fov": 75.0, "world_volume": 1.0, "invert_y": false, "crouch_toggle": false, "vibration": true,
		"reduce_motion": false, "heart_double": false, "strong_items": false, "text_scale": 1.0, "voice_volume": 1.0, "sfx_volume": 1.0, "breath_toggle": false, "answer_time_scale": 1.0, "subtitle_plate": false, "telemetry": false, "no_flash": false, "content": "as_is"}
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
## «Размер текста» and «Время на ответ» (ComfortPanel). Anything else in the
## file reads as the first of these, which is the game as it was.
const TEXT_SCALES: Array[float] = [1.0, 1.25, 1.5]
const ANSWER_SCALES: Array[float] = [1.0, 1.5, 2.0]
const CONTENT_MODES: Array[String] = ["as_is", "soften", "skip"]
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
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
## The mid-act checkpoint on disk (scene, schema, checkpoint, story, echo).
## Empty: «Продолжить» starts the act from its beginning.
var run: Dictionary = {}
## Choice flags (assets/data/story/flags.json). Kept when an act ends, so the
## epilogue can read them. A new game clears them.
var flags: Dictionary = {}
## Which file the last load_progress() read: "" (none - a new game), the file
## itself, or its .tmp or .bak (tests).
var loaded_from := ""
## Why the progress is not written this run ("" - it is): the file is of a newer
## format, or an unreadable file could not be put aside.
var _no_save := ""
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
	_log_frames()
	log_line("quit")
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_log_frames()
		log_line("quit (window closed)")


func act_index(scene_path: String) -> int:
	for i in ACTS.size():
		if ACTS[i].scene == scene_path:
			return i
	return -1


## A level has started: open it, remember it for "Продолжить".
func act_started(scene_path: String) -> void:
	act_reached(scene_path)


## The act is open and "Продолжить" leads to it (also called by the dream
## between acts for the act after it). Not an act - nothing happens.
func act_reached(scene_path: String) -> void:
	var i := act_index(scene_path)
	if i < 0:
		return
	last_act = i
	reached = maxi(reached, i + 1)
	save()


func game_finished() -> void:
	finished = true
	reached = ACTS.size()
	run = {}
	save()


func is_open(i: int) -> bool:
	return i >= 0 and i < reached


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
	Sfx.set_group_volume("voice", voice_volume())
	Sfx.set_group_volume("sfx", sfx_volume())
	RenderingServer.global_shader_parameter_set("g_strong_items", 1.0 if flag("strong_items") else 0.0)
	RenderingServer.global_shader_parameter_set("g_no_flash", 1.0 if flag("no_flash") else 0.0)
	if not flag("heart_double"):
		RenderingServer.global_shader_parameter_set("g_beat_dim", 0.0)
	if not flag("vibration"):
		_stop_rumble()
	if DisplayServer.get_name() != "headless":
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


## «Речь» and «Эффекты»: the Voice and Sfx buses, which still feed World
## (so «Громкость окружения» ducks them too). 1 — as the mix was.
func voice_volume() -> float:
	return clampf(_num_or(settings.get("voice_volume"), 1.0), 0.0, 1.0)


func sfx_volume() -> float:
	return clampf(_num_or(settings.get("sfx_volume"), 1.0), 0.0, 1.0)


## «Размер текста»: one of TEXT_SCALES. 1 — the sizes the screens were built with.
func text_scale() -> float:
	return _one_of(_num_or(settings.get("text_scale"), 1.0), TEXT_SCALES, 1.0)


## «Время на ответ» at the interrogation: one of ANSWER_SCALES. 1 — the times in the data.
func answer_time_scale() -> float:
	return _one_of(_num_or(settings.get("answer_time_scale"), 1.0), ANSWER_SCALES, 1.0)


static func _num_or(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
		return float(v)
	return fallback


static func _one_of(v: float, options: Array, fallback: float) -> float:
	for o in options:
		if is_equal_approx(v, float(o)):
			return float(o)
	return fallback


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


## «Содержание»: as_is (the game as it was), soften, skip.
func content_mode() -> String:
	var v := str(settings.get("content", "as_is"))
	return v if CONTENT_MODES.has(v) else "as_is"


func story_flags() -> Dictionary:
	return Story.merged(flags)


func set_story_flag(id: String, value: Variant) -> bool:
	if not Story.accepts(id, value):
		push_error("GameState: story flag %s rejected" % id)
		return false
	flags[id] = Story._coerce(value, Story.catalog()[id])
	save()
	return true


func add_story_count(id: String, n: int) -> void:
	set_story_flag(id, int(story_flag(id)) + n)


func story_flag(id: String) -> Variant:
	return story_flags().get(id, null)


## Drop flags of this act and the ones after it (0 = Act I). A new game
## drops the document count too.
func clear_flags_from(act_index: int) -> void:
	var next := {}
	for id in flags:
		var name := str(id)
		var drop := false
		if name.begins_with("act") and name.length() > 3 and name.substr(3, 1).is_valid_int():
			drop = name.substr(3, 1).to_int() >= act_index + 1
		elif act_index <= 0 and name.begins_with("game."):
			drop = true
		if not drop:
			next[id] = flags[id]
	flags = next
	save()


## The place he hid, only while the izba is being searched.
func note_hide(spot_id: String) -> void:
	if spot_id == "":
		return
	var tree := get_tree()
	if tree == null:
		return
	var inv := tree.get_first_node_in_group("invasion")
	if inv == null or not ("beat" in inv):
		return
	var b := int(inv.beat)
	if b < int(InvasionSequence.Beat.KNOCK) or b > int(InvasionSequence.Beat.SEARCH):
		return
	set_story_flag("act1.hide_spot", spot_id)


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


## Renders and headless runs neither write the player's real progress nor put it aside.
func _real_file_kept() -> bool:
	return save_path == SAVE_PATH and Player.is_scripted_run()


## Written whole to <file>.tmp and checked, then the old file becomes <file>.bak and
## the new one takes its place: a write cut short leaves the last good progress.
func save() -> void:
	if _real_file_kept() or _no_save != "":
		return
	var text := JSON.stringify({
		"version": FORMAT_VERSION, "reached": reached, "last_act": last_act, "finished": finished,
		"archive": archive, "settings": settings, "run": run, "story": _story_of(run),
		"flags": flags,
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
## older file is kept. 2 -> 3 (11.12.2026): choice `flags`. A block already
## there is kept.
static func migrate(d: Dictionary, version: int) -> Dictionary:
	var out := d.duplicate(true)
	if version < 2:
		if typeof(out.get("run")) != TYPE_DICTIONARY:
			out["run"] = {}
		var story = out.get("story")
		if typeof(story) != TYPE_DICTIONARY:
			out["story"] = _story_of(out.get("run", {}))
	if version < 3:
		if typeof(out.get("flags")) != TYPE_DICTIONARY:
			out["flags"] = {}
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
	settings = clean["settings"]
	run = clean["run"]
	flags = clean["flags"]


## Forget everything (tests; not offered in the menu).
func reset() -> void:
	reached = 1
	last_act = 0
	finished = false
	archive.clear()
	settings = DEFAULT_SETTINGS.duplicate(true)
	run = {}
	flags = {}
	Controls.apply_keys({})


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT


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
		"flags": {},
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
	out["settings"] = _clean_settings(d.get("settings"), dropped)
	out["run"] = _clean_run(d.get("run"), dropped)
	out["flags"] = Story.clean_flags(d.get("flags"), dropped)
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
	if _is_bool(s.get("fullscreen")):
		out["fullscreen"] = s["fullscreen"]
	elif s.has("fullscreen"):
		dropped.append("settings.fullscreen")
	if _is_num(s.get("brightness")):
		out["brightness"] = clampf(float(s["brightness"]), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	elif s.has("brightness"):
		dropped.append("settings.brightness")
	if _is_bool(s.get("brightness_checked")):
		out["brightness_checked"] = s["brightness_checked"]
	elif s.has("brightness_checked"):
		dropped.append("settings.brightness_checked")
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
	if _is_num(s.get("voice_volume")):
		out["voice_volume"] = clampf(float(s["voice_volume"]), 0.0, 1.0)
	elif s.has("voice_volume"):
		dropped.append("settings.voice_volume")
	if _is_num(s.get("sfx_volume")):
		out["sfx_volume"] = clampf(float(s["sfx_volume"]), 0.0, 1.0)
	elif s.has("sfx_volume"):
		dropped.append("settings.sfx_volume")
	if _is_num(s.get("text_scale")):
		out["text_scale"] = _one_of(float(s["text_scale"]), TEXT_SCALES, 1.0)
		if not is_equal_approx(float(out["text_scale"]), float(s["text_scale"])):
			dropped.append("settings.text_scale")
	elif s.has("text_scale"):
		dropped.append("settings.text_scale")
	if _is_num(s.get("answer_time_scale")):
		out["answer_time_scale"] = _one_of(float(s["answer_time_scale"]), ANSWER_SCALES, 1.0)
		if not is_equal_approx(float(out["answer_time_scale"]), float(s["answer_time_scale"])):
			dropped.append("settings.answer_time_scale")
	elif s.has("answer_time_scale"):
		dropped.append("settings.answer_time_scale")
	if typeof(s.get("content")) == TYPE_STRING and CONTENT_MODES.has(s["content"]):
		out["content"] = s["content"]
	elif s.has("content"):
		dropped.append("settings.content")
	for key in ["invert_y", "crouch_toggle", "vibration", "reduce_motion", "heart_double",
			"strong_items", "breath_toggle", "subtitle_plate", "telemetry", "no_flash"]:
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
	if not _is_num((raw as Dictionary).get("schema")):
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
	return {
		"scene": str(scene),
		"schema": int((raw as Dictionary)["schema"]),
		"checkpoint": cleaned,
		"story": _clean_story(story, dropped),
		"echo": _clean_echo(echo, dropped),
		"saved_at": int((raw as Dictionary)["saved_at"]) if _is_num((raw as Dictionary).get("saved_at")) else 0,
	}


static func _clean_checkpoint(cp: Dictionary, dropped: Array) -> Variant:
	if not _is_num(cp.get("index", -1)):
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
	var prefix := ITEMS_DIR + "/"
	for entry in raw_items:
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() < 2:
			dropped.append("run.checkpoint.items")
			return null
		var path := str(entry[0])
		if not path.begins_with(prefix) or not _is_num(entry[1]) or int(entry[1]) < 0:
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
		marker = ""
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
	run = {
		"scene": scene_path,
		"schema": schema,
		"checkpoint": checkpoint.duplicate(true),
		"story": story_state.duplicate(true),
		"echo": echo.duplicate(true),
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	save()


func clear_run() -> void:
	if run.is_empty():
		return
	run = {}
	save()


func has_resumable_run() -> bool:
	if run.is_empty() or _act_of(str(run.get("scene", ""))) < 0:
		return false
	var cp: Dictionary = run.get("checkpoint", {}) if typeof(run.get("checkpoint")) == TYPE_DICTIONARY else {}
	var story_d: Dictionary = run.get("story", {}) if typeof(run.get("story")) == TYPE_DICTIONARY else {}
	if int(cp.get("index", -1)) >= 0 or str(cp.get("marker", "")) != "":
		return true
	if str(story_d.get("beat", "")) == "ESCAPE":
		return true
	if str(story_d.get("pass", "")) != "":
		return true
	var stage := str(story_d.get("stage", ""))
	return stage != "" and stage != "DUGOUT"


## «Продолжить: Акт II. Дорога, поле» when a checkpoint names a place.
func continue_title() -> String:
	var i := clampi(last_act, 0, maxi(reached - 1, 0))
	if has_resumable_run():
		i = _act_of(str(run.get("scene", "")))
	var title := str(ACTS[i].title)
	if not has_resumable_run():
		return "Продолжить: " + title
	var cp: Dictionary = run.get("checkpoint", {}) if typeof(run.get("checkpoint")) == TYPE_DICTIONARY else {}
	var place := str(PLACE_RU.get(str(cp.get("marker", "")), ""))
	if place == "":
		var story_d: Dictionary = run.get("story", {}) if typeof(run.get("story")) == TYPE_DICTIONARY else {}
		place = str({
			"DUGOUT": "землянка", "ROAD": "дорога", "CHECKPOINT": "блокпост",
			"GARRISON": "гарнизон", "INTERROGATION": "допрос", "RELEASED": "лес",
		}.get(str(story_d.get("stage", "")), ""))
		if place == "" and str(story_d.get("beat", "")) == "ESCAPE":
			place = "после обыска"
	if place == "":
		return "Продолжить: " + title
	return "Продолжить: %s, %s" % [title, place]


## Put the checkpoint into the statics a level reads, and return its scene.
## Does not change the scene: tests look at the statics, resume_run() loads it.
func prepare_resume() -> String:
	if not has_resumable_run():
		return ""
	var scene_path := str(run.get("scene", ""))
	var cp: Dictionary = (run.get("checkpoint", {}) as Dictionary).duplicate(true)
	cp["scene"] = scene_path
	LevelBase._checkpoint = cp
	LevelBase._resume_after_intro = true
	LevelBase._retry_opening = false
	var echo = run.get("echo", {})
	if typeof(echo) == TYPE_DICTIONARY:
		TraumaEcho.import_state(echo)
	var story_d: Dictionary = run.get("story", {}) if typeof(run.get("story")) == TYPE_DICTIONARY else {}
	if scene_path.ends_with("act3_garrison.tscn") and str(story_d.get("stage", "")) == "INTERROGATION":
		var scr = load("res://src/scenes/act3_garrison/act3_garrison.gd")
		if scr != null:
			var remembered: Variant = story_d.get("scouted", [])
			scr._saved = {"suspicion": float(story_d.get("suspicion", 0.15)),
					"pass": str(story_d.get("pass", "")),
					"scouted": remembered if typeof(remembered) == TYPE_ARRAY else []}
	return scene_path


func resume_run() -> void:
	var scene_path := prepare_resume()
	if scene_path == "":
		var i := clampi(last_act, 0, maxi(reached - 1, 0))
		get_tree().change_scene_to_file(ACTS[i].scene)
		return
	get_tree().change_scene_to_file(scene_path)


func _on_document_collected(id: String) -> void:
	if not archive.has(id):
		archive.append(id)
		save()
	if Story.has_flag("game.docs_found"):
		set_story_flag("game.docs_found", archive.size())
