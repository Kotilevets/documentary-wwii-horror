class_name LevelBase
extends Node3D
## Shared level logic: resets the autoloads and sets how the enemies look in
## the act (distortion_floor, illusion_factor), reloads on capture, ends the
## slice in the forest once nobody follows, debug arguments for renders.
## Story levels override _start_story() and _resume_checkpoint().
##
## Debug arguments (after `--` on the command line):
##   --spawn=<Marker name under Spawns>   start position
##   --look=<node path | x,y,z>          turn the player towards a node or a point
##   --panic=<0..1>                       hold panic at least at this level
##                                        (below distortion_floor the enemies
##                                        look the same)
##   --hide=<HideSpot path>               start inside a hiding spot
##   --sepia                              force safe-zone sepia
##   --crouch                             hold the crouch action
##   --freeze-enemies                     enemies stand still (for screenshots)
##   --silent                             no breath sounds from the boy (renders
##                                        of a search seen from a hiding spot)
##   --no-gunfire                         no distant shots (GunfireAmbience.muted)
##   --no-post                            raw frame without post-processing
##   --brightness=<0.7..1.6>              the picture at this brightness (not saved)
##   --open-doc=<document id>             open the inspection view
##   (levels add their own: _debug_arg)

signal slice_finished

## Tests and screenshots start after the opening.
@export var play_intro: bool = true
## First line of the end card.
@export var ending_title: String = "Конец вертикального среза"
## Scene loaded a few seconds after the end card ("" - stay on the card).
@export_file("*.tscn") var next_level: String = ""
## Checkpoint across a reload after capture (see _resume_checkpoint()).
static var _resume_after_intro := false
## A reload after a capture in the opening, not at a checkpoint, starts the
## opening again from its turn rather than from its quiet beginning (see
## _retries_opening(); Act I: from the flare).
static var _retry_opening := false
## Checkpoints on the way: names of Spawns markers in the order the boy
## reaches them. Coming within checkpoint_radius of the next one while
## nobody is after him saves it; capture or a mine then brings him back
## there, with the satchel as it was and the things he took gone from the
## world. "Начать акт заново" and a new start clear it.
@export var checkpoints: Array[String] = []
## Bumped when a checkpoint's meaning changes: an older `run` of this scene
## is ignored and the act starts from its beginning.
@export var checkpoint_schema: int = 1
@export var checkpoint_radius: float = 4.5
## Saved on crossing the checkpoint's line across the strip (crossed()),
## wherever he crosses it, not only within checkpoint_radius; he still comes
## back to the marker itself. Act II (docs/ARCHITECTURE.md, Act II).
@export var checkpoint_lines := false
## Wind outside (AmbienceBed); the dream turns it off.
@export var has_wind: bool = true
## Night (a DirectionalLight3D named "Moon" in the level): how well the boy is
## seen in open moonlight, 0..1 (Stealth.set_night, "Свет и тень").
@export var night_sight: float = 0.5
@export var wind_gain_db: float = 0.0
## How the boy sees the enemies in this act (docs/ARCHITECTURE.md,
## "Искажённое восприятие"; Perception.set_act): never less distorted than
## distortion_floor however calm he is, and IllusionFactor outside the
## scenes that set their own (the Act III interrogation).
@export_range(0.0, 1.0) var distortion_floor: float = 0.0
@export_range(0.0, 1.0) var illusion_factor: float = 1.0
## {"scene", "index", "items": [[path, count]], "documents", "taken", "hunger",
## "bleeding", "bled_for"}
static var _checkpoint: Dictionary = {}

@onready var player: Player = $Player
@onready var forest_zone: SafeZone = get_node_or_null("ForestEdge")
@onready var fade: ColorRect = $Overlay/Fade
@onready var caption: Label = $Overlay/Caption

