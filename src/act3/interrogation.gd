class_name Interrogation
extends Node
## Interrogation in the composite village's commandant's office (GAMEPLAY_AND_SHADERS.md, 4;
## CLAUDE.md, 3, Act III). The boy sits on a stool before the desk; each
## question has a timer. An answer is checked against the cover story
## (legend) and against what he said before:
##   contradiction / suspicious answer / silence / timeout -> suspicion up,
##   the nightmare comes back a little (IllusionFactor up);
##   an answer that holds the story -> IllusionFactor down.
## Holding his eyes on an ordinary thing in the room (GazeTarget children of
## details_root: portrait, kettle, typewriter) also pulls him out.
## IllusionFactor near zero: the investigator's shell cracks and falls off
## (Enemy.reveal + InvestigatorShell.shatter). Suspicion 1 -> failed.
## Lines: assets/data/act3/interrogation.json (a draft, the author writes
## the final text). No German speech: on screen is the interpreter's Russian.

signal question_asked(id: String)
signal answered(id: String, outcome: String)
signal typing
signal revealed
signal released
signal failed

const DATA_PATH := "res://assets/data/act3/interrogation.json"
const ILLUSION_CONSISTENT := -0.2
const ILLUSION_DETAIL := -0.34
const ILLUSION_MISTAKE := 0.1
const ILLUSION_SILENCE := 0.05
const SUSPICION := {
	"contradiction": 0.35, "suspicious": 0.3, "silence": 0.2, "timeout": 0.2,
	"consistent": -0.05, "amended": 0.0,
}
## A forged pass that does not hold up costs this much more on its question.
const BAD_PASS_SUSPICION := 0.15
const REVEAL_AT := 0.05
## Panic does not drop below this while the shell is on.
const ROOM_PANIC := 0.45

@export var investigator: Enemy
@export var shell: InvestigatorShell
## Stool: its -Z is the view at the investigator.
@export var seat: Node3D
## Parent of the GazeTarget details of the room.
@export var details_root: Node3D
## Where the typing comes from: after each answer the investigator types
## it into the protocol (Sfx "typewriter_keys"), silence too.
@export var typewriter: Node3D
@export var typing_delay: float = 0.35
@export var pause_between: float = 1.8
@export var opening_pause: float = 2.5

var data: Dictionary = {}
var running := false
var suspicion := 0.0
var illusion := 1.0
var pass_valid := true
var claims: Dictionary = {}
var q_index := -1
var time_left := 0.0
var selected := 0
var is_revealed := false
## Outcomes in order, for tests and the end card.
var outcomes: Array[String] = []
## The boy can only recall what was actually said on this attempt. Keep the
## exact words even if a later correction replaces a fact in claims.
var _spoken: Array[Dictionary] = []

var _questions: Array = []
var _followed_up := false
var _session := 0
var _first_detail := ""
## The seal is evidence, separate from the three calming details.
var packet: GazeTarget
var waybill: GazeTarget
var order_note := ""
var _heard_message := false
const OrderMemory := preload("res://src/ui/order_memory.gd")
var _memory: OrderMemory
var recognized := false
var _seal_asked := false
var _seal_note := ""
var _leaf_reply := ""
var _thought_left := 0.0
var _breath := 0.0
var _took_breath := false
var _waiting := true
var _ui: CanvasLayer
var _thought: Label
var _line: Label
var _bar: ColorRect
var _bar_full := 720.0
var _answers: VBoxContainer


func _ready() -> void:
	data = load_data()
	packet = GazeTarget.new()
	packet.name = "BrokenSeal"
	packet.active = false
	packet.radius = 0.18
	packet.max_distance = 2.2
	packet.dwell = 0.95
	add_child(packet)
	packet.fixed.connect(_on_packet)
	waybill = GazeTarget.new()
	waybill.name = "Waybill"
	waybill.active = false
	waybill.radius = 0.085
	waybill.max_distance = 2.2
	waybill.dwell = 1.15
	add_child(waybill)
	waybill.fixed.connect(_on_waybill)
	_build_ui()
	_ui.visible = false
	GameState.settings_changed.connect(_refresh_controls)
	for d in details():
		d.active = false
		d.fixed.connect(_on_detail_fixed)


