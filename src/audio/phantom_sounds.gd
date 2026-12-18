class_name PhantomSounds
extends Node
## Panic borrows a child's footsteps or a distant bark. Only the boy hears
## them. No stimulus, alert cue, enemy voice or change to the panic level.

signal phantom_played(id: String, position: Vector3)

@export var threshold: float = 0.55
## Seconds between episodes at threshold and at full panic.
@export var interval_calm: float = 14.0
@export var interval_panic: float = 5.0

# A spike from 1.0 decays below threshold in 7.5 s. Waiting eight seconds
# *above* threshold used to miss even that first opportunity.
const SETTLE := 3.0
var _timer := SETTLE
var _rng := RandomNumberGenerator.new()
var _last_bark := false
var _follow_in := -1.0
var _next_foot := Vector3.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_follow_in = -1.0
		_timer = maxf(_timer, SETTLE)


func _process(delta: float) -> void:
	var p := get_parent() as Player
	if p == null or get_tree().paused:
		return
	_timer -= delta
	if PanicSystem.level < threshold or p.is_hidden or p.is_seated or p.is_input_locked() \
			or p.busy() or (p.breath != null and (p.breath.holding or p.breath.recovering())):
		_follow_in = -1.0
		_timer = maxf(_timer, SETTLE)
		return
	if _follow_in >= 0.0:
		if not _still_behind(p):
			_follow_in = -1.0
			return
		_follow_in -= delta
		if _follow_in <= 0.0:
			_follow_in = -1.0
			if _clear(p):
				_footfall(_next_foot, 0.32)
		return
	if _timer > 0.0:
		return
	if not _clear(p):
		_timer = SETTLE
		return
	var k := inverse_lerp(threshold, 1.0, PanicSystem.level)
	_timer = lerpf(interval_calm, interval_panic, k) * _rng.randf_range(0.7, 1.3)
	play_one(p)


# Only look through groups at a sound's due time. Leave the breath exercise,
# a genuine pursuit, the opening search and scripted dialogue unambiguous.
func _clear(p: Player) -> bool:
	if Sfx.world_volume <= 0.001 or Perception.is_suppressed() or Perception.in_safe_zone() \
			or Perception.sepia > 0.0 or TraumaEcho.running_in(get_tree()):
		return false
	if p.breath != null and p.breath.nearest_enemy_distance() < p.breath.threat_radius:
		return false
	var level := p.get_parent() as LevelBase
	if level != null:
		if level._in_forest or (level.fade != null and level.fade.modulate.a > 0.01) or level._pursued():
			return false
		var invasion := level.get_node_or_null("Invasion") as InvasionSequence
		if invasion != null and invasion.beat != InvasionSequence.Beat.ESCAPE:
			return false
		if level.has_method("guide_stage") and not level.echo_allowed():
			return false
	return true


func play_one(p: Player) -> void:
	var behind := p.head.global_transform.basis.z
	behind.y = 0.0
	behind = behind.normalized() if behind.length() > 0.01 else Vector3.BACK
	var side := _rng.randf_range(-0.75, 0.75)
	var direction := (behind + behind.cross(Vector3.UP) * side).normalized()
	_last_bark = not _last_bark and _rng.randf() < 0.4
	if _last_bark:
		_follow_in = -1.0
		var bark := p.global_position + direction * _rng.randf_range(18.0, 30.0) + Vector3.UP * 0.6
		_sound("dog_bark", bark, 0.35)
		return
	var indoors := BoardFloor.at(get_tree(), p.global_position) != null
	var distance := _rng.randf_range(1.7, 2.6) if indoors else _rng.randf_range(2.5, 4.5)
	var first := p.global_position + direction * distance
	var level := p.get_parent() as LevelBase
	var pair := PanicSystem.level >= 0.75 and level != null and level.echo_allowed() and _rng.randf() < 0.5
	_start_steps(first, direction, pair)


func _start_steps(first: Vector3, direction: Vector3, pair: bool) -> void:
	# Fix both prints in world space before the first sound. There is only
	# one possible follow-up and it shares the initial episode's cooldown.
	_follow_in = -1.0
	if pair:
		var across := 0.19 if _rng.randf() < 0.5 else -0.19
		_next_foot = first - direction * 0.48 + direction.cross(Vector3.UP) * across
		_follow_in = _rng.randf_range(0.49, 0.72)
	_footfall(first, 0.45)


func _still_behind(p: Player) -> bool:
	var offset := _next_foot - p.global_position
	offset.y = 0.0
	return offset.length_squared() >= 1.0 and offset.dot(p.head.global_transform.basis.z) > 0.0


func _footfall(at: Vector3, gain: float) -> void:
	var boards := BoardFloor.at(get_tree(), at)
	_sound("step_player_board" if boards != null else "step_player", at, gain)


func _sound(id: String, at: Vector3, gain: float) -> void:
	# This non-spatial parent owns the sound without making it follow the boy.
	if Sfx.play_at(id, at, gain, self, true) != null:
		phantom_played.emit(id, at)
