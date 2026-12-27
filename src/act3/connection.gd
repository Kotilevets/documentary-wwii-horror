extends Node3D
## Encounters in the composite village, separate from the three military
## observations. The street scene alone cannot add words to an interview.
const Room := preload("res://src/rendering/garrison_dugout.gd")
const Leaf := preload("res://src/rendering/garrison_leaf.gd")
const Acting := preload("res://src/rendering/performance84.gd")
const ORDER := ["order", "map", "pass", "aunt"]
const REPORT := {"Trucks":"trucks", "Drums":"drums", "GunNest":"gun"}
const DATA := "res://assets/data/act3/connection.json"
const TEAR_TIME := 1.87
var room := Room.new()
var leaf := Leaf.new()
var cloth := preload("res://src/rendering/salt_cloth.gd").new()
var voice := preload("res://src/audio/post_voices.gd").new()
var level
var boy: Player
var data: Dictionary
var elapsed := 0.
var briefing := false
var line := 0
var took_cloth := false
var saw_leaf := false
var answer := ""
var action := -1.
var _watch := 0.
var _noticed := false
var _spoken := false
var _release := false
var _intro: VBoxContainer


func attach(root: LevelBase) -> void:
	name = "Connection"
	level = root
	boy = level.player
	root.add_child(self)
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if GameState.memories.has("wood_road"):
		data.subtitle = "Сначала я рассказал Егору о машинах. Теперь меня позвал командир."
	elif GameState.memories.has("wood_children"):
		data.subtitle = "Вера с братом ещё спали, когда за мной пришли."
	voice.attach(root, data.speech)
	room.attach(root)
	leaf.attach(root)
	leaf.hide()
	cloth.attach(root)
	cloth.item.interacted.connect(_take)
	level.slice_finished.connect(_end, CONNECT_ONE_SHOT)