var _ending := false
## Seconds the player has spent in the forest with nobody on their heels.
var _forest_calm := 0.0
var _in_forest := false
## Below this (m, his feet) the boy has fallen through a seam: every level's
## floor is at y 0 (docs/ARCHITECTURE.md, «Уровни: общий класс», «Край карты
## и падение»). Hiding places below it (a cellar) do not count: hidden, the
## net does nothing.
const FALL_Y := -2.0
## How often the place he stands on is remembered (s).
const GROUND_SAMPLE := 0.5
## The last two places he stood on the ground, GROUND_SAMPLE apart.
var _ground_last := Vector3.INF
var _ground_prev := Vector3.INF
var _ground_clock := 0.0
var _document_ids: Array[String] = []
## Index in `checkpoints` of the last one reached (-1: none).
var checkpoint_index := -1
## Pickups taken in this run (paths from the level).
var _taken: Array[String] = []
var _pickup_nodes := {}
## This load is a reload after capture past the checkpoint.
var resumed := false
## This load is a reload after capture in the opening (_retry_opening).
var again := false
## Only the new scene of an automatic retry receives a note. Never saved.
var retry_note := ""
## The forest is not a finish line: the slice ends only after this many
## seconds in the forest with no enemy alerted or suspicious.
@export var forest_calm_needed: float = 4.0
## How hungry the boy is when the act starts (Hunger.level; docs/
## ARCHITECTURE.md, "Голод и хлеб").
@export_range(0.0, 1.0) var start_hunger: float = 0.0


func _ready() -> void:
	GameState.log_scene(self)
	PanicSystem.reset()
	Perception.reset()
	# Before the story starts: a resumed interrogation sets its own at once.
	Perception.set_act(distortion_floor, illusion_factor)
	Inventory.clear()
	Stealth.clear_scent()
	Stealth.reset_cover()
	var moon := get_node_or_null("Moon") as DirectionalLight3D
	if moon != null:
		Stealth.set_night(night_sight, moon)
	else:
		Stealth.set_day()
	Sfx.set_muffle(Sfx.OPEN_AIR, 0.0, 0.0)
	if has_wind:
		var wind := AmbienceBed.new()
		wind.name = "Wind"
		wind.gain_db = wind_gain_db
		add_child(wind)
	add_to_group("levels")
	GameState.act_started(scene_file_path)
	for n in find_children("*", "Pickup", true, false):
		var pickup := n as Pickup
		if pickup.item != null and pickup.item.document_id != "" and not _document_ids.has(pickup.item.document_id):
			_document_ids.append(pickup.item.document_id)
		var gone: Node = pickup.remove_on_pickup if pickup.remove_on_pickup != null else pickup
		_pickup_nodes[str(get_path_to(gone))] = gone
		pickup.interacted.connect(_on_pickup_taken.bind(get_path_to(gone)))
	fade.modulate.a = 0.0
	caption.text = ""
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Enemy).player_caught.connect(_on_caught)
	for m in get_tree().get_nodes_in_group("mines"):
		if is_ancestor_of(m):
			(m as TripwireMine).detonated.connect(_on_mine)
	if forest_zone != null:
		forest_zone.player_entered.connect(func() -> void: _in_forest = true)
		forest_zone.player_exited.connect(func() -> void:
			_in_forest = false
			_forest_calm = 0.0)
	if player.hunger != null:
		player.hunger.level = start_hunger
	var resume := _resume_after_intro
	_resume_after_intro = false
	if resume and str(_checkpoint.get("scene", "")) == scene_file_path and not _resume_matches():
		_checkpoint = {}
		GameState.clear_run()
		resume = false
	resumed = resume
	again = _retry_opening and not resume
	_retry_opening = false
	_start_story(play_intro and not resume and not OS.get_cmdline_user_args().has("--skip-intro"))
	if resume and str(_checkpoint.get("scene", "")) == scene_file_path:
		_restore_checkpoint()
		_apply_story_state(_run_story())
	elif not resume:
		_checkpoint = {}
	if GameState.act_index(scene_file_path) >= 0:
		SceneMusic.score(self)
		preload("res://src/ui/field_guide.gd").new().attach(self)
		preload("res://src/ui/sound_captions.gd").new().attach(self)
		preload("res://src/rendering/field_scenery.gd").new().attach(self)
		preload("res://src/player/reach_gesture.gd").new().attach(player)
	_reset_ground()
	_apply_debug_args.call_deferred()


