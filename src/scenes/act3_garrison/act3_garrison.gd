extends LevelBase
## Act III "Партизанский отряд (Разведчик и «Банальность зла»)" (CLAUDE.md,
## 3; GAMEPLAY_AND_SHADERS.md, 4). The boy is the detachment's runner:
##   1. Dugout (sepia): he picks a forged pass from the bundle, comparing it
##      with the genuine sample (PassCheckUI: stamp, date, route).
##   2. Checkpoint: a pass that holds lifts the barrier; one that does not
##      - arrest and the interrogation (suspicion SUSPICION_BAD_PASS).
##   3. Garrison: with a pass he walks openly (Stealth.cover). He has to
##      look at three things long enough to remember them (GazeTarget in
##      Scout); a soldier who sees him staring grows suspicious; in the
##      depot yard the pass is no cover (RestrictedZone). Caught -> the
##      interrogation (SUSPICION_CAUGHT).
##   4. At the exit gate - a round-up: every boy to the commandant's office
##      (SUSPICION_DETAINED). The interrogation (Interrogation): the shell
##      of the investigator falls off if he holds the story or his eyes.
##   5. Released: out of the gate, to the forest - the end card.
## Failing the interrogation: a fade to black and a new try from the
## beginning of the interrogation (no depiction of what happens next).

enum Stage { DUGOUT, ROAD, CHECKPOINT, GARRISON, INTERROGATION, RELEASED }

const BRIEFING_PATH := "res://assets/data/act3/briefing.json"
const PASS_ITEM := preload("res://assets/data/items/forged_pass.tres")
const SUSPICION_DETAINED := 0.15
const SUSPICION_CAUGHT := 0.5
const SUSPICION_BAD_PASS := 0.45
const SUSPICION_NO_PASS := 0.6

## Checkpoint across a reload: {"suspicion": float, "pass": String}.
static var _saved: Dictionary = {}

@export var checkpoint_wait: float = 2.5

@onready var connection := preload("res://src/act3/connection.gd").new()
@onready var layout: Node3D = $Layout
@onready var bundle: Interactable = $Bundle
@onready var pass_ui: PassCheckUI = $PassCheckUI
@onready var interrogation: Interrogation = $Interrogation
@onready var dugout_zone: SafeZone = $DugoutZone
@onready var checkpoint_zone: Area3D = $CheckpointZone
@onready var exit_zone: Area3D = $ExitZone
@onready var scout_root: Node3D = $Scout
@onready var subtitle: Label = $Overlay/Subtitle

var stage: Stage = Stage.DUGOUT
## Id of the pass the boy took ("" - none).
var chosen_pass := ""
var scouted: Array[String] = []
# An incidental observation stays outside the commander's three objectives.
@onready var radio := GazeTarget.new()
@onready var seven := GazeTarget.new()
var heard_seven := false
@onready var dispatch := GazeTarget.new()
var saw_courier := false
var dispatch_delivered := false
const Desk := preload("res://src/rendering/dispatch_desk.gd")
var opened_dispatch: Desk
const Mill := preload("res://src/act3/mill_detour.gd")
var mill: Mill
var receiving := false
var interview_note := ""
var briefing: Dictionary = {}
var pass_data: Dictionary = {}


