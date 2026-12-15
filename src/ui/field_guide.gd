extends Control
## A read-only view over the active scene. Never synthesizes or consumes input.

const PAPER := Color("f5eddb")
const INK := Color("10181bed")
const ACCENT := Color("a6dfd0")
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


func _process(_delta: float) -> void:
	visible = (GameState.flag("act1_hints") and not get_tree().paused and not level._ending
			and is_instance_valid(boy) and not boy.is_input_locked() and not boy.archive_ui.is_open
			and level.fade.modulate.a < 0.45 and not TraumaEcho.showing_in(get_tree()))
	if not visible:
		return
	_heading = ""
	_detail = ""
	_pin = ""
	_reticle = false
	_rhythm = false
	_update_hint()
	visible = not _heading.is_empty()
	queue_redraw()


func _say(heading: String, detail: String) -> void:
	_heading = heading
	_detail = detail


func _mark(point: Vector3, title: String) -> void:
	_target = point
	_pin = title


func _update_hint() -> void:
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
	if aimed is Pickup and not boy.busy() and (act != 0 or (level.get_node("Invasion") as InvasionSequence).beat == InvasionSequence.Beat.ESCAPE):
		_say("Осмотрите находку", "%s  ·  Взять" % _key("interact"))
		_reticle = true
		return
	match act:
		0: _village(aimed)
		1: _road(aimed)
		2: _garrison(aimed)


func _hidden_hint() -> void:
	var breath := boy.breath
	if breath != null and breath.nearest_enemy_distance() < breath.threat_radius + 1.0:
		_rhythm = true
		var key := _key("hold_breath")
		if breath.holding:
			_say("Дышите в такт сердцу", "В светлой полосе отпустите %s и сразу зажмите снова." % key)
		else:
			_say("Шаги рядом", "Зажмите %s, чтобы задержать дыхание." % key)
		return
	if act == 0:
		var beat := (level.get_node("Invasion") as InvasionSequence).beat
		if beat != InvasionSequence.Beat.ESCAPE:
			if beat in [InvasionSequence.Beat.LEAVE, InvasionSequence.Beat.LINGER, InvasionSequence.Beat.RETURN]:
				_say("Пока оставайтесь в укрытии", "Ещё один осмотр. Дышите свободно, пока тихо.")
			else:
				_say("Дождитесь конца обыска", "Пока шаги далеко, можно отпустить %s." % _key("hold_breath"))
			return
	_say("Рядом тихо", "%s  ·  Выйти из укрытия     %s  ·  Присесть" % [_key("interact"), _key("crouch")])


func _village(aimed: Interactable) -> void:
	var story := level.get_node("Invasion") as InvasionSequence
	var pos := boy.global_position
	if story.beat != InvasionSequence.Beat.ESCAPE:
		var hatch := level.get_node("IzbaA/CellarHatch") as HideSpot
		_reticle = true
		if aimed == hatch:
			_say("Спрячьтесь в подполе", "%s  ·  Открыть люк и спрятаться" % _key("interact"))
		elif aimed is HideSpot:
			_say("Рядом укрытие", "%s  ·  Спрятаться" % _key("interact"))
		else:
			var move := _key("move_forward") if _pad else "%s %s %s %s" % [
					_key("move_forward"), _key("move_left"), _key("move_back"), _key("move_right")]
			_say("Спрячьтесь в подполе", "Подойдите к люку (%s) и посмотрите вниз." % move)
			_mark(hatch.global_position + Vector3.UP * 0.12, "Люк у стола")
	elif Rect2(-3.0, 3.45, 6.0, 5.1).has_point(Vector2(pos.x, pos.z)):
		_say("Выберитесь из избы", "%s  ·  Присядьте и идите к открытой двери." % _key("crouch"))
		_mark((level.get_node("IzbaA/Door") as Node3D).global_position, "Выход")
	else:
		_say("Доберитесь до леса", "Держитесь левее дороги. На опушке остановитесь.")
		_mark(Vector3(clampf(pos.x, -22.0, 0.0), 1.2, -35.0), "Лес")