static func load_data() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func details() -> Array[GazeTarget]:
	var out: Array[GazeTarget] = []
	if details_root != null:
		for c in details_root.get_children():
			if c is GazeTarget:
				out.append(c as GazeTarget)
	return out


func questions() -> Array:
	return data.get("questions", []) if _questions.is_empty() else _questions


func _prepare_questions(flaws: Array[String]) -> void:
	_questions = (data.questions as Array).duplicate(true)
	_followed_up = false
	for index in _questions.size():
		var q: Dictionary = _questions[index]
		if q.id == "q_pass":
			if flaws.has("missing"):
				_questions[index] = data.variants.missing
			else:
				for key in ["route", "date", "stamp"]:
					if flaws.has(key):
						q.text = q.flaws[key]
						break


## Called on entering the office and again after applying the checkpoint.
## The player cannot be questioned about the boys on the rejected-pass path.
func post_questions(has_cloth: bool, witnessed: bool) -> void:
	if not running or q_index >= 0:
		return
	for q: Dictionary in _questions:
		if has_cloth and q.id == "q_why":
			q.text = data.cloth_question
			q.answers[1].text = data.cloth_reply
		if q.id == "q_leaf":
			return
	if witnessed and pass_valid:
		_questions.insert(3, data.variants.leaf.duplicate(true))


func leaf_answer() -> String:
	if suspicion >= 1. or outcomes.size() != questions().size():
		return ""
	return _leaf_reply


func start(initial_suspicion: float, flaws: Array[String]) -> void:
	_session += 1
	running = true
	suspicion = clampf(initial_suspicion, 0.0, 0.95)
	pass_valid = flaws.is_empty()
	_prepare_questions(flaws)
	recognized = false
	_seal_asked = false
	_seal_note = ""
	_leaf_reply = ""
	order_note = ""
	_memory.reset()
	set_dispatch_focus(Vector3.ZERO, false)
	_first_detail = ""
	_thought.text = ""
	_thought_left = 0.0
	_breath = 0.0
	illusion = 1.0
	is_revealed = false
	claims = {}
	outcomes = []
	_spoken.clear()
	q_index = -1
	# The full nightmare comes back in the office (the garrison draws them at
	# the act's 0.5).
	Perception.set_illusion_factor(1.0)
	if shell != null:
		shell.crack = 0.0
	var p := Stealth.player as Player
	p.sit_at(seat)
	p.look_towards(investigator.global_position + Vector3.UP * 1.62)
	PanicSystem.floor_level = ROOM_PANIC
	PanicSystem.spike(0.3)
	for d in details():
		d.held = 0.0
		d.done = false
		d.looking = false
		d.active = true
	_ui.visible = true
	_show_line(str(data.get("opening", "")))
	_set_answers([])
	_waiting = true
	_after(opening_pause, _next_question)


func _process(delta: float) -> void:
	if not running:
		return
	if _thought_left > 0.0:
		_thought_left = maxf(0.0, _thought_left - delta)
		_thought.modulate.a = minf(1.0, _thought_left * 2.5)
	if _waiting or GameState.flag("untimed_interview"):
		return
	var rest := minf(_breath, delta)
	_breath -= rest
	delta -= rest
	time_left -= delta
	var q: Dictionary = questions()[q_index]
	_bar.size.x = _bar_full * clampf(time_left / float(q.get("time", 8.0)), 0.0, 1.0)
	_bar.color = Color("a4c7c1") if _breath > 0.0 else (Color("dc8c6e") if time_left < 3.0 else Color("d7c59f"))
	if time_left < 3.0:
		PanicSystem.apply_continuous(0.12, delta)
	if time_left <= 0.0:
		answer(-1)


func accepting_answers() -> bool:
	return running and not _waiting


## Never pass the candidate answers, hidden facts, or suspicion to pause UI.
func recall() -> Array[Dictionary]:
	var dialogue := _spoken.duplicate(true)
	if accepting_answers():
		dialogue.append({"question": str(questions()[q_index].text), "reply": ""})
	return dialogue