func _start_story(full: bool) -> void:
	var street := preload("res://src/rendering/garrison_street.gd").new()
	street.name = "GarrisonStreet"
	add_child(street)
	street.struck.connect(_on_street_struck)
	seven.name = "Seven"
	seven.active = false
	seven.radius = 0.32
	seven.dwell = 1.05
	seven.max_distance = 15.0
	add_child(seven)
	seven.fixed.connect(_on_scouted)
	dispatch.name = "Dispatch"
	dispatch.active = false
	dispatch.radius = 0.39
	dispatch.dwell = 0.85
	dispatch.max_distance = 14.0
	add_child(dispatch)
	dispatch.fixed.connect(_on_scouted)
	var life := preload("res://src/rendering/garrison_life.gd").new()
	life.name = "GarrisonLife"
	add_child(life)
	radio.name = "Radio"
	radio.active = false
	radio.radius = 0.32
	radio.dwell = 1.15
	radio.max_distance = 11.5
	add_child(radio)
	radio.fixed.connect(_on_scouted)
	briefing = _load(BRIEFING_PATH)
	pass_data = PassRules.load_data()
	connection.attach(self)
	Stealth.cover = true
	subtitle.text = ""
	# E on the bundle opens the passes - a whole-screen swap, no faster than
	# Flicker allows one (asked only when they are shut: E on an open view is
	# no swap and must not use up the next one).
	bundle.interacted.connect(func(_p: Node) -> void:
		if not pass_ui.is_open and Flicker.allow_swap():
			pass_ui.open())
	pass_ui.pass_chosen.connect(_on_pass_chosen)
	dugout_zone.player_exited.connect(func() -> void:
		if stage == Stage.DUGOUT:
			stage = Stage.ROAD
			SceneMusic.fade_out(self))
	checkpoint_zone.body_entered.connect(_on_checkpoint)
	exit_zone.body_entered.connect(_on_exit)
	interrogation.released.connect(_on_released)
	interrogation.failed.connect(_on_failed)
	interrogation.typing.connect(layout.type_line)
	var pose := interrogation.investigator.get_node_or_null("Visual/InterviewPose")
	if pose:
		interrogation.typing.connect(pose.read_line)
	for t in scout_targets():
		t.active = false
		t.fixed.connect(_on_scouted)
	if resumed and _checkpoint.get("scene", "") == scene_file_path and _checkpoint.erase("from_disk"):
		var state := _run_story()
		_saved = state if state.get("stage", "") == "INTERROGATION" else {}
	if resumed and not _saved.is_empty():
		chosen_pass = str(_saved.get("pass", ""))
		_begin_interrogation(float(_saved.get("suspicion", SUSPICION_DETAINED)), false)
		return
	_saved = {}
	if not resumed or _run_story().get("stage", "") in ["DUGOUT", "ROAD"]:
		SceneMusic.start(self, "dugout")
	if full:
		connection.begin(briefing.title)


func _load(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}



func scout_targets() -> Array[GazeTarget]:
	var out: Array[GazeTarget] = []
	for c in scout_root.get_children():
		if c is GazeTarget:
			out.append(c as GazeTarget)
	return out


func chosen_pass_data() -> Dictionary:
	return PassRules.find(pass_data, chosen_pass)


func _say(text: String, seconds: float = 2.5) -> void:
	subtitle.text = ("— " + text) if text != "" else ""
	get_tree().create_timer(seconds, false).timeout.connect(_clear_subtitle.bind(subtitle.text))


func _clear_subtitle(shown: String) -> void:
	if subtitle.text == shown:
		subtitle.text = ""


# --- stages ----------------------------------------------------------------------

func _on_pass_chosen(id: String) -> void:
	chosen_pass = id
	if not Inventory.has_item(PASS_ITEM.id):
		Inventory.add_item(PASS_ITEM)
	remember_place("Start")


func _on_checkpoint(body: Node3D) -> void:
	if body != player or stage > Stage.ROAD:
		return
	SceneMusic.fade_out(self)
	stage = Stage.CHECKPOINT
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	# The hut and the hinge post mask the left sentry from the road.
	var sentry := get_node_or_null("SentryRight") as Node3D
	if sentry != null:
		player.look_towards(sentry.global_position + Vector3.UP * 1.5)
	_say(str(briefing.get("checkpoint_ask", "")), checkpoint_wait)
	PanicSystem.spike(0.25)
	get_tree().create_timer(checkpoint_wait, false).timeout.connect(_checkpoint_verdict)


func _checkpoint_verdict() -> void:
	player.set_physics_process(true)
	var p := chosen_pass_data()
	if not p.is_empty() and PassRules.is_valid(p, pass_data):
		_say(str(briefing.get("checkpoint_pass", "")))
		layout.call("open_barrier")
		stage = Stage.GARRISON
		for t in scout_targets():
			t.active = true
		remember_place("Garrison")
	else:
		_say(str(briefing.get("checkpoint_fail", "")))
		_detain(SUSPICION_NO_PASS if p.is_empty() else SUSPICION_BAD_PASS)


func on_north_message() -> void:
	if stage==Stage.GARRISON and not heard_seven and not _ending and player.is_physics_processing():
		heard_seven = true
		remember_place("Garrison")


