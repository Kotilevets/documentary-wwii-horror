extends Control
## A description of an event already emitted by the sound bank. No polling of
## enemies, no tracking after a step, no separation of real and phantom steps.
const Palette := preload("res://src/ui/breath_meter.gd")
const LIFE := 1.65
const HEIGHT := 44.0
const FONT_SIZE := 24
# Caption, family (repeated sounds share a line), range in metres, priority.
const CUES := {
	"glass_break": ["Бьётся стекло", "broken_glass", 23, 2],
	"hinge_snap": ["Треск ставни", "shutter", 16, 1],
	"pail_drop": ["Падает ведро", "pail", 14, 1],
	"tiles_land": ["Осыпается черепица", "tiles", 21, 2],
	"lorry_roll": ["Мотор грузовика", "motor", 40, 1],
	"depot_brake": ["Скрип тормозов", "motor", 20, 1],
	"depot_latch": ["Щёлкнул замок", "truck", 13, 1],
	"depot_hinge": ["Скрип петель", "truck", 14, 1],
	"depot_gate": ["Стук откидного борта", "truck", 18, 1],
	"depot_door": ["Хлопнула дверь кабины", "cab", 18, 1],
	"depot_lighter": ["Щелчок зажигалки", "cab", 11, 0],
	"depot_slide": ["Ящик скользит по доскам", "cargo", 15, 1],
	"depot_set": ["Ящик опустили на стол", "cargo", 18, 1],
	"depot_lantern": ["Звякает дужка фонаря", "lamp", 11, 1],
	"depot_paper": ["Шелест бумаги", "receipt", 10, 1],
	"depot_clasp": ["Щелчок замка на ящике", "cargo", 13, 1],
	"depot_lid": ["Скрип крышки", "cargo", 13, 1],
	"depot_pencil": ["Шорох карандаша", "receipt", 9, 1],
	"mill_blade": ["Вращается пила", "mill", 23, 0],
	"mill_cut": ["Пила вгрызается в бревно", "mill", 22, 0],
	"signal_rod": ["Щелчок антенны", "receiver", 12, 1],
	"signal_phones": ["Стук наушников", "receiver", 11, 1],
	"signal_search": ["Свист настройки", "receiver", 13, 1],
	"signal_carrier": ["Помехи в эфире", "receiver", 11, 0],
	"signal_call": ["По рации «Я Орёл…»", "wireless", 12, 2],
	"signal_wagon": ["По рации «Седьмая машина…»", "wireless", 12, 2],
	"signal_gate": ["По рации «…у северных ворот. Конец связи»", "wireless", 12, 2],
	"intercept_call": ["Связист «Я Дрозд»", "wireless", 8, 3],
	"intercept_grid": ["Связист «Квадрат Дора»", "wireless", 8, 3],
	"intercept_digits": ["Связист «Четыре. Один»", "wireless", 8, 3],
	"signal_cut": ["Сигнал оборвался", "receiver", 12, 1],
	"north_halt": ["Часовой «Стой!»", "north_voice", 25, 2],
	"north_papers": ["Часовой «Документы, пожалуйста»", "north_voice", 19, 2],
	"north_forward": ["Часовой «Проезжай!»", "north_voice", 24, 2],
	"north_crank": ["Стекло кабины", "north_glass", 21, 1],
	"north_ratchet": ["Скрип шлагбаума", "north_bar", 21, 1],
	"north_stop": ["Стук перекладины", "north_stop", 21, 1],
	"north_horn": ["Гудок машины", "north_horn", 21, 1],
	"dispatch_report": ["Посыльный «Для коменданта»", "dispatch_voice", 16, 2],
	"dispatch_seal": ["Офицер «Печать цела»", "dispatch_voice", 16, 2],
	"dispatch_dismiss": ["Офицер «Свободны!»", "dispatch_voice", 19, 2],
	"dispatch_thud": ["Прыжок на землю", "landing", 17, 1],
	"dispatch_hide": ["Скрип кожи", "case", 12, 1],
	"dispatch_ring": ["Звякнула пряжка", "case", 14, 1],
	"stew_pot": ["Бульканье в котле", "room", 10, 0],
	"kitchen_talk": ["Тихий разговор", "mess_voice", 11, 1],
	"kitchen_tin": ["Звон котелка", "mess", 8, 0],
	"kitchen_pour": ["Льётся похлёбка", "mess", 7, 0],
	"quarters_latch": ["Стук щеколды", "room", 10, 1],
	"patrol_yawn": ["Зевок", "patrol", 8, 1],
	"patrol_gloves": ["Шорох перчаток", "patrol", 6, 0],
	"patrol_ask1": ["Тихий разговор", "patrol", 11, 2],
	"patrol_reply1": ["Тихий ответ", "patrol", 11, 2],
	"patrol_ask2": ["Тихий разговор", "patrol", 11, 2],
	"patrol_reply2": ["Тихий ответ", "patrol", 11, 2],
	"relief_report1": ["Всё спокойно.", "relief", 12, 2],
	"relief_reply1": ["Я принимаю пост.", "relief", 12, 2],
	"relief_report2": ["Докладывать нечего.", "relief", 12, 2],
	"relief_reply2": ["Ты сменён.", "relief", 12, 2],
	"step_boot": ["Шаги", "steps", 12, 1],
	"step_gravel": ["Хруст щебня", "steps", 9, 1],
	"step_player": ["Шаги", "steps", 12, 1],
	"step_boot_board": ["Шаги по доскам", "steps", 12, 1],
	"step_player_board": ["Шаги по доскам", "steps", 12, 1],
	"floor_creak": ["Скрип половицы", "steps", 9, 1],
	"curtain_soft": ["Шорох занавески", "room", 4, 0],
	"curtain_gust": ["Шорох занавески", "room", 6, 0],
	"cup_clink": ["Звон ложечки", "room", 6, 0],
	"lantern_bail": ["Скрип дужки фонаря", "room", 4, 0],
	"lime_fall": ["Осыпается побелка", "room", 7, 0],
	"enemy_pivot": ["Шорох подошв", "steps", 9, 1],
	"enemy_break_run": ["Бег", "steps", 18, 3],
	"step_paw": ["Стук когтей", "dog", 7, 1],
	"dog_sniff": ["Собака принюхивается", "dog", 9, 2],
	"dog_whine": ["Скулёж", "dog", 16, 2],
	"dog_bark": ["Лай", "dog", 42, 3],
	"door_knock": ["Стук в дверь", "door", 24, 3],
	"door_kick": ["Удар в дверь", "door", 28, 4],
	"door_creak": ["Скрип двери", "door", 10, 1],
	"door_hit": ["Хлопок двери", "door", 12, 2],
	"engine_far": ["Гул мотора", "outside", 90, 1],
	"gunshot_far": ["Далёкий выстрел", "outside", 500, 1],
	"gunfire_burst_far": ["Далёкая очередь", "outside", 500, 1],
	"garrison_thump": ["Близкий взрыв", "outside", 125, 2],
	"pane_rattle": ["Дребезг стекла", "frame", 15, 1],
	"tin_clink": ["Звон посуды", "tin", 8, 1],
	"plaster_fall": ["Сыплется штукатурка", "frame", 11, 1],
	"flare_launch": ["Свист ракеты", "outside", 120, 3],
	"de_speech": ["Немецкая речь", "voice", 17, 2],
	"de_door": ["Окрик по-немецки у двери", "voice", 22, 3],
	"izba_leave": ["Голос уходит к двери", "voice", 17, 2],
	"village_tracks": ["Лязг гусениц", "outside", 105, 1],
	"village_burst": ["Далёкая очередь", "outside", 150, 1],
	"village_strap": ["Скрип ремня", "kit", 8, 1],
	"village_motor": ["Танк на соседней улице", "outside", 55, 2],
	"village_feet": ["Шаги многих людей", "crowd", 32, 1],
	"village_run": ["Торопливый топот", "crowd", 25, 1],
	"village_roof": ["Треск горящей крыши", "embers", 38, 1],
	"de_shout": ["Крик по-немецки", "voice", 30, 3],
	"polizei_speech": ["Голос", "voice", 17, 2],
	"polizei_shout": ["Окрик", "voice", 30, 3],
}

