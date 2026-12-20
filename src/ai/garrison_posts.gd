extends RefCounted
## Act III only. Check both partners before assigning either. The actual
## performance lives on Gait, downstream of hearing, vision and movement.
const POSTS := ["SentryLeft", "SentryRight", "YardGuard", "GunCrew", "ExitGuard"]
const ROUTINE := [&"helmet", &"check", &"yawn"]
var _guards: Array[Enemy] = []
var _delay := [7.4, 12.6, 1.85, 0.95, 2.46]
var _turn := [0, 2, 1, 0, 2]
var _pause := 1.12
var _exchange := 0
var relieving := false
const RAIN := [&"collar", &"wipe", &"shake"]
var _next_rain := [0,1,2,1,0]
var _rain_delay := [0.61,2.77,0.83,1.76,1.35]


func bind(scene: LevelBase) -> void:
	for key in POSTS:
		_guards.append(scene.get_node(NodePath(key)) as Enemy)


static func _available(man: Enemy, pos: Vector3, limit: float, for_talk := false) -> bool:
	return man.is_physics_processing() and man.gait.is_physics_processing() and man.hold_position \
			and pos.distance_squared_to(man.global_position) < limit * limit and man.gait.at_rest(for_talk)


func clear() -> void:
	for man in _guards:
		if is_instance_valid(man) and is_instance_valid(man.gait) and man.gait.idle.action != &"":
			man.gait.idle.stop()


func sample(level: LevelBase, running: bool, dt: float) -> void:
	var stage: String = level.guide_stage()
	var boy := level.player
	if running or stage not in ["GARRISON", "RELEASED"] or Perception.is_suppressed() \
			or Perception.in_safe_zone() or not level.echo_allowed() or Stealth.staring \
			or not boy.is_physics_processing() or boy.is_input_locked() or not level.get_node("Overlay/Subtitle").text.is_empty():
		clear()
		return
	var pos := boy.global_position
	if stage == "GARRISON" and not relieving and not Sfx.has_local_voice("de_speech"):
		_exchange_at_gate(pos, dt)
	var quiet := GameState.flag("reduce_motion")
	var weather := level.get_node_or_null("FieldScenery/GarrisonWeather")
	var raining: bool = not quiet and weather != null and weather.intensity >= 0.47 \
			and GameState.flag("scenery")
	for i in _guards.size():
		var man := _guards[i]
		var idle := man.gait.idle
		if relieving and i < 2:
			continue
		if idle.action == &"talk":
			continue
		if (idle.action in RAIN and not GameState.flag("scenery")) or quiet or not _available(man, pos, 16.0):
			if idle.action != &"":
				idle.stop()
			continue
		if idle.action == &"":
			# The gunner finishes his first glove rub before reaching for
			# his face. A conversation, search or incoming round takes priority.
			if i < 2 and _exchange == 0 and _pause > 0.0 and _pause < 1.12 \
					and _available(_guards[1-i],pos,13.0,true) and _available(man,pos,13.0,true):
				continue
			if raining and (i != 3 or _turn[i] > 0):
				_rain_delay[i] -= dt
				if _rain_delay[i] <= 0.0:
					idle.start(RAIN[_next_rain[i] % RAIN.size()])
					_next_rain[i] += 1
					_rain_delay[i] = 4.6 + fposmod(2.13*i + 1.17*_next_rain[i],3.7)
				continue
			_delay[i] -= dt
			if _delay[i] <= 0.0:
				idle.start(ROUTINE[_turn[i] % ROUTINE.size()] if man.gait.rifle else &"rub")
				_turn[i] += 1
				_delay[i] = 15.0 + fposmod(5.1 * i + _turn[i] * 3.8, 11.0)


func _exchange_at_gate(pos: Vector3, dt: float) -> void:
	var a := _guards[0]
	var b := _guards[1]
	var first := a.gait.idle
	var second := b.gait.idle
	var near := _available(a, pos, 13.0, true) and _available(b, pos, 13.0, true)
	if first.action == &"talk" or second.action == &"talk":
		if not near or first.action != second.action:
			first.stop()
			second.stop()
		return
	if not near or _exchange >= 2 or first.action != &"" or second.action != &"":
		return
	_pause -= dt
	if _pause > 0.0 or a.global_position.distance_squared_to(b.global_position) > 36.0:
		return
	if not a._can_look_at(b.global_position + Vector3.UP * 1.59) \
			or not b._can_look_at(a.global_position + Vector3.UP * 1.59):
		return
	_exchange += 1
	_pause = 38.0
	first.start(&"talk", "patrol_ask" + str(_exchange), 0.94)
	second.start(&"talk", "patrol_reply" + str(_exchange), -0.91)