func _on_scouted(t: GazeTarget) -> void:
	if t==seven and not heard_seven:
		return
	if t == dispatch:
		if stage != Stage.GARRISON or not dispatch.active or _ending:
			return
		dispatch.active = false
		dispatch.held = 0.0
		dispatch.looking = false
		if not receiving:
			saw_courier = true
			dispatch.done = false
			_say(str(briefing.get("courier_seen","")),3.2)
			return
		if not saw_courier:
			dispatch.done = false
			return
	if stage == Stage.GARRISON and not scouted.has(t.name):
		scouted.append(t.name)
		connection.report(str(t.name))
		if t == radio:
			_say(str(briefing.get("radio_found","")),3.0)
		elif t == seven:
			_say(str(briefing.get("seven_found","")),3.5)
		elif t == dispatch:
			_say(str(briefing.get("dispatch_found","")),3.5)
		remember_place("Garrison")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	connection.advance(delta, guide_stage())
	var staring := false
	if stage == Stage.GARRISON:
		staring = radio.active and not radio.done and radio.looking and radio.held>0.25
		if dispatch.active and not dispatch.done and dispatch.looking and dispatch.held>0.25:
			staring = true
		if seven.active and not seven.done and seven.looking and seven.held>0.25:
			staring = true
		for t in scout_targets():
			# Looking at it now, and not just a glance: looking away stops it.
			if not t.done and t.looking and t.held > 0.25:
				staring = true
	Stealth.staring = staring


## A memory breaks in only on the road, in the garrison and after release:
## not in the dugout, at the barrier while the pass is looked at, nor while
## he is being detained or questioned.
func echo_allowed() -> bool:
	return super() and stage in [Stage.ROAD, Stage.GARRISON, Stage.RELEASED]


func _on_exit(body: Node3D) -> void:
	if body == player and stage == Stage.GARRISON:
		_say(str(briefing.get("detained", "")), 3.0)
		_detain(SUSPICION_DETAINED, 2.0)


## Capture in the garrison does not end the act: it leads to the office.
func _on_caught(enemy: Enemy) -> void:
	if stage == Stage.GARRISON or stage == Stage.ROAD:
		player.seized_by(enemy)
		_detain(SUSPICION_CAUGHT)
	elif stage == Stage.RELEASED:
		super._on_caught(enemy)  # caught again after release: seized, cut, reload
	else:
		enemy.stand_down()  # never leave an enemy frozen over a catch nobody handles


## Released is a named marker, not a numbered checkpoint. A second arrest
## outside the gate must put him back there, just like Continue from disk.
func _resume_checkpoint() -> bool:
	return stage == Stage.RELEASED and _checkpoint.get("scene") == scene_file_path \
			and _checkpoint.get("marker") == "Released"


func _detain(suspicion: float, delay: float = 1.0) -> void:
	if stage == Stage.INTERROGATION:
		return
	stage = Stage.INTERROGATION
	radio.active = false
	seven.active = false
	dispatch.active = false
	_saved = {"suspicion": suspicion, "pass": chosen_pass}
	for t in scout_targets():
		t.active = false
	Stealth.staring = false
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(fade, "modulate:a", 1.0, 1.0)
	t.tween_callback(_begin_interrogation.bind(suspicion, true))


## Delivery determines what lies on the desk. Only a witness can recognise it.
## On resume the saved observations arrive after start(), so bind it again.
func _set_dispatch_desk() -> void:
	var known := scouted.has("Dispatch")
	var present := interrogation.running and interrogation.pass_valid and (dispatch_delivered or known)
	if present and opened_dispatch == null:
		opened_dispatch = Desk.new()
		opened_dispatch.name = "OpenedDispatch"
		layout.get_node("Office").add_child(opened_dispatch)
		var fill := OmniLight3D.new()
		fill.name = "DispatchReflection"
		fill.set_meta(&"visual_bounce", true)
		fill.light_color = Color("ffd8a1")
		fill.light_energy = 0.23
		fill.omni_range = 1.75
		fill.omni_attenuation = 0.81
		opened_dispatch.add_child(fill)
		fill.position = Vector3(-0.80, 1.42, -0.03)
	if opened_dispatch != null:
		opened_dispatch.visible = present
	interrogation.set_dispatch_focus(opened_dispatch.focus() if present else Vector3.ZERO, present and known,
			opened_dispatch.order_focus() if present else Vector3.ZERO, heard_seven)


func _begin_interrogation(suspicion: float, with_fade: bool) -> void:
	SceneMusic.fade_out(self)
	stage = Stage.INTERROGATION
	retry_note = ""
	interview_note = ""
	_saved = {"suspicion": suspicion, "pass": chosen_pass}
	if with_fade:
		remember_place("Checkpoint")
	for t in scout_targets():
		t.active = false
	var p := chosen_pass_data()
	interrogation.start(suspicion, PassRules.flaws(p, pass_data))
	interrogation.post_questions(connection.took_cloth, connection.saw_leaf)
	_set_dispatch_desk()
	fade.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(0.5 if with_fade else 0.2)
	t.tween_property(fade, "modulate:a", 0.0, 1.5)