var level: LevelBase
var lines: Array[Dictionary] = []


func attach(scene: LevelBase) -> void:
	level = scene
	name = "Sounds"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	scene.get_node("ActGuide").add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.played.connect(_heard)


func _allowed() -> bool:
	if not GameState.flag("sound_captions") or get_tree().paused or not level.echo_allowed():
		return false
	var boy := level.player
	return is_instance_valid(boy) and not boy.is_input_locked() and not boy.is_seated \
			and not boy.archive_ui.is_open and not TraumaEcho.showing_in(get_tree())


func _heard(id: String, source: AudioStreamPlayer3D) -> void:
	if not CUES.has(id) or not _allowed() or not Sfx.is_world_bus(source.bus):
		return
	var spec: Array = CUES[id]
	var ear := level.player.camera.global_transform
	var offset := source.global_position - ear.origin
	var far := minf(spec[2], source.max_distance) if source.max_distance > 0 else float(spec[2])
	# Don't expose distant patrols through walls. Muting the audio output
	# deliberately leaves captions available to players without sound.
	var muffled := source.bus == Sfx.OCCLUDED_BUS
	if offset.length() > far * (0.55 if muffled else 1.0) or source.volume_db < -48.0:
		return
	var direction := _direction(ear.basis, offset)
	if muffled:
		direction = "приглушённо"
	elif id == "step_boot_board" and level.player.is_hidden \
			and level.player.current_hide_spot.under_floor and offset.length() < 1.7:
		direction = "над головой"
	_add_line(spec, direction)


