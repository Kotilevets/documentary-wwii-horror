extends Node3D
## One uninterrupted reception per call. Never splice the end of a missed
## transmission onto the beginning of the next one.
const ONSETS := preload("res://src/rendering/mill_operator.gd").ONSETS
const CLIPS := ["intercept_call", "intercept_grid", "intercept_digits"]
const TRANSLATION := ["Я Дрозд.", "Квадрат Дора.", "Четыре. Один."]
const RANGE := 8.0
var parts := 0
var missed := false
var _end := -1.0
var _voice: AudioStreamPlayer3D


func cancel() -> void:
	if is_instance_valid(_voice):
		_voice.stop()
		_voice.queue_free()
	if _end >= 0.0 or parts > 0:
		missed = true
	_voice = null
	_end = -1.0
	parts = 0


func in_range(boy: Player, mouth: Vector3) -> bool:
	return boy.camera.global_position.distance_squared_to(mouth) <= RANGE*RANGE


func advance(before: float, t: float, level: LevelBase, mouth: Vector3) -> bool:
	var boy := level.player
	var clear := not boy.is_input_locked() and not boy.archive_ui.is_open \
			and boy.is_physics_processing() and not Perception.is_suppressed()
	for i in ONSETS.size():
		if before >= ONSETS[i] or t < ONSETS[i]:
			continue
		if i == 0:
			cancel()
			missed = false
		if not clear or not in_range(boy,mouth) or Sfx.is_occluded(mouth):
			missed = true
			continue
		_voice = Sfx.play_at(CLIPS[i],mouth,1.0,self,true)
		if not _voice or _voice.bus != Sfx.WORLD_BUS:
			missed = true
			continue
		if not GameState.flag("sound_captions"):
			level._say("Связист  ·  «%s»" % TRANSLATION[i],1.79)
		if not missed and parts == i:
			# Ignore the short radio tail, after the last spoken syllable.
			_end = t + _voice.stream.get_length() - 0.06
	if _end < 0.0:
		return false
	if not clear or not in_range(boy,mouth) or Sfx.is_occluded(mouth):
		_end = -1.0
		missed = true
	elif t >= _end:
		_end = -1.0
		parts += 1
		return parts == CLIPS.size()
	return false