func _mill_path() -> void:
	if stage == Stage.RELEASED and scouted.has("Route") \
			and not (scouted.has("MillRadio") and scouted.has("Intercept")):
		if not is_instance_valid(mill):
			mill = Mill.new()
			mill.name = "MillDetour"
			add_child(mill)
	elif is_instance_valid(mill):
		mill.queue_free()
		mill = null


func _on_released() -> void:
	stage = Stage.RELEASED
	retry_note = ""
	interview_note = GameState.interview_id(interrogation.testimony_id(), scouted)
	connection.answer = interrogation.leaf_answer() if connection.saw_leaf else ""
	# The desk memory belongs only to a successful attempt.
	if not interrogation.order_note.is_empty() and not scouted.has(interrogation.order_note) \
			and interrogation.suspicion < 1.0 and interrogation.outcomes.size() == interrogation.questions().size():
		scouted.append(interrogation.order_note)
	_saved = {}
	remember_place("Released")
	_mill_path()
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_property(fade, "modulate:a", 1.0, 1.2)
	t.tween_callback(func() -> void:
		player.stand_up((get_node("Spawns/Released") as Node3D).global_transform)
		for e in get_tree().get_nodes_in_group("enemies"):
			(e as Enemy).stand_down()
		_say(str(briefing.get("released", "")), 3.0))
	t.tween_property(fade, "modulate:a", 0.0, 1.5)


func _on_failed() -> void:
	if _ending:
		return
	_ending = true
	_resume_after_intro = true
	retry_note = ""
	# Only report the final answer. A flawed pass can cross the threshold
	# even on a consistent answer. Never blame an earlier mistake for that.
	var reason := ""
	if interrogation.suspicion >= 1.0 and not interrogation.outcomes.is_empty():
		reason = interrogation.outcomes.back()
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 1.0, 2.0)
	t.tween_interval(1.5)
	t.tween_callback(_retry_after_failure.bind(reason))


## Only the new scene on this automatic retry receives the outcome.
## It never enters the static checkpoint, the story or the epilogue.
func accept_retry(origin: String, reason: String) -> void:
	if origin != scene_file_path or not resumed or _ending or stage != Stage.INTERROGATION \
			or not interrogation.running or not GameState.flag("act1_hints"):
		return
	match reason:
		"timeout":
			retry_note = "Время вышло. В разделе «Удобство» можно включить «Допрос без таймера»."
		"silence":
			retry_note = "Молчание («…») усилило подозрение. Чтобы выиграть время, задержите взгляд на новой детали кабинета."
		"contradiction":
			retry_note = "В ответе было противоречие. Чтобы сверить свои слова в этот раз, выберите «Вспомнить разговор»."
		"suspicious":
			retry_note = "Ответ насторожил следователя. Отвечайте по существу и держитесь легенды из землянки."
		_:
			retry_note = ""


func guide_stage() -> String:
	return str(Stage.keys()[stage])


func _on_street_struck() -> void:
	# Keep the latest legitimate checkpoint, including its satchel.
	if stage == Stage.GARRISON and _checkpoint.get("scene") == scene_file_path \
			and _checkpoint.get("marker") == "Garrison":
		_persist_run()


func _story_state() -> Dictionary:
	var state := {
		"stage": Stage.keys()[stage],
		"pass": chosen_pass,
		"scouted": scouted.duplicate(),
		"revealed": stage == Stage.RELEASED and interrogation.is_revealed,
		"suspicion": float(_saved.get("suspicion", 0.0)),
	}
	if dispatch_delivered:
		state["dispatch_delivered"] = true
	if heard_seven:
		state["heard_seven"] = true
	var street := get_node_or_null("GarrisonStreet")
	if street and street.damaged:
		state["street_damage"] = true
	if stage == Stage.RELEASED and not interview_note.is_empty():
		state["interview"] = interview_note
	connection.record(state)
	return state


func _skip_place_restore() -> bool:
	return stage == Stage.INTERROGATION