func _remember(question: Dictionary, option: Dictionary, outcome: String) -> void:
	var words := str(option.get("text", ""))
	if outcome == "silence":
		words = "Я промолчал."
	elif outcome == "timeout":
		words = "Я не успел ответить."
	_spoken.append({"question": str(question.text), "reply": words})


func _unhandled_input(event: InputEvent) -> void:
	if not accepting_answers():
		return
	var n := _answers.get_child_count()
	if event.is_action_pressed("ui_up") or event.is_action_pressed("move_forward"):
		selected = posmod(selected - 1, n)
		_highlight()
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_back"):
		selected = posmod(selected + 1, n)
		_highlight()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		answer(selected)
	else:
		for i in 3:
			if event.is_action_pressed("answer_%d" % (i + 1)) and i < n:
				answer(i)
				get_viewport().set_input_as_handled()
				break
		return
	get_viewport().set_input_as_handled()


## Answer the current question with option `i` (-1: the timer ran out).
func answer(i: int) -> void:
	if not running or _waiting:
		return
	var q: Dictionary = questions()[q_index]
	if i < -1 or i >= q.answers.size() or (i == -1 and GameState.flag("untimed_interview")):
		return
	_waiting = true
	var outcome := evaluate(q, i)
	var option: Dictionary = q.answers[i] if i >= 0 else {}
	_remember(q, option, outcome)
	claims.merge(option.get("claims", {}), true)
	var add: float = SUSPICION[outcome]
	if q.get("about_pass", false) and not pass_valid:
		add += BAD_PASS_SUSPICION
	suspicion = clampf(suspicion + add, 0.0, 1.0)
	outcomes.append(outcome)
	if q.id == "q_leaf":
		_leaf_reply = str(option.get("reply", "quiet"))
	if q.id == "q_seal":
		_seal_note = str(option.get("seal_note", "quiet"))
		if suspicion < 1.0 and _seal_note == "seal_admitted":
			_questions.insert(q_index + 1, data.variants.witness)
	if suspicion < 1.0 and not _followed_up and option.has("follow_up"):
		_questions.insert(q_index + 1, data.variants[option.follow_up])
		_followed_up = true
	match outcome:
		"consistent":
			_set_illusion(illusion + ILLUSION_CONSISTENT)
		"amended":
			_set_illusion(illusion + ILLUSION_CONSISTENT * 0.5)
		"silence", "timeout":
			_set_illusion(illusion + ILLUSION_SILENCE)
			PanicSystem.spike(0.15)
		_:
			_set_illusion(illusion + ILLUSION_MISTAKE)
			PanicSystem.spike(0.25)
	_show_line(str(option.get("reaction", data.reactions[outcome])))
	_set_answers([])
	if typewriter != null:
		_after(typing_delay, _type_answer.bind(q_index))
	if suspicion >= 1.0:
		_after(pause_between, _fail)
	else:
		_after(pause_between, _next_question)
	answered.emit(str(q.id), outcome)


## A correction must name the exact disputed fact and restore its cover value.
func evaluate(q: Dictionary, i: int) -> String:
	if i < 0:
		return "timeout"
	var a: Dictionary = q.answers[i]
	if a.get("silence", false):
		return "silence"
	if a.get("suspicious", false):
		return "suspicious"
	var legend: Dictionary = data.get("legend", {})
	var said: Dictionary = a.get("claims", {})
	var amended := false
	for key in said:
		if legend.has(key) and legend[key] != said[key]:
			return "contradiction"
		if claims.has(key) and claims[key] != said[key]:
			if key != a.get("amends", "") or not legend.has(key):
				return "contradiction"
			amended = true
	return "amended" if amended else "consistent"