func _exit_tree() -> void:
	Stealth.set_day()
	# Act III's pass gives cover; it must not outlive the level.
	Stealth.reset_cover()


## Starts the level's opening (`full`) or puts the level in its post-opening
## state. Overridden by story levels.
func _start_story(_full: bool) -> void:
	pass


## True if a reload after capture should skip the opening.
func _resume_checkpoint() -> bool:
	return false


## True if a reload after capture, not at a checkpoint, should start the
## opening again from its turn. Overridden by story levels.
func _retries_opening() -> bool:
	return false


func _restarts_at_checkpoint() -> bool:
	return _resume_checkpoint() or checkpoint_index >= 0


func _on_pickup_taken(_by: Node, path: NodePath) -> void:
	_taken.append(str(path))


## Is the boy at the next checkpoint, calm? Then remember it. Not while
## his hands are busy (under the wire, binding the wound), nor between
## touching a wire and its blast. With checkpoint_lines: the furthest one
## whose line he has crossed or whose circle he is in.
func _check_checkpoints() -> void:
	if player.busy() or _mine_tripped():
		return
	if checkpoint_lines:
		for i in range(checkpoints.size() - 1, checkpoint_index, -1):
			var line := get_node_or_null("Spawns/" + checkpoints[i]) as Node3D
			if line != null and (crossed(line.global_transform, player.global_position)
					or player.global_position.distance_to(line.global_position) < checkpoint_radius):
				if not _pursued() and not player.is_hidden:
					save_checkpoint(i)
				return
		return
	for i in range(checkpoint_index + 1, checkpoints.size()):
		var m := get_node_or_null("Spawns/" + checkpoints[i]) as Node3D
		if m != null and player.global_position.distance_to(m.global_position) < checkpoint_radius:
			if not _pursued() and not player.is_hidden:
				save_checkpoint(i)
			return


## Past the line through a checkpoint marker, across the way it faces (-Z).
static func crossed(marker: Transform3D, p: Vector3) -> bool:
	var ahead := -marker.basis.z
	ahead.y = 0.0
	return (p - marker.origin).dot(ahead.normalized()) >= 0.0


## A wire touched and about to go off (TripwireMine.TRIP_DELAY).
func _mine_tripped() -> bool:
	for m in get_tree().get_nodes_in_group("mines"):
		var mine := m as TripwireMine
		if mine.is_tripped and not mine.is_detonated and is_ancestor_of(mine):
			return true
	return false


func save_checkpoint(i: int) -> void:
	var marker := checkpoints[i] if i >= 0 and i < checkpoints.size() else ""
	_store_checkpoint(i, marker)
	# He stops and gets his breath back: the only sign, no text.
	Sfx.play_at("breath_exhale", player.global_position, 0.6)
	_persist_run()


## A place that is not on the checkpoint line (a pass chosen, the barrier,
## the office). No breath: the moment already has its own sound.
func remember_place(marker: String) -> void:
	_store_checkpoint(checkpoints.find(marker), marker)
	_persist_run()


func _store_checkpoint(i: int, marker: String) -> void:
	checkpoint_index = i
	var items: Array = []
	for item in Inventory.items():
		items.append([item.resource_path, Inventory.count(item.id)])
	_checkpoint = {"scene": scene_file_path, "index": i, "marker": marker, "items": items,
			"documents": Inventory.documents.duplicate(), "taken": _taken.duplicate(),
			"hunger": player.hunger.level if player.hunger != null else start_hunger,
			"bleeding": player.wound != null and player.wound.bleeding,
			"bled_for": player.wound.bled_for if player.wound != null else 0.0}


## What of the story a reload should put back. Overridden by story levels.
func _story_state() -> Dictionary:
	return {}