func _road(aimed: Interactable) -> void:
	var pos := boy.global_position
	if aimed is WireGap:
		_reticle = true
		_say("Лаз под оградой", "%s  ·  Проползти на другую сторону" % _key("interact"))
	elif pos.z > -13.0:
		_say("Пройдите через сгоревшую деревню", "За последними печами начинается поле.")
		_mark(Vector3(0, 1, -24), "Деревня")
	elif pos.z > -44.0:
		_say("Выйдите к полю", "Справа от дороги, за последним домом.")
		_mark(Vector3(7.3, 1, -45), "Поле")
	elif pos.z > -84.0:
		_say("Найдите лаз в ограде", "Ищите голубой отблеск у земли. Смотрите под ноги.")
		_reticle = pos.z < -79.0
		_mark(Vector3(13.0, 0.25, -84.0), "Лаз")
	elif pos.z > -118.0:
		if boy.wound != null and boy.wound.bleeding:
			_say("Рука ранена", "%s  ·  Откройте сумку. Если есть бинт, примените его." % _key("inventory"))
		else:
			_say("Дойдите до перекрёстка", "За стогами снова будет видна дорога.")
		_mark(Vector3(7, 1, -123), "Перекрёсток")
	else:
		_say("За перекрёстком — лес", "Пройдите за первые деревья и остановитесь.")
		_mark(level.forest_zone.global_position, "Опушка")


func _garrison(aimed: Interactable) -> void:
	var passes := level.get_node("PassCheckUI") as PassCheckUI
	if passes.is_open:
		return
	var bundle := level.get_node("Bundle") as Interactable
	var office := level.get_node("Interrogation") as Interrogation
	if office.running:
		var keys := "Крестовина и A" if _pad else "1, 2 или 3"
		_say("Выберите ответ", "%s  ·  Между вопросами рассмотрите вещи в кабинете." % keys)
		return
	if boy.is_seated:
		return
	var stage_name := str(level.call("guide_stage"))
	match stage_name:
		"DUGOUT", "ROAD":
			if str(level.get("chosen_pass")).is_empty():
				_reticle = true
				var help := "Посмотрите на свёрток на столе."
				if aimed == bundle:
					help = "%s  ·  Развернуть свёрток" % _key("interact")
				_say("Выберите пропуск", help)
				_mark(bundle.global_position, "Пропуска")
			else:
				_say("Идите к шлагбауму", "Пропуск уже в сумке. На посту его проверят.")
				_mark((level.get_node("CheckpointZone") as Node3D).global_position, "Пост")
		"CHECKPOINT":
			_say("Дождитесь проверки", "Пропуск проверяют. Нажимать ничего не нужно.")
		"GARRISON":
			var count := (level.get("scouted") as Array).size()
			var title := "Осмотрите гарнизон   ·   %d из 3" % count
			var help := "Задержите взгляд на приметных деталях или идите к выходу."
			_reticle = true
			for node in level.get_node("Scout").get_children():
				var detail := node as GazeTarget
				if detail != null and detail.looking and not detail.done:
					help = "Продолжайте смотреть   ·   %d %%" % int(100 * detail.held / detail.dwell)
					break
			if count >= 3:
				title = "Вы запомнили все три детали"
				help = "Вернитесь на дорогу и пройдите через дальние ворота."
			_say(title, help)
			_mark((level.get_node("ExitZone") as Node3D).global_position, "Выход")
		"RELEASED":
			_say("Идите к лесу", "Перейдите опушку и переведите дух.")
			_mark(level.forest_zone.global_position, "Лес")


func _draw() -> void:
	if _heading.is_empty() or size.x < 160.0:
		return
	var font := ThemeDB.fallback_font
	var w := maxf(font.get_string_size(_heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x,
			font.get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	var width := minf(size.x - 96.0, maxf(460.0, w + 54.0))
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


func _draw_rhythm(width: float) -> void:
	var half := width * 0.5 - 28.0
	var mid := Vector2(48.0 + width * 0.5, 160)
	var band := half * sin(PI * PanicSystem.beat_window() / PanicSystem.beat_period())
	draw_rect(Rect2(mid - Vector2(half, 2), Vector2(half * 2, 4)), Color("637471"))
	draw_rect(Rect2(mid - Vector2(band, 9), Vector2(band * 2, 18)), ACCENT)
	var dot := mid + Vector2.RIGHT * _side * half * sin(PI * PanicSystem.beat_phase)
	draw_circle(dot, 10.0, INK, true, -1.0, true)
	draw_circle(dot, 7.0, PAPER, true, -1.0, true)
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
		if not ahead and absf(direction.x) < 0.1:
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