func _next_question() -> void:
	if not running:
		return
	# Finish the current exchange, including a direct follow-up, first.
	if recognized and not _seal_asked and q_index >= 0:
		var next := q_index + 1
		if next == _questions.size() or _questions[next].id not in ["q_work", "q_walk", "q_paper"]:
			_questions.insert(next, data.variants.seal)
			_seal_asked = true
	q_index += 1
	if q_index >= questions().size():
		_release()
		return
	var q: Dictionary = questions()[q_index]
	if q.id == "q_name":
		if not claims.has("going_to"):
			q.text = q.unmentioned_text
		elif claims.going_to != data.legend.going_to:
			q.text = q.station_text
	if q.id == "q_again":
		if not claims.has("from"):
			q.text = q.unanswered_text
			q.answers[2] = {"text": "…", "silence": true}
		elif claims["from"] != data.legend["from"]:
			q = data.variants.village
			_questions[q_index] = q
		else:
			q.answers[0].reaction = q.changed
	time_left = float(q.get("time", 8.0))
	_breath = 0.0
	_took_breath = false
	selected = 0
	_show_line(str(q.get("text", "")))
	var texts: Array[String] = []
	for a in q.get("answers", []):
		texts.append(str((a as Dictionary).get("text", "")))
	_set_answers(texts)
	_bar.size.x = _bar_full
	_waiting = false
	question_asked.emit(str(q.get("id", "")))


func set_dispatch_focus(point: Vector3, known: bool, paper := Vector3.ZERO, heard := false) -> void:
	_heard_message = heard
	waybill.global_position = paper
	waybill.held = 0.0
	waybill.looking = false
	waybill.done = not order_note.is_empty()
	waybill.active = running and pass_valid and paper != Vector3.ZERO and not waybill.done
	packet.global_position = point
	packet.held = 0.0
	packet.looking = false
	packet.done = recognized
	packet.active = running and pass_valid and known and not recognized


func _on_waybill(target: GazeTarget) -> void:
	if not running or not waybill.active or target != waybill:
		return
	waybill.active = false
	order_note = "Route" if _heard_message else "Waybill"
	_memory.remember(_heard_message)
	_thought.text = str(data.route_thought if _heard_message else data.order_thought)
	_show_thought()


func _on_packet(target: GazeTarget) -> void:
	if not running or not packet.active or target != packet:
		return
	recognized = true
	packet.active = false
	_thought.text = str(data.seal_thought)
	_show_thought()


func _on_detail_fixed(target: GazeTarget) -> void:
	if not running:
		return
	var key := str(target.name)
	if _first_detail.is_empty():
		_first_detail = key.to_lower()
	var lines: Dictionary = data.anchors.get(key, {})
	_thought.text = str(lines.get("ordinary", ""))
	for memory in lines:
		if GameState.memories.has(memory):
			_thought.text = str(lines[memory])
			break
	_show_thought()
	PanicSystem.level = maxf(PanicSystem.level - 0.15, 0.0)
	_set_illusion(illusion + ILLUSION_DETAIL)


func _show_thought() -> void:
	_thought_left = 3.4
	_thought.modulate.a = 1.0
	if accepting_answers() and not _took_breath:
		_breath = 2.0
		_took_breath = true


## Only the completed interview goes to the epilogue, never an arrest or a skip.
func testimony_id() -> String:
	if suspicion >= 1.0 or outcomes.is_empty() or outcomes.size() != questions().size():
		return ""
	if not _seal_note.is_empty():
		return _seal_note
	if "amended" in outcomes:
		return "corrected"
	if "silence" in outcomes or "timeout" in outcomes:
		return "quiet"
	return _first_detail


func _set_illusion(v: float) -> void:
	if is_revealed:
		return
	illusion = clampf(v, 0.0, 1.0)
	if shell != null:
		shell.crack = 1.0 - illusion
	if illusion <= REVEAL_AT:
		_reveal()
	else:
		Perception.set_illusion_factor(illusion, 0.8)


## The shell falls: a tired man in a uniform with a red armband.
func _reveal() -> void:
	is_revealed = true
	illusion = 0.0
	Perception.set_illusion_factor(0.0, 2.5)
	investigator.reveal(2.5)
	if shell != null:
		shell.shatter()
	PanicSystem.floor_level = 0.0
	revealed.emit()


func _release() -> void:
	_finish()
	released.emit()


func _fail() -> void:
	_finish()
	failed.emit()


func _finish() -> void:
	running = false
	packet.active = false
	waybill.active = false
	_memory.reset()
	_waiting = true
	PanicSystem.floor_level = 0.0
	for d in details():
		d.active = false
	_ui.visible = false