func _apply_story_state(_state: Dictionary) -> void:
	pass


func _persist_run() -> void:
	var cp := _checkpoint.duplicate(true)
	if cp.is_empty():
		_store_checkpoint(-1, "")
		cp = _checkpoint.duplicate(true)
	cp["scene"] = scene_file_path
	GameState.save_run(scene_file_path, checkpoint_schema, cp, _story_state(), TraumaEcho.export_state())


func _run_story() -> Dictionary:
	var s = GameState.run.get("story", {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


## A disk resume of this scene whose schema or index this level does not know.
func _resume_matches() -> bool:
	if str(_checkpoint.get("scene", "")) != scene_file_path:
		return false
	var idx := int(_checkpoint.get("index", -1))
	if idx < -1 or idx >= checkpoints.size():
		return false
	for path in _checkpoint.get("taken", []):
		if not _pickup_nodes.has(path):
			return false
	if not GameState.run.is_empty() and str(GameState.run.get("scene", "")) == scene_file_path:
		if int(GameState.run.get("schema", -1)) != checkpoint_schema:
			return false
	return true


func _restore_checkpoint() -> void:
	checkpoint_index = int(_checkpoint.get("index", -1))
	if not _skip_place_restore():
		var marker := str(_checkpoint.get("marker", ""))
		if marker == "" and checkpoint_index >= 0 and checkpoint_index < checkpoints.size():
			marker = checkpoints[checkpoint_index]
		if marker != "":
			var m := get_node_or_null("Spawns/" + marker) as Node3D
			if m != null:
				player.global_transform = m.global_transform
	_restore_satchel()
	if not _skip_place_restore():
		fade_from_black()


## The office sits the boy itself; a checkpoint must not move him off the chair.
func _skip_place_restore() -> bool:
	return false


func _restore_satchel() -> void:
	_taken.assign(_checkpoint.get("taken", []))
	for path in _taken:
		var n := _pickup_nodes.get(path) as Node
		if n != null:
			n.queue_free()
	for entry in _checkpoint.get("items", []):
		var item := load(str(entry[0])) as ItemData
		for k in int(entry[1]):
			if item != null:
				Inventory.add_item(item)
	for d in _checkpoint.get("documents", []):
		if not Inventory.documents.has(d):
			Inventory.documents.append(d)
	if player.hunger != null:
		player.hunger.level = float(_checkpoint.get("hunger", start_hunger))
	if player.wound != null:
		player.wound.set_bleeding(bool(_checkpoint.get("bleeding", false)),
				float(_checkpoint.get("bled_for", 0.0)))


## The picture comes up out of black (a checkpoint, a second try).
func fade_from_black() -> void:
	fade.modulate.a = 1.0
	create_tween().tween_property(fade, "modulate:a", 0.0, 1.5)


func _apply_debug_args() -> void:
	_apply_options(OS.get_cmdline_user_args())


func _apply_options(options: PackedStringArray) -> void:
	# --comfort before the rest: GameState.apply_settings binds the keys anew,
	# and that lets go of an action an argument pressed (--crouch), and puts
	# back the saved brightness over --brightness.
	var args: Array[String] = []
	for arg in options:
		if arg.begins_with("--comfort="):
			args.append(arg)
	for arg in options:
		if not arg.begins_with("--comfort="):
			args.append(arg)
	for arg in args:
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var key := kv[0]
		var value := kv[1] if kv.size() > 1 else ""
		match key:
			"spawn":
				var m := get_node_or_null("Spawns/" + value) as Node3D
				if m != null:
					player.global_transform = m.global_transform
			"look":
				if value.count(",") == 2:
					var c := value.split_floats(",")
					player.look_towards(Vector3(c[0], c[1], c[2]))
				else:
					var target := get_node_or_null(value) as Node3D
					if target != null:
						player.look_towards(target.global_position + Vector3.UP * 1.4)
			"give":
				for id in value.split(",", false):
					var item := load("res://assets/data/items/%s.tres" % id) as ItemData
					if item != null:
						Inventory.add_item(item)
			"satchel":
				player.satchel.open()
			"hunger":
				if player.hunger != null:
					player.hunger.level = clampf(value.to_float(), 0.0, 1.0)
			"bleeding":
				if player.wound != null:
					player.wound.cut()
			"blood-ahead":
				# Frames: drops on the ground ahead of him, as a trail looks.
				if player.wound != null:
					var start := player.global_position
					var ahead := -player.global_transform.basis.z
					for i in value.to_int():
						player.global_position = start + ahead * (1.2 + i * Wound.DROP_SPACING)
						player.wound.drop()
					player.global_position = start
			"pos":
				if value.count(",") == 2:
					var c := value.split_floats(",")
					player.global_position = Vector3(c[0], c[1], c[2])
			"panic":
				PanicSystem.floor_level = clampf(value.to_float(), 0.0, 1.0)
				PanicSystem.level = PanicSystem.floor_level
			"hide":
				var spot := get_node_or_null(value) as HideSpot
				if spot != null:
					spot.admit(player)
			"sepia":
				Perception.enter_safe_zone()
			"crouch":
				Input.action_press("crouch")
			"open-doc":
				player.open_document(value)
			"doc-tab":
				if player.archive_ui.is_open:
					player.archive_ui._tabs.current_tab = value.to_int()
			"print-camera":
				for i in 10:
					await get_tree().physics_frame
				print("camera at ", player.camera.global_position,
						" forward ", -player.camera.global_transform.basis.z,
						" pitch ", rad_to_deg(player.head.rotation.x))
			"pause":
				PauseMenu.open()
			"no-post":
				player.camera.get_node("PostProcess").visible = false
			"freeze-enemies":
				for e in get_tree().get_nodes_in_group("enemies"):
					e.process_mode = Node.PROCESS_MODE_DISABLED
					(e as Enemy)._update_visual_params()
			"silent":
				player.get_node("BreathControl").set_physics_process(false)
			"no-gunfire":
				GunfireAmbience.muted = true
			"brightness":
				# Only the picture: the player's saved setting is left alone.
				RenderingServer.global_shader_parameter_set("g_brightness",
						clampf(value.to_float(), GameState.BRIGHTNESS_MIN, GameState.BRIGHTNESS_MAX))
			"comfort":
				# Frames: «Удобство» for this run, only a scripted one - it never saves
				# (a run in a window could write it into the player's progress.json):
				# flags by name, numbers as key:value - --comfort=strong_items,fov:90.
				if Player.is_scripted_run():
					for item in value.split(",", false):
						var pair := item.split(":", true, 1)
						if pair.size() > 1:
							GameState.settings[pair[0]] = pair[1].to_float()
						else:
							GameState.settings[pair[0]] = true
					GameState.apply_settings()
			_:
				_debug_arg(key, value)
	# --spawn, --pos and the level's own arguments may have moved him.
	_reset_ground()


## Level-specific debug arguments.
func _debug_arg(_key: String, _value: String) -> void:
	pass


## Capture (docs/ARCHITECTURE.md, "Поимка"): he is held face to face with
## the one who caught him for SEIZE_HOLD seconds, then a hard cut: black,
## the world goes deaf, only his own heart and breath; then the reload. What
## happens to him is never shown.
const SEIZE_HOLD := 1.1
const BLACK_HOLD := 2.2


func _on_caught(enemy: Enemy) -> void:
	if _ending:
		return
	_ending = true
	_log_failure("caught", "by %s (%s, %d m)" % [enemy.name, enemy.noticed_how, roundi(enemy.noticed_dist)])
	_resume_after_intro = _restarts_at_checkpoint()
	_retry_opening = not _resume_after_intro and _retries_opening()
	var reason := enemy.noticed_how
	if reason == "heard" and player.is_hidden:
		reason = "heard_hidden"
	player.seized_by(enemy)
	var t := create_tween()
	t.tween_interval(SEIZE_HOLD)
	t.tween_callback(cut_to_black)
	t.tween_interval(BLACK_HOLD)
	t.tween_callback(_retry_after_failure.bind(reason))


## The cut after a capture: black at once, the world muffled almost to
## nothing (the body bus - heart, breath - stays).
func cut_to_black() -> void:
	fade.modulate.a = 1.0
	Sfx.set_muffle(180.0, -40.0, 0.06)


## A capture or a mine in the run log (docs/ARCHITECTURE.md, "Метки в журнале
## запуска"): the playtest logs then show why and where an act restarted, not
## only how often. Not in headless runs and renders.
static func failure_text(what: String, scene_name: String, by: String, boy: Vector3, hidden: String) -> String:
	return "%s %s %s boy %d %d %s" % [what, scene_name, by, roundi(boy.x), roundi(boy.z), hidden]


func _log_failure(what: String, by: String) -> void:
	if Player.is_scripted_run():
		return
	var spot: String = str(player.current_hide_spot.name) if player.is_hidden and player.current_hide_spot != null else "open"
	GameState.log_line(failure_text(what, scene_file_path.get_file().get_basename(), by, player.global_position, spot))


## A mine: a hard cut to black and ringing, then the reload.
func _on_mine(mine: TripwireMine) -> void:
	if _ending:
		return
	_ending = true
	_log_failure("mine", str(mine.name) if mine != null else "-")
	_resume_after_intro = _restarts_at_checkpoint()
	_retry_opening = not _resume_after_intro and _retries_opening()
	fade.modulate.a = 1.0
	Sfx.play_at("ear_ring", player.camera.global_position)
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_callback(_retry_after_failure.bind("mine"))


func _retry_after_failure(reason: String) -> void:
	# Manual exits cancel the tween. Wait for a successful automatic reload,
	# bind only strings to the long-lived menu and consume the very next scene.
	var tree := get_tree()
	var path := scene_file_path
	var offer := GameState.flag("act1_hints") and not reason.is_empty()
	if tree.reload_current_scene() == OK and offer:
		tree.scene_changed.connect(PauseMenu.retry_loaded.bind(path, reason), CONNECT_ONE_SHOT)


## Enemy.noticed_how records what first raised suspicion. It cannot say
## exactly which footstep or breath led to the final capture.
func accept_retry(origin: String, reason: String) -> void:
	if origin != scene_file_path or GameState.act_index(origin) not in [0, 1]:
		return
	match reason:
		"mine":
			retry_note = "Сработала растяжка. Присядьте и ищите тонкую нить между колышками."
		"seen":
			retry_note = "Вас заметили. Перед выходом из укрытия дождитесь, пока патруль отвернётся."
		"heard_hidden":
			retry_note = "Вас услышали. В укрытии делайте короткий вдох в такт сердцу."
		"heard", "noise":
			retry_note = "Внимание привлёк шум. Пригнувшись, вы идёте тише."
		"dog":
			retry_note = "Патруль насторожил лай. Держитесь подальше от овчарки."
		"scent", "trail":
			retry_note = "Овчарка учуяла вас. Обходите её маршрут с запасом."
		"searched":
			retry_note = "Укрытие обыскали. Если за вами гонятся, сначала скройтесь из виду."
		"searchlight":
			retry_note = "Вас заметили в луче прожектора. Дождитесь, пока луч уйдёт, и идите к следующему стогу."
		_:
			retry_note = ""


func _physics_process(delta: float) -> void:
	if _ending:
		return
	_watch_fall(delta)
	_check_checkpoints()
	if not _in_forest:
		return
	if _pursued():
		_forest_calm = 0.0
		return
	_forest_calm += delta
	if _forest_calm >= forest_calm_needed:
		_on_reached_forest()


## The fall net: a boy below FALL_Y comes back behind black to where he stood
## a moment before. Not a capture: no reload, the checkpoint, the satchel and
## the panic stay.
func _watch_fall(delta: float) -> void:
	if player.is_hidden or player.is_seated or player.seized:
		return
	if player.global_position.y < FALL_Y:
		_return_from_fall()
		return
	_ground_clock += delta
	if player.is_on_floor() and _ground_clock >= GROUND_SAMPLE:
		_ground_clock = 0.0
		_remember_ground(player.global_position)


func _remember_ground(at: Vector3) -> void:
	_ground_prev = _ground_last
	_ground_last = at


## The level has put him somewhere (start, checkpoint, --spawn, --pos): the
## places he stood before are not his any more.
func _reset_ground() -> void:
	_ground_last = player.global_position
	_ground_prev = Vector3.INF
	_ground_clock = 0.0


## Back to the earlier of the two places: the last may be the lip he fell from.
func _return_from_fall() -> void:
	var back: Vector3 = _ground_prev if _ground_prev != Vector3.INF else _ground_last
	_log_failure("fell", "-")
	player.velocity = Vector3.ZERO
	player.global_position = back
	_ground_last = back
	_ground_prev = Vector3.INF
	_ground_clock = 0.0
	fade_from_black()


## May a memory break in now (TraumaEcho, docs/ARCHITECTURE.md, «Вторжение
## памяти»)? Not while the level is ending (capture, a mine) or its black is up.
## Levels with scenes of their own add them (Act III).
func echo_allowed() -> bool:
	return not _ending and (fade == null or fade.modulate.a < 0.01)


func _pursued() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en.is_visible_in_tree() and en.state != Enemy.State.PATROL:
			return true
	return false


## Documents found / documents in the level (the end card).
func documents_found() -> Vector2i:
	var current := 0
	for id in _document_ids:
		if Inventory.documents.has(id):
			current += 1
	return Vector2i(current, _document_ids.size())


## Text of the end card; levels add their own lines. No documents on the
## level - no documents line ("0 of 0" says nothing). The line break is
## written out: a string across lines would carry this file's CR into it.
func _end_card_text() -> String:
	var text := ending_title
	# Preview only the scene we will actually load. Keep the existing
	# pause-aware timer and leave standalone slices on their own card.
	if not next_level.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
		if data is Dictionary and data.get("transitions") is Dictionary:
			var bridge := str(data.transitions.get(next_level, "")).strip_edges()
			if not bridge.is_empty():
				text += "\n" + bridge
	var d := documents_found()
	if d.y > 0:
		# A replay can start with an empty satchel but a complete archive.
		var collected := 0
		for id in _document_ids:
			if GameState.archive.has(id):
				collected += 1
		if collected != d.x:
			text += "\nВ этот раз найдено %d из %d" % [d.x, d.y]
		text += "\nДокументов в архиве свидетеля: %d из %d" % [collected, d.y]
	return text


func _on_reached_forest() -> void:
	if _ending:
		return
	_ending = true
	# Snapshot before fading out. Looking around behind the end card can
	# never add a sight to the boy's account of the road.
	var documents := Inventory.documents.duplicate()
	var story := _story_state()
	# Keep Continue available if the player leaves during the end card.
	# The next act, dream or epilogue files the checkpoint under its act.
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_property(fade, "modulate:a", 1.0, 2.5)
	t.tween_callback(func() -> void:
		caption.text = _end_card_text()
		slice_finished.emit()
		if next_level != "":
			# The card waits while the game is paused (Esc on it): until 20.11.2026
			# the next scene loaded under the pause menu.
			get_tree().create_timer(5.0, false).timeout.connect(func() -> void:
				if is_inside_tree():
					_advance_to_next_act(documents, story)))


func _advance_to_next_act(documents: Array, story: Dictionary) -> void:
	var act := GameState.act_index(scene_file_path)
	var destination := GameState.APPROACH if act==1 and next_level==GameState.ACTS[2].scene else next_level
	var err := get_tree().change_scene_to_file(destination)
	if err == OK:
		GameState.carry_forward(act, documents, story)
	else:
		push_error("Could not load %s: %s" % [next_level, error_string(err)])
