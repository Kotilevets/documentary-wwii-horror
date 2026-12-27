extends CanvasLayer
## Echoes associated with the bread, the dropped exercise book and the well.
## A well cannot be reached through the wall, nor the table from the street.
const Viewer := preload("res://src/ui/before_war.gd")
const NAMES := ["Бабушкин хлеб", "Кривая крыша", "В сторожке"]
const POINTS := [Vector2(-1.4, 7.2), Vector2(-.47, 2.41), Vector2(-4.81, 4.12)]
const RADII := [2.52, 2.32, 2.54]
# Kolya's thoughts in the present. The three recorded memories and their
# historical notes stay the same whichever route he took in the prologue.
const THOUGHTS := [
	["Я у кузнеца щепку под лавку подсунул.\nВот бы и часы так унять.",
	"Мы с Варей полведра по дороге расплескали.\nСейчас бы хоть глоток."],
	["Сучок на крыше, будто глаз.\nКуда я ни спрячусь, всё на меня глядит.",
	"На крыше от ящика полбуквы осталось.\nПетька, ну какая же это была буква?"],
	["Два раза коротко. Я уж кулак поднял.\nА вдруг чужой ответит?",
	"Сперва протяжно, потом разок.\nЯ руку за спину спрятал, чтоб не постучать."],
]
var village: LevelBase
var boy: Player
var hint: Label
var _pad := false
var _seen := [false, false, false]


func attach(level: LevelBase) -> void:
	village = level
	boy = level.player
	name = "BeforePlaces"
	layer = 8
	level.add_child(self)
	hint = MenuStyle.label("", 23, Color("efddbd"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .98))
	hint.add_theme_constant_override("shadow_outline_size", 5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hint.offset_left = -805.
	hint.offset_right = -84.
	hint.offset_top = 292.
	hint.offset_bottom = 402.
	hint.hide()


func nearby() -> int:
	if village._ending or boy.is_hidden or boy.is_input_locked() or boy.busy() or boy.archive_ui.is_open \
			or get_tree().paused or TraumaEcho.showing_in(get_tree()):
		return -1
	var seq := village.get_node("Invasion") as InvasionSequence
	var quiet := seq.beat == InvasionSequence.Beat.PROLOGUE and not village.again
	if not quiet and seq.beat != InvasionSequence.Beat.ESCAPE:
		return -1
	var at := Vector2(boy.global_position.x, boy.global_position.z)
	# The table's radius extends beyond the rear wall too.
	var inside := absf(at.x) < 3. and at.y > 3.5 and at.y < 8.5
	for i in POINTS.size():
		if inside != (i == 0) or (i == 1 and at.y > 3.5):
			continue
		if at.distance_to(POINTS[i]) <= RADII[i]:
			return i
	return -1


func _free_key() -> int:
	# Leave the player's bindings untouched, including a remapped journal.
	var keys := [KEY_M, KEY_V, KEY_N]
	for action in Controls.ACTIONS:
		keys.erase(Controls.key_of(action[0]))
	return KEY_NONE if keys.is_empty() else keys[0]


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > .35):
		_pad = true
	elif event is InputEventKey or event is InputEventMouseMotion or event is InputEventMouseButton:
		_pad = false


func _thought(i: int) -> String:
	var choices := str(GameState.way.get("choices", ""))
	if GameState.way.get("leg", -1) != 10 or i < 0 or i >= THOUGHTS.size() or i >= choices.length():
		return ""
	if choices[i] != "0" and choices[i] != "1":
		return ""
	return THOUGHTS[i][int(choices[i])]


func _process(_delta: float) -> void:
	var i := nearby()
	hint.visible = i >= 0 and not _seen[i] and GameState.flag("act1_hints") and village.fade.modulate.a < .4
	if hint.visible:
		var code := _free_key()
		var title: String
		if not _pad and code == KEY_NONE:
			title = "%s    ·    Архив    /    До войны" % Controls.key_name(Controls.key_of("archive_journal"))
		else:
			var key := "RS" if _pad else Controls.key_name(code)
			title = "%s    ·    Вспомнить    /    %s" % [key, NAMES[i]]
		var line := _thought(i)
		hint.text = title if line.is_empty() else title + "\n" + line


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.echo or event.physical_keycode == KEY_NONE or event.physical_keycode != _free_key() \
				or event.is_command_or_control_pressed() or event.alt_pressed:
			return
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index != JOY_BUTTON_RIGHT_STICK:
			return
	else:
		return
	var i := nearby()
	if i < 0 or not Flicker.allow_swap():
		return
	get_viewport().set_input_as_handled()
	_seen[i] = true
	hint.hide()
	Viewer.new().open_on(self, i)
