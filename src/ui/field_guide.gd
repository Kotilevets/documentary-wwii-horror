extends Control
## A read-only view over the active scene. Never synthesizes or consumes input.

const Meter := preload("res://src/ui/breath_meter.gd")
const PAPER := Meter.PAPER
const INK := Meter.INK
const ACCENT := Meter.ACCENT
var _result := ""
var _timing := ""
var _result_left := 0.0
var level: LevelBase
var boy: Player
var act: int
var _pad := false
var _side := 1.0
var _heading := ""
var _detail := ""
var _pin := ""
var _target := Vector3.ZERO
var _rhythm := false
var _warning := ""
var _reticle := false


func attach(scene: LevelBase) -> void:
	level = scene
	boy = level.player
	act = GameState.act_index(level.scene_file_path)
	var canvas := CanvasLayer.new()
	canvas.name = "ActGuide"
	canvas.layer = 8
	scene.add_child(canvas)
	name = "Hints"
	canvas.add_child(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	PanicSystem.heartbeat.connect(_beat)
	if boy.breath != null:
		boy.breath.sound_made.connect(_breath_result)
	visible = false


func _beat() -> void:
	_side = -_side


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		_pad = false


func _key(action: String) -> String:
	if _pad:
		return str(Controls.PAD_NAMES.get(action, action))
	return Controls.key_name(Controls.key_of(action))


func _breath_result(kind: String, _loudness: float) -> void:
	if not visible or not _rhythm or not boy.is_hidden or boy.satchel.is_open or get_tree().paused:
		return
	match kind:
		"sip": _result = "Тихий вдох"
		"exhale": _result = "Громкий выдох"
		"sob": _result = "Всхлип"
		_: return
	# Record the phase when the release was judged, before the next beat.
	_timing = ""
	if kind == "exhale":
		_timing = "Поздно. " if PanicSystem.beat_phase <= 0.5 else "Рано. "
	_result_left = 0.85


func _process(delta: float) -> void:
	visible = (GameState.flag("act1_hints") and not get_tree().paused and not level._ending
			and is_instance_valid(boy) and not boy.seized and not boy.crawling and not boy.archive_ui.is_open
			and level.fade.modulate.a < 0.45 and not TraumaEcho.showing_in(get_tree()))
	if not visible:
		_result_left = 0.0
		_rhythm = false
		return
	_result_left = maxf(0.0, _result_left - delta)
	_heading = ""
	_detail = ""
	_pin = ""
	_reticle = false
	_rhythm = false
	_warning = ""
	_update_hint()
	if not _rhythm:
		_result_left = 0.0
	visible = not _heading.is_empty()
	queue_redraw()


func _say(heading: String, detail: String) -> void:
	_heading = heading
	_detail = detail


func _mark(point: Vector3, title: String) -> void:
	_target = point
	_pin = title


func _update_hint() -> void:
	if boy.satchel.is_open:
		_satchel_hint()
		return
	if boy.wound != null and boy.wound.is_binding():
		_say("Идёт перевязка", "Подождите ещё %d с." % ceili(boy.wound.binding))
		return
	var aimed := boy.interact_ray.get_collider() as Interactable
	if aimed != null and not aimed.can_interact(boy):
		aimed = null
	if boy.is_hidden:
		_hidden_hint()
		return
	if level._in_forest:
		if level._pursued():
			_say("Останьтесь в лесу", "Уйдите из виду и дождитесь тишины.")
		else:
			var left := ceili(maxf(0.0, level.forest_calm_needed - level._forest_calm))
			_say("Переведите дух", "Побудьте среди деревьев ещё %d с." % left)
		return
	if aimed is Pickup and not boy.busy() and _can_offer_pickup():
		var item := (aimed as Pickup).item
		var name_text := item.display_name if item != null else "Находка"
		var action := "Взять и прочитать" if item != null and item.document_id != "" else "Взять"
		_say(name_text, "%s  ·  %s" % [_key("interact"), action])
		_reticle = true
		return
	match act:
		0: _village(aimed)
		1: _road(aimed)
		2: _garrison(aimed)


func _can_offer_pickup() -> bool:
	if act != 0:
		return true
	# The table is usable during the quiet evening. On a retry he has
	# just two seconds before the flare, so the hatch takes priority.
	var beat := (level.get_node("Invasion") as InvasionSequence).beat
	return beat == InvasionSequence.Beat.ESCAPE or (beat == InvasionSequence.Beat.PROLOGUE and not level.again)


func _satchel_hint() -> void:
	var close := "%s  ·  Закрыть" % _key("inventory")
	var item := boy.satchel.selected_item()
	if item == null:
		_say("Сумка пуста", close)
		return
	var choose := "Крестовина" if _pad else "%s / %s" % [_key("move_left"), _key("move_right")]
	var action := ""
	if item.document_id != "":
		action = "%s  ·  Прочитать" % _key("interact")
	elif item.id == "bread":
		action = "%s  ·  Съесть" % _key("interact") if boy.hunger != null and boy.hunger.wants_bread() else "Пока сыт"
	elif item.id == "bandage":
		action = "%s  ·  Перевязать руку" % _key("interact") if boy.wound != null and boy.wound.bleeding else "Рука цела"
	elif item.id == "forged_pass":
		action = "На посту пропуск проверят сами"
	var count := Inventory.count(item.id)
	var title := item.display_name + ("   × %d" % count if count > 1 else "")
	var options := PackedStringArray()
	if not action.is_empty():
		options.append(action)
	if Inventory.items().size() > 1:
		options.append(choose + "  ·  Выбрать")
	options.append(close)
	_say(title, "     ".join(options))


func _hidden_hint() -> void:
	var breath := boy.breath
	var beat := InvasionSequence.Beat.ESCAPE
	if act == 0:
		beat = (level.get_node("Invasion") as InvasionSequence).beat
	# Warn a metre early on approach. At the false departure the soldier
	# stops 6.75 m from the hatch. Only ask for a hold if someone (including
	# the dog) is actually close enough to trigger the breathing challenge.
	var lead := 0.0 if beat == InvasionSequence.Beat.LINGER else 1.0
	if breath != null and breath.nearest_enemy_distance() < breath.threat_radius + lead:
		_rhythm = true
		match beat:
			InvasionSequence.Beat.LEAVE, InvasionSequence.Beat.LINGER:
				_warning = "Пока не выходите"
			InvasionSequence.Beat.RETURN:
				_warning = "Повторный обыск"
				if boy.current_hide_spot != null and boy.current_hide_spot.under_floor:
					_warning = "Он вернулся" if level.get("saw_return") else "%s · Смотреть в щель" % _key("lean")
		var key := _key("hold_breath")
		if breath.recovering():
			_result_left = 0.0
			_say("Воздух кончился", "Переведите дух. Сейчас задержать дыхание нельзя.")
		elif breath.holding:
			_say("Дышите в такт сердцу", "Точка в полосе — отпустите %s и сразу зажмите снова." % key)
		else:
			_say("Шаги рядом", "Зажмите %s, чтобы задержать дыхание." % key)
		if _result_left > 0.0:
			_heading = _result
			_detail = _timing + _detail
		return
	if act == 0:
		if beat == InvasionSequence.Beat.PROLOGUE:
			_say("Вы в укрытии", "Дышите свободно. В паузе (%s) есть тренировка дыхания." % ("Start" if _pad else "Esc"))
			return
		if beat in [InvasionSequence.Beat.INVASION, InvasionSequence.Beat.KNOCK]:
			_say("Шаги приближаются", "Когда появится шкала дыхания, зажмите %s." % _key("hold_breath"))
			return
		if beat != InvasionSequence.Beat.ESCAPE:
			if beat == InvasionSequence.Beat.LINGER and boy.current_hide_spot != null and boy.current_hide_spot.under_floor:
				_say("Пока не выходите", "Отпустите %s. Чтобы смотреть в щель, держите %s." % [
						_key("hold_breath"), _key("lean")])
			elif beat in [InvasionSequence.Beat.LEAVE, InvasionSequence.Beat.LINGER]:
				_say("Пока не выходите", "Обыск ещё не закончен. Можно отпустить %s." % _key("hold_breath"))
			elif beat == InvasionSequence.Beat.RETURN:
				_say("Повторный обыск", "Оставайтесь в укрытии до конца осмотра.")
			else:
				_say("Дождитесь конца обыска", "Пока шаги далеко, можно отпустить %s." % _key("hold_breath"))
			return
	if level._pursued():
		_say("Вас ищут", "Оставайтесь в укрытии, пока поиски не прекратятся.")
		return
	# HideSpot samples care before moving him out. Crouching afterwards
	# cannot reduce the noise of the lid.
	if boy.care() < 1.0:
		_say("Рядом тихо", "%s  ·  Тихо выйти из укрытия" % _key("interact"))
	else:
		_say("Рядом тихо", "%s, затем нажмите %s, чтобы выйти тише." % [_crouch_action(), _key("interact")])


func _crouch_action() -> String:
	var action := "Нажмите" if GameState.flag("crouch_toggle") else "Зажмите"
	return "%s %s" % [action, _key("crouch")]


func _village(aimed: Interactable) -> void:
	var story := level.get_node("Invasion") as InvasionSequence
	var pos := boy.global_position
	if story.beat != InvasionSequence.Beat.ESCAPE:
		var hatch := level.get_node("IzbaA/CellarHatch") as HideSpot
		var quiet := story.beat == InvasionSequence.Beat.PROLOGUE and not level.again
		_reticle = true
		if aimed == hatch:
			_say("Спрячьтесь в подполе", "%s  ·  Открыть люк и спрятаться" % _key("interact"))
		elif aimed is HideSpot:
			_say("Рядом укрытие", "%s  ·  Спрятаться" % _key("interact"))
		elif aimed == story.door.latch and not story.door.is_open:
			_say("Не открывайте дверь", "Отойдите от двери и найдите люк в полу у стола.")
			_mark(hatch.global_position + Vector3.UP * 0.12, "Люк")
		elif quiet and story._timer < story.prologue_time * 0.4 and not level.get("saw_fire"):
			var sound := "Гул за окном с лошадкой" if GameState.flag("scenery") else "Гул за окном"
			_say(sound, "Укрыться можно в подполе. Люк у стола.")
		elif pos.distance_squared_to(hatch.global_position) < 1.4 * 1.4:
			var look := "Правым стиком" if _pad else "Мышью"
			_say("Люк у ваших ног", "Посмотрите вниз. %s наведите точку на люк и нажмите %s." % [look, _key("interact")])
			_mark(hatch.global_position + Vector3.UP * 0.12, "Люк")
		else:
			var move := _key("move_forward") if _pad else "%s %s %s %s" % [
					_key("move_forward"), _key("move_left"), _key("move_back"), _key("move_right")]
			var title := "Найдите люк в подпол" if quiet else "Спрячьтесь в подполе"
			_say(title, "Подойдите к люку (%s) и посмотрите вниз." % move)
			_mark(hatch.global_position + Vector3.UP * 0.12, "Люк у стола")
	else:
		_escape(aimed)


func _escape(aimed: Interactable) -> void:
	var pos := boy.global_position
	var ground := Vector2(pos.x, pos.z)
	var threshold := (level.get_node("Spawns/Doorway") as Node3D).global_position
	if absf(pos.x) < 3.0 and pos.z > threshold.z and pos.z < 8.55:
		var door := level.get_node("IzbaDoor") as IzbaDoor
		if not door.is_open:
			_reticle = true
			var hint := "Наведите точку на щеколду."
			if aimed == door.latch:
				hint = "%s  ·  Открыть дверь" % _key("interact")
			_say("Дверь закрыта", hint)
			_mark(door.latch.global_position, "Щеколда")
		else:
			var step := "" if boy.is_crouching else "%s, чтобы присесть. " % _crouch_action()
			# From the cellar, a straight line to the opening runs into
			# the kicked-in leaf. Clear its tip in the aisle by the stove,
			# line up with the opening and only then turn towards the yard.
			var aisle := (level.get_node("Invasion/LookBack") as Node3D).global_position
			var beside_leaf := pos.x < door.global_position.x
			if beside_leaf or (pos.z > aisle.z - 0.4 and pos.x < threshold.x - 0.3):
				threshold.z = aisle.z
				if absf(pos.z - aisle.z) > 0.4:
					threshold.x = aisle.x
				step += "Обойдите открытую дверь."
			else:
				threshold.z -= 0.35
				step += "Осмотритесь и выйдите, когда путь свободен."
			_say("Выберитесь из избы", step)
			_mark(threshold + Vector3.UP * 0.75, "Выход")
	elif aimed is HideSpot:
		_reticle = true
		_say("Рядом укрытие", "%s  ·  Спрятаться" % _key("interact"))
	elif Rect2(9.0, -6.5, 6.0, 5.0).has_point(ground):
		_say("Выйдите из сарая", "В сене можно спрятаться. Когда стихнут шаги, идите к воротам.")
		_mark((level.get_node("Barn/Gate") as Node3D).global_position, "Ворота")
	elif pos.z > 0.0 and pos.z <= threshold.z and pos.x > -3.0 and pos.x < 4.0:
		_say("К сгоревшей избе", "Оставьте дорогу справа. Двигайтесь пригнувшись, когда путь свободен.")
		_mark((level.get_node("Spawns/Ruin") as Node3D).global_position + Vector3.UP, "К пепелищу")
	else:
		_say("Доберитесь до леса", "Держитесь левее дороги. На опушке остановитесь.")
		_mark(Vector3(clampf(pos.x, -22.0, 0.0), 1.2, -35.0), "Лес")


func _road(aimed: Interactable) -> void:
	var pos := boy.global_position
	if aimed is WireGap:
		_reticle = true
		var direction := "Вернуться в поле" if (aimed as WireGap).side_of(pos) < 0.0 else "Проползти под проволокой"
		_say("Лаз под оградой", "%s  ·  %s. Можно поранить руку." % [_key("interact"), direction])
	elif pos.z > -13.0:
		_say("Пройдите через сгоревшую деревню", "За последними печами начинается поле.")
		_mark(Vector3(0, 1, -24), "Деревня")
	elif pos.z > -62.0 and pos.x < 5.5 and pos.z < -39.0:
		# The hedge runs from z -40 to -82. Approach its end from the road.
		_say("Вернитесь к краю изгороди", "Пройдите вдоль изгороди обратно к печам и обогните её.")
		_mark(Vector3(3.8, 1, -37.5), "Поворот")
	elif pos.z < -17. and pos.z > -29. and pos.x < 2.5 and level.has_node("Layout/Pickup_bread"):
		var loaf := level.get_node("Layout/Pickup_bread") as Pickup
		_say("Печь слева от дороги", "В печи мог остаться хлеб. Дальше идите вдоль дороги к полю.")
		_mark(loaf.global_position, "Печь")
		_reticle = pos.distance_squared_to(loaf.global_position) < 7.84
	elif pos.z > -44.5:
		_field_approach(pos)
	elif pos.x >= 8.0 and pos.x < 12.0 and pos.z > -46.0:
		# There is room between the fallen beam and the first live wire.
		# Point along that strip before showing the distant gap.
		_say("Впереди растяжки", "%s  ·  Присядьте и пройдите вдоль края поля к изгороди." % _key("crouch"))
		_mark((level.get_node("Spawns/Field") as Node3D).global_position + Vector3.UP, "К изгороди")
	elif pos.x < 5.5 and pos.z <= -62.0 and pos.z > -84.0:
		_say("Проход в ограде", "Ограда прерывается у дороги. Прежде чем идти, осмотритесь.")
		_mark(Vector3(0, 1, -85), "Дорога")
	elif pos.z > -84.0:
		# The first live wire starts at x 8.5. Only offer the bandage
		# from the lane, never through the hedge or across the wire.
		if pos.x < 8.0 and pos.z >= -51.0 and not Inventory.has_item("bandage"):
			var supply := level.get_node_or_null("Layout/Pickup_bandage") as Pickup
			if supply != null and not supply.is_queued_for_deletion() and supply.is_visible_in_tree() and pos.distance_squared_to(supply.global_position) <= 36.0:
				_say("Рядом бинт", "Можно взять его или идти дальше. Впереди растяжки.")
				_mark(supply.global_position, "Бинт")
				_reticle = pos.distance_squared_to(supply.global_position) < 7.84
				return
		var gap := level.get_node("Layout/FieldWire/WireGap") as WireGap
		_reticle = pos.distance_squared_to(gap.global_position) < 16.0
		if _reticle:
			_say("Найдите лаз в ограде", "Посмотрите вниз на голубую подпорку под проволокой.")
		elif boy.is_crouching:
			_say("Обходите растяжки", "Ищите тонкие нити между колышками. Метка показывает цель вдали.")
		else:
			var key := _key("crouch")
			var action := "Нажмите" if GameState.flag("crouch_toggle") else "Удерживайте"
			_say("В поле растяжки", "%s %s. Нити видны только вблизи, если присесть." % [action, key])
		_mark(gap.global_position + Vector3.UP * 0.25, "Лаз")
	elif pos.z > -118.0:
		var october := level.get_node_or_null("October")
		if october != null and october.available:
			_reticle = true
			var help := "Удерживайте %s, чтобы отдать свой хлеб. Можно пройти мимо." % _key("interact")
			if october.holding > 0.:
				help = "Держите %s ещё %.1f с. Отпустите, чтобы передумать." % [_key("interact"), maxf(.0, october.HOLD - october.holding)]
			_say("Женщина у проволоки", help)
			return
		if boy.wound != null and boy.wound.bleeding:
			if Inventory.has_item("bandage"):
				_say("Рука ранена", "%s  ·  Откройте сумку и выберите бинт." % _key("inventory"))
			else:
				_say("Бинта в сумке нет", "Идите от стога к стогу, когда луч прожектора уйдёт.")
		elif october != null and not october.gave_bread and Inventory.has_item("bread") and pos.z < -102. and pos.x < 15.:
			_say("У ограды просят хлеба", "Когда часовой отойдёт, присядьте на краю дороги и посмотрите на женщину.")
			_mark(october.FACE, "У проволоки")
			return
		else:
			_say("Дойдите до перекрёстка", "Переждите за стогом. В луче прожектора приседание не спасёт.")
		_mark(Vector3(7, 1, -123), "Перекрёсток")
	else:
		if pos.z < -126. and pos.x > 3.:
			_say("Люди на опушке", "Справа шалаш. Можно прислушаться или идти дальше в лес.")
		else:
			_say("За перекрёстком — лес", "Пройдите за первые деревья и остановитесь.")
		_mark(level.forest_zone.global_position, "Опушка")


func _field_approach(pos: Vector3) -> void:
	# Cross between the last two rows, then go around the final stove
	# and its fallen beam. A straight line to Spawns/Field crosses both.
	if pos.x < 5.5 and pos.z > -36.5:
		_say("Идите вдоль дороги", "Перед последней печью справа будет поворот к полю.")
		_mark(Vector3(3.6, 1, -37.5), "Поворот")
	elif pos.x < 9.9 and pos.z > -40.0:
		_say("Сверните к полю", "Пройдите между двумя последними печами.")
		_mark(Vector3(10.5, 1, -37.5), "Между печами")
	else:
		_say("Выйдите к полю", "Обогните последнюю печь. За ней начинаются растяжки.")
		_mark(Vector3(10.5, 1, -45.0), "Поле")


func _garrison(aimed: Interactable) -> void:
	var passes := level.get_node("PassCheckUI") as PassCheckUI
	if passes.is_open:
		return
	var bundle := level.get_node("Bundle") as Interactable
	var office := level.get_node("Interrogation") as Interrogation
	if office.running:
		if office.waybill.active and office.waybill.looking:
			_reticle = true
			_say("Прочитайте приказ", "Задержите взгляд   ·   %d%%" % int(100 * office.waybill.held / office.waybill.dwell))
		elif office.packet.active and office.packet.looking:
			_reticle = true
			_say("Осмотрите сумку", "Задержите взгляд   ·   %d%%" % int(100 * office.packet.held / office.packet.dwell))
		elif office.accepting_answers():
			var keys := "Крестовина, затем A" if _pad else "1, 2, 3 или стрелки и %s" % _key("interact")
			_say("Выберите ответ", keys + ("   ·   Без таймера" if GameState.flag("untimed_interview") else ""))
		elif office.waybill.active:
			_reticle = true
			var hint := "Рассмотрите сумку и бланк справа от неё." if office.packet.active else "Задержите взгляд на бланке справа от сумки."
			_say("Осмотритесь", hint)
		elif office.packet.active:
			_reticle = true
			_say("Осмотритесь", "Задержите взгляд на сумке у лампы.")
		else:
			_reticle = true
			_say("Осмотритесь", "Задержите взгляд на вещи в кабинете, чтобы успокоиться.")
		return
	if boy.is_seated:
		return
	var stage_name := str(level.call("guide_stage"))
	match stage_name:
		"DUGOUT", "ROAD":
			var link := level.get_node_or_null("Connection")
			if link != null:
				if aimed == link.cloth.item and not link.took_cloth:
					_reticle = true
					_say("Тряпица для соли", "%s  ·  Сложить в карман. Можно оставить на столе." % _key("interact"))
					return
				if link.briefing and aimed != bundle:
					return
			var has_pass := not str(level.get("chosen_pass")).is_empty()
			var doorway := Vector3(0, 1, 3.8)
			if not has_pass and boy.global_position.z < doorway.z:
				_say("Вернитесь за пропуском", "В землянке на столе лежит свёрток.")
				_mark(doorway, "Вход")
			elif not has_pass:
				_reticle = true
				var help := "Посмотрите на свёрток на столе."
				if aimed == bundle:
					help = "%s  ·  Развернуть свёрток" % _key("interact")
				_say("Выберите пропуск", help)
				_mark(bundle.global_position, "Пропуска")
			elif boy.global_position.z > doorway.z:
				_say("Выйдите из землянки", "Тропой к посту. На столе осталась тряпица для соли." if link and not link.took_cloth else "Пропуск в сумке. За дверью начинается тропа к посту.")
				_mark(doorway, "Выход")
			else:
				_say("Идите к шлагбауму", "Пропуск уже в сумке. На посту его проверят.")
				_mark((level.get_node("CheckpointZone") as Node3D).global_position, "Пост")
		"CHECKPOINT":
			_say("Дождитесь проверки", "Пропуск проверяют. Нажимать ничего не нужно.")
		"GARRISON":
			var link := level.get_node_or_null("Connection")
			if link and not link.saw_leaf and link.action < 3.5 and boy.global_position.z < -55.5 and boy.global_position.z > -63.8 and boy.global_position.x < 3.5:
				_say("За углом слышен шёпот", "Посмотрите на стену избы слева. Можно идти дальше.")
				return
			_scouting(Stealth.in_restricted())
		"RELEASED":
			var mill := level.get_node_or_null("MillDetour")
			if mill != null and mill.changing:
				return
			if mill != null and mill.visiting:
				_mill_guide(mill)
				return
			if mill != null:
				if mill.near_sign():
					_say("Развилка", "%s  ·  Свернуть к лесопилке. Прямо через лес — в отряд." % _key("interact"))
				else:
					_say("Развилка", "К своим идите прямо. Чтобы проверить маршрут, подойдите к указателю справа.")
					_mark(mill.FORK + Vector3.UP*2.0, "Лесопилка")
				return
			_say("Идите к лесу", "Перейдите опушку и переведите дух.")
			_mark(level.forest_zone.global_position, "Лес")


func _mill_guide(mill: Node) -> void:
	var cargo := mill.cargo as GazeTarget
	var heard: bool = level.scouted.has("Intercept")
	if (cargo.done and heard) or boy.global_position.z > mill.TRAIL.z - 1.0:
		_say("Вернитесь в отряд", "За штабелями уходит тропа в лес.")
		if level.subtitle.text.is_empty() or not boy.camera.is_position_behind(mill.TRAIL):
			_mark(mill.TRAIL, "К своим")
	elif not heard and mill.clock >= mill.READY and (cargo.done or mill.clock >= 41.35):
		var radio = mill.transmission
		if not radio.in_range(boy,mill.delivery.mouth()):
			_say("Голос за пилой", "Подойдите ближе к столу. Уйти можно по тропе за спиной.")
			_mark(mill.delivery.focus(), "Связист")
		elif radio.missed:
			_say("Не расслышал", "Останьтесь у брёвен. Связист повторит передачу.")
		else:
			_say("Перехват", "Запомните позывной и квадрат. Расслышано   ·   %d / 3" % radio.parts)
	elif cargo.done:
		_say("У рации", "Связист настраивается. Прислушайтесь, прежде чем уйти.")
	elif cargo.active:
		_reticle = true
		var detail := "Задержите взгляд на открытом ящике."
		if cargo.looking:
			detail = "Рассмотрите содержимое   ·   %d%%" % int(100 * cargo.held / cargo.dwell)
		_say("Ящик № 27", detail)
		if not cargo.looking:
			_mark(cargo.global_position, "Ящик")
	elif mill.clock >= mill.Delivery.REVEAL:
		_say("Ящик открыт", "Шагните в сторону, чтобы заглянуть внутрь.")
	else:
		_say("Лесопилка", "Проследите за разгрузкой семёрки. Тропа к своим позади вас.")


func _scouting(in_yard: bool) -> void:
	# Recall the briefing without
	# pointing at invisible targets or giving away patrol positions.
	if in_yard:
		_say("Во дворе пропуск не действует", "Вернитесь на улицу через проход в ограде.")
		_mark(Vector3(10, 1, -72), "На улицу")
		return
	var found := level.get("scouted") as Array
	var names: Dictionary = (level.get("briefing") as Dictionary).get("scout_names", {})
	var left := PackedStringArray()
	var looking: GazeTarget
	var orders: Array = level.call("scout_targets")
	_reticle = true
	for detail: GazeTarget in orders:
		if found.has(str(detail.name)):
			continue
		left.append(str(names.get(str(detail.name), "деталь")))
		if detail.looking and not detail.done:
			looking = detail
	# Optional clues appear only during an actual observation. They never
	# enter the commander's list of outstanding orders.
	for id in ["Radio", "Seven", "Dispatch"]:
		var extra := level.get_node_or_null(id) as GazeTarget
		if extra and extra.active and extra.looking and not extra.done:
			looking = extra
			break
	var title := "Осмотрите гарнизон   ·   %d из %d" % [orders.size() - left.size(), orders.size()]
	if looking:
		var focus := str(names.get(str(looking.name), "деталь"))
		if looking.name == &"Dispatch" and level.get("saw_courier"):
			focus = "передача сумки"
		_say(title, "Продолжайте смотреть   ·   %s   ·   %d %%" % [
				focus, int(100 * looking.held / looking.dwell)])
		return
	var gate := (level.get_node("ExitZone") as Node3D).global_position
	if left.is_empty():
		_say("Вы запомнили все три детали", "Вернитесь на дорогу и пройдите через дальние ворота.")
		_mark(gate, "Выход")
	elif boy.global_position.z < gate.z + 7.0:
		_say("У ворот разведка закончится", "Можно уйти или продолжить осмотр   ·   " + ", ".join(left))
		_mark(gate, "Уйти")
	else:
		_say(title, "Задержите взгляд на цели   ·   " + ", ".join(left))


func _draw() -> void:
	if _heading.is_empty() or size.x < 160.0:
		return
	var font := ThemeDB.fallback_font
	var width := _panel_width(font)
	var h := 168.0 if _rhythm else 100.0
	draw_rect(Rect2(48, 48, width, h), INK)
	draw_rect(Rect2(48, 48, 3, h), ACCENT)
	draw_string(font, Vector2(72, 87), _heading, HORIZONTAL_ALIGNMENT_LEFT, width - 36, 26, PAPER)
	draw_string(font, Vector2(72, 123), _detail, HORIZONTAL_ALIGNMENT_LEFT, width - 36, 22, ACCENT)
	if _rhythm:
		_draw_rhythm(width)
	if _reticle:
		draw_circle(size * 0.5, 5.0, INK, true, -1.0, true)
		draw_circle(size * 0.5, 3.0, PAPER, true, -1.0, true)
	if not _pin.is_empty():
		_draw_pin(font)


func _panel_width(font: Font) -> float:
	# The target must not move when the key, instruction or result changes.
	if _rhythm:
		return minf(size.x - 96.0, Meter.WIDTH)
	var w := maxf(font.get_string_size(_heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x,
			font.get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	return minf(size.x - 96.0, maxf(460.0, w + 54.0))


func _draw_rhythm(width: float) -> void:
	# Breath feedback replaces the heading. Keep the second search legible
	# through both successful and noisy releases, without moving the meter.
	if not _warning.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(48 + width - 318, 87), _warning,
				HORIZONTAL_ALIGNMENT_RIGHT, 294, 21, PAPER)
	Meter.draw_track(self, Vector2(48.0 + width * 0.5, 160), width - 56.0,
			PanicSystem.beat_phase, _side, PanicSystem.beat_period())
	draw_string(ThemeDB.fallback_font, Vector2(72, 201), "Воздух", HORIZONTAL_ALIGNMENT_LEFT, 96, 19, PAPER)
	draw_rect(Rect2(166, 190, width - 146.0, 6), Color("42504e"))
	draw_rect(Rect2(166, 190, (width - 146.0) * boy.breath.air, 6), ACCENT)


func _draw_pin(font: Font) -> void:
	var cam := boy.camera
	var centre := size * 0.5
	var offset := cam.to_local(_target)
	var ahead := offset.z < -0.02
	var point := cam.unproject_position(_target) if ahead else centre
	var bounds := Rect2(Vector2(130, 212), size - Vector2(260, 312))
	var on_screen := ahead and bounds.has_point(point)
	if not on_screen:
		var direction := point - centre if ahead else Vector2(offset.x, -offset.y)
		# A target directly underfoot calls for looking down, not turning
		# around. Resolve the left/right tie only for a target behind us.
		if not ahead and absf(direction.x) < 0.1 and offset.z > absf(offset.y):
			direction = Vector2.RIGHT
		direction = direction.normalized()
		var edge := bounds.size * 0.5
		var scale_to_edge := maxf(absf(direction.x) / maxf(1, edge.x), absf(direction.y) / maxf(1, edge.y))
		point = bounds.get_center() + direction / maxf(0.0001, scale_to_edge)
		var wing := direction.orthogonal() * 9.0
		draw_colored_polygon(PackedVector2Array([point + direction * 16.0,
				point - direction * 7.0 + wing, point - direction * 7.0 - wing]), ACCENT)
	else:
		draw_arc(point, 13.0, 0, TAU, 28, INK, 6.0, true)
		draw_arc(point, 13.0, 0, TAU, 28, ACCENT, 3.0, true)
	var label_w := font.get_string_size(_pin, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 24
	var top := point + Vector2(-label_w * 0.5, 24.0)
	draw_rect(Rect2(top, Vector2(label_w, 36)), INK)
	draw_string(font, top + Vector2(12, 26), _pin, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, PAPER)