func begin(title: String) -> void:
	briefing = true
	boy.look_towards(Room.FOCUS - Vector3.UP*.13)
	level.fade.modulate.a = 1.
	_intro = VBoxContainer.new()
	_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_theme_constant_override("separation", 13)
	level.caption.get_parent().add_child(_intro)
	for spec in [[data.date, 23], [title, 51], [data.subtitle, 29], [data.fiction, 21]]:
		var label := MenuStyle.label(spec[0], spec[1], MenuStyle.BRIGHT if spec[1] == 51 else Color("bfbcb6"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_intro.add_child(label)
	_intro.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_intro.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_intro.grow_vertical = Control.GROW_DIRECTION_BOTH
	var t := create_tween()
	t.tween_interval(3.)
	t.tween_property(_intro, "modulate:a", 0., .87)
	t.parallel().tween_property(level.fade, "modulate:a", 0., 1.65)
	t.tween_callback(_intro.queue_free)
	boy.archive_ui.opened.connect(_intro.hide, CONNECT_ONE_SHOT)


func _end() -> void:
	var note := MenuStyle.label("С октября 1942 года в Дубровке действовала группа из четырнадцати школьников.\nРебята нанесли на план гарнизон и его огневые точки.\nПо воспоминаниям Александры Москвичёвой.", 24, Color("c9c6bf"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.caption.get_parent().add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	note.position.y += 172.
	note.modulate.a = 0.
	create_tween().tween_property(note, "modulate:a", 1., .55)


func _take(_player: Node) -> void:
	if took_cloth or level.guide_stage() != "DUGOUT" or level._ending:
		return
	took_cloth = true
	cloth.set_carried(true)
	if not level.chosen_pass.is_empty():
		level.remember_place("Start")
	if briefing and voice.key in ORDER:
		line -= 1
	voice.say("rag")


func report(id: String) -> void:
	if REPORT.has(id) and not level._ending and voice.left <= 0.:
		voice.say(REPORT[id])


func record(state: Dictionary) -> void:
	if took_cloth:
		state["took_cloth"] = true
	if saw_leaf:
		state["saw_leaf"] = true
	if state.stage == "RELEASED" and saw_leaf and answer in ["kept","told","quiet"]:
		state["leaf_reply"] = answer


func restore(state: Dictionary, admitted: bool) -> void:
	took_cloth = state.get("took_cloth") == true
	cloth.set_carried(took_cloth)
	saw_leaf = admitted and state.get("saw_leaf") == true
	action = 9. if saw_leaf else -1.
	_watch = 0.
	_noticed = saw_leaf
	_spoken = saw_leaf
	_release = state.get("stage") == "RELEASED"
	answer = ""
	if saw_leaf and _release and state.get("leaf_reply") in ["kept","told","quiet"]:
		answer = state.leaf_reply


func _street(delta: float, free: bool, pos: Vector3) -> void:
	var distance := pos.distance_to(Leaf.FOCUS)
	var near := free and distance < 10.6 and pos.x > -6.47
	var watching := near and Gaze.looks_at(boy.camera, Leaf.FOCUS, maxf(.77, distance*.34), 10.8)
	if not _noticed and near and pos.z < -55.5 and pos.z > -63.8 and voice.left <= 0.:
		_noticed = true
		voice.say("hush", Leaf.FOCUS)
	if action < 0.:
		_watch = _watch + delta if watching else 0.
		if _watch < .28:
			return
		action = 0.
		_watch = 0.
	var old := action
	action += delta
	if old < TEAR_TIME and action >= TEAR_TIME:
		voice.tear(Leaf.FOCUS)
	if action > 2.22 and action < 3.8 and voice.left <= 0. and not _spoken and near:
		_spoken = true
		voice.say("stove", Leaf.FOCUS)
	if not saw_leaf and action > 1.62 and action < 3.53:
		# A glance at the folded paper cannot identify who tore it down.
		if not watching:
			_watch = 0.
		elif old < TEAR_TIME or _watch > 0.:
			_watch += delta
		if _watch >= .52 and action >= TEAR_TIME:
			saw_leaf = true
			level.remember_place("Garrison")
	if saw_leaf and old < 6.34 and action >= 6.34 and near and voice.left <= 0.:
		voice.say("paper")


func advance(delta: float, stage: String) -> void:
	elapsed += delta
	var pos := boy.global_position
	room.visible = pos.z > -6. and absf(pos.x) < 10.
	leaf.visible = stage == "GARRISON" and absf(pos.z+62.) < 31.
	var covered := boy.archive_ui.is_open or boy.satchel.is_open or TraumaEcho.showing_in(get_tree())
	var free: bool = not covered and not boy.is_hidden and not boy.is_input_locked() and level.fade.modulate.a < .25
	voice.advance(delta, covered)
	if level._ending or stage in ["INTERROGATION","CHECKPOINT"]:
		briefing = false
		if voice.left > 0.:
			voice.stop()
		return
	if briefing:
		if stage != "DUGOUT" or level.pass_ui.is_open or not level.chosen_pass.is_empty():
			briefing = false
			voice.stop()
		elif free and voice.left <= 0.:
			if line < ORDER.size():
				voice.say(ORDER[line], Room.FOCUS)
				line += 1
			else:
				briefing = false
	if room.visible:
		Acting.mark(room,"post_"+voice.key if voice.key in ORDER else "",voice.speech_time())
		room.pose(elapsed, Acting.speaker_level(room,voice.strength()) if voice.key in ORDER else .0)
	if leaf.visible:
		_street(delta, free, pos)
		Acting.mark(leaf,"post_"+voice.key,voice.speech_time())
		var speaker := Acting.speaker_level(leaf,voice.strength())
		leaf.pose(elapsed, action, speaker if voice.key=="stove" else .0,
				speaker if voice.key=="hush" else .0)
	if stage == "RELEASED" and not _release and free and not boy.is_seated and pos.z < -105. and level.subtitle.text.is_empty():
		_release = true
		voice.say(answer if answer != "" else "free")