static func _direction(ear: Basis, offset: Vector3) -> String:
	var flat := Vector2(offset.x, offset.z)
	if flat.length_squared() < 1.0:
		return "рядом"
	var right := Vector2(ear.x.x, ear.x.z).normalized()
	var side := right.dot(flat.normalized())
	if absf(side) > 0.62:
		return "справа" if side > 0 else "слева"
	return "позади" if right.cross(flat) > 0 else "впереди"


func _add_line(spec: Array, direction: String) -> void:
	var slot := -1
	for i in lines.size():
		if lines[i].family == spec[1]:
			slot = i
			break
	if slot == -1 and lines.size() == 2:
		slot = 0 if lines[0].priority <= lines[1].priority else 1
	if slot >= 0 and lines[slot].priority > spec[3]:
		return
	var row := {"text": "%s   ·   %s" % [spec[0], direction], "family": spec[1],
			"priority": spec[3], "left": LIFE}
	if slot < 0:
		lines.append(row)
	else:
		# A run of footfalls should read as one phrase, even near a sector boundary.
		if lines[slot].family == row.family and lines[slot].priority == row.priority \
				and lines[slot].left > LIFE - 0.48 and lines[slot].text != row.text:
			return
		lines[slot] = row
	show()
	queue_redraw()


func _process(delta: float) -> void:
	if lines.is_empty():
		return
	if not _allowed():
		lines.clear()
	else:
		for i in range(lines.size() - 1, -1, -1):
			lines[i].left -= delta
			if lines[i].left <= 0.0:
				lines.remove_at(i)
	visible = not lines.is_empty()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for i in lines.size():
		var line := str(lines[i].text)
		var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var at := Vector2(48, size.y - 54 - HEIGHT - i * (HEIGHT + 6))
		draw_rect(Rect2(at, Vector2(width + 36, HEIGHT)), Palette.INK)
		draw_string(font, at + Vector2(18, 30), line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.PAPER)