func _type_answer(index: int) -> void:
	if running and typewriter != null:
		typing.emit()
		Sfx.play_at("typewriter_keys", typewriter.global_position)
		# The keys keep going even if he said nothing. Leave any detail he
		# just noticed on screen, and never award a breath for this thought.
		if _waiting and index == q_index and questions()[index].id == "q_leaf" and _thought_left <= 0.:
			_thought.text = str(data.leaf_thoughts[_leaf_reply])
			_show_thought()


func _after(seconds: float, f: Callable) -> void:
	get_tree().create_timer(seconds, false).timeout.connect(_if_current.bind(_session, f))


func _if_current(session: int, f: Callable) -> void:
	if running and session == _session:
		f.call()


# --- UI ------------------------------------------------------------------------
# The interpreter and the boy's involuntary memory stay on separate lines.

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 9
	add_child(_ui)
	_memory = OrderMemory.new()
	_ui.add_child(_memory)
	_thought = Label.new()
	_thought.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_thought.offset_left = -500.0
	_thought.offset_right = 500.0
	_thought.offset_top = -374.0
	_thought.offset_bottom = -324.0
	_thought.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thought.add_theme_font_size_override("font_size", 27)
	_thought.add_theme_color_override("font_color", Color("c4e0da"))
	_thought.add_theme_constant_override("outline_size", 7)
	_thought.add_theme_color_override("font_outline_color", Color("161716"))
	_ui.add_child(_thought)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -_bar_full * 0.5
	box.offset_right = _bar_full * 0.5
	box.offset_top = -316
	box.offset_bottom = -48
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 6)
	_ui.add_child(box)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_size_override("font_size", 32)
	_line.add_theme_color_override("font_color", Color(0.92, 0.92, 0.9))
	_line.add_theme_color_override("font_outline_color", Color.BLACK)
	_line.add_theme_constant_override("outline_size", 6)
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("101414db")
	shade.content_margin_left = 10
	shade.content_margin_right = 10
	shade.content_margin_top = 3
	shade.content_margin_bottom = 3
	_line.add_theme_stylebox_override("normal", shade)
	box.add_child(_line)
	var track := Control.new()
	track.custom_minimum_size = Vector2(_bar_full, 14)
	box.add_child(track)
	_bar = ColorRect.new()
	_bar.color = Color(0.7, 0.7, 0.68, 0.8)
	_bar.position = Vector2(0, 6)
	_bar.size = Vector2(_bar_full, 5)
	track.add_child(_bar)
	_answers = VBoxContainer.new()
	_answers.add_theme_constant_override("separation", 4)
	box.add_child(_answers)


func _show_line(text: String) -> void:
	_line.visible = not text.is_empty()
	_line.text = ("— " + text) if text != "" else ""


func _set_answers(texts: Array[String]) -> void:
	for c in _answers.get_children():
		_answers.remove_child(c)
		c.queue_free()
	for index in texts.size():
		var l := Label.new()
		l.text = texts[index]
		l.set_meta("answer", texts[index])
		l.add_theme_font_size_override("font_size", 26)
		var paper := StyleBoxFlat.new()
		paper.content_margin_left = 22
		paper.content_margin_top = 6
		paper.content_margin_bottom = 6
		paper.border_width_left = 5
		l.add_theme_stylebox_override("normal", paper)
		_answers.add_child(l)
	_refresh_controls()


## In particular, changing the setting in pause must not rebuild a question,
## move the selection, spend a breath or grant a fresh clock.
func _refresh_controls() -> void:
	_bar.visible = _answers.get_child_count() > 0 and not GameState.flag("untimed_interview")
	_highlight()


func _highlight() -> void:
	for i in _answers.get_child_count():
		var l := _answers.get_child(i) as Label
		var paper := l.get_theme_stylebox("normal") as StyleBoxFlat
		var chosen := i == selected
		paper.bg_color = Color("302a20f2") if chosen else Color("100f0ece")
		paper.border_color = Color("edcf91") if chosen else Color("49463d")
		l.add_theme_color_override("font_color", Color("ffe6af") if chosen else Color("e4dfd4"))
		l.text = ("%d    " % (i + 1) if GameState.flag("act1_hints") else "") + str(l.get_meta("answer"))