func _apply_story_state(state: Dictionary) -> void:
	if state.is_empty() or (stage == Stage.INTERROGATION and state.get("stage", "") != "INTERROGATION"):
		return
	var keys := Stage.keys()
	var idx := keys.find(str(state.get("stage", "")))
	if idx < 0:
		return
	stage = idx as Stage
	interview_note = ""
	chosen_pass = str(state.get("pass", chosen_pass))
	scouted.clear()
	# A rejected or missing pass leads directly to the office. Even a damaged
	# save must not give him observations from inside the garrison in that case.
	var admitted := stage >= Stage.GARRISON and PassRules.is_valid(chosen_pass_data(), pass_data)
	connection.restore(state, admitted)
	if stage == Stage.INTERROGATION and interrogation.running:
		interrogation.post_questions(connection.took_cloth, connection.saw_leaf)
	heard_seven = admitted and state.get("heard_seven",false) == true
	if admitted:
		if state.get("street_damage") == true:
			get_node("GarrisonStreet").restore_damage()
		for id in state.get("scouted", []):
			if typeof(id) == TYPE_STRING and not scouted.has(id) and (id in ["Trucks", "Drums", "GunNest", "Radio", "Dispatch"]
					or (id=="Seven" and heard_seven)):
				scouted.append(id)
		var order := GameState.released_order(state)
		if not order.is_empty():
			scouted.append(order)
			if order == "Route" and state.scouted.has("MillRadio"):
				scouted.append("MillRadio")
			if order == "Route" and state.scouted.has("Intercept"):
				scouted.append("Intercept")
	dispatch.done = scouted.has("Dispatch")
	dispatch_delivered = admitted and (dispatch.done or state.get("dispatch_delivered") == true)
	saw_courier = dispatch.done
	receiving = false
	dispatch.held = 0.0
	dispatch.active = false
	dispatch.looking = false
	seven.done = scouted.has("Seven")
	seven.held = 0.0
	seven.active = false
	radio.done = scouted.has("Radio")
	radio.held = 0.0
	_set_dispatch_desk()
	_mill_path()
	if chosen_pass != "" and not Inventory.has_item(PASS_ITEM.id):
		Inventory.add_item(PASS_ITEM)
	if stage == Stage.RELEASED:
		# LevelBase already placed him at the gate and started the fade.
		# Restore the outcome without seating him or replaying the shatter.
		interview_note = GameState.interview_id(state.get("interview"), scouted)
		if state.get("revealed", false) == true:
			interrogation.is_revealed = true
			interrogation.illusion = 0.0
			Perception.set_illusion_factor(0.0)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_ancestor_of(enemy):
				(enemy as Enemy).stand_down()
	if admitted and stage in [Stage.GARRISON, Stage.RELEASED]:
		layout.call("open_barrier")
	if stage == Stage.GARRISON:
		for t in scout_targets():
			t.active = true
			if scouted.has(t.name):
				t.done = true


## --open-passes             the pass check view
## --garrison                the barrier is open, scouting is live
## --interrogate=<suspicion> straight to the office
## --illusion=<0..1>         during the interrogation: how cracked the shell is
## --reveal                  the shell falls
func _debug_arg(key: String, value: String) -> void:
	match key:
		"open-passes":
			pass_ui.open()
		"garrison":
			SceneMusic.fade_out(self)
			_on_pass_chosen("pass_c")
			layout.call("open_barrier")
			stage = Stage.GARRISON
			for t in scout_targets():
				t.active = true
		"interrogate":
			interrogation.opening_pause = 0.5
			_begin_interrogation(value.to_float(), true)
		"illusion":
			interrogation._set_illusion(value.to_float())
		"reveal":
			interrogation._set_illusion(0.0)


func _on_reached_forest() -> void:
	if not _ending and not next_level.is_empty():
		for memory in GameState.POST_EVENTS:
			GameState.memories.erase(memory)
		if stage == Stage.RELEASED:
			if connection.took_cloth:
				GameState.memories.append("salt_cloth")
			if connection.saw_leaf and connection.answer in ["kept","told","quiet"]:
				GameState.memories.append("leaf_" + connection.answer)
		GameState.last_scouted.assign(scouted)
		GameState.last_interview = interview_note if stage == Stage.RELEASED else ""
	super._on_reached_forest()


func _end_card_text() -> String:
	var count := 0
	for target in scout_targets():
		count += int(scouted.has(target.name))
	var line := str(briefing.get("scouted_line", "%d / %d")) % [count, scout_targets().size()]
	if scouted.has("Intercept"):
		line += "\n" + str(briefing.intercept_found)
	elif scouted.has("MillRadio"):
		line += "\n" + str(briefing.mill_found)
	elif scouted.has("Route"):
		line += "\n" + str(briefing.route_found)
	elif scouted.has("Waybill"):
		line += "\n" + str(briefing.waybill_found)
	elif scouted.has("Dispatch"):
		line += "\n" + str(briefing.get("dispatch_found",""))
	elif scouted.has("Seven"):
		line += "\n" + str(briefing.get("seven_found",""))
	elif scouted.has("Radio"):
		line += "\n" + str(briefing.get("radio_found",""))
	return super._end_card_text() + "\n" + line
