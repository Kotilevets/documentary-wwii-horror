extends RefCounted
## Only the dog's own handler is involved. Gestures have no access to the
## player, no noise event and no authority to set suspicion or last_known.
const HALT := 0.94
const SEND := 1.16
const RECALL := 1.22
const SIDE := 0.93
const JOIN := 2.45
var cue: StringName = &""
var strength := 0.0
var returning := 0.0
var _dog: Dog
var _man: Enemy
var _age := 0.0
var _span := 0.0
var _quiet := 0.0
var _working := false
var _sent := false
var _bark := false


func detach() -> void:
	clear()
	if is_instance_valid(_man) and _man.dog_team == self:
		_man.dog_team = null
	_man = null
	_dog = null


func clear() -> void:
	if is_instance_valid(_man) and is_instance_valid(_man.gait) and not _man.pair:
		_man.gait.signal_hand(&"", 0.0)
	cue = &""
	strength = 0.0
	returning = 0.0
	_quiet = 0.0
	_working = false
	_sent = false
	_bark = false


func busy() -> bool:
	return _working or cue != &"" or returning > 0.0 or _bark


func _free() -> bool:
	return is_instance_valid(_dog) and is_instance_valid(_man) and _dog.handler == _man \
			and not _man.pair and _man._on_round() and _man._watch_left <= 0.0 and not _man.studying.is_finite() \
			and not _dog.hold_position and not _dog.posted and not _dog.has_script_route() \
			and not _dog._caught and not _dog.passive and _dog.is_visible_in_tree() and _dog.can_process()


func _visible(limit: float) -> bool:
	return _dog.global_position.distance_squared_to(_man.global_position) <= limit * limit \
			and _man._can_look_at(_dog.global_position + Vector3.UP * 0.59)


func _idle() -> bool:
	return _man.state == Enemy.State.PATROL and _man.suspicion < Enemy.SUSPICIOUS_AT \
			and not _man._attention.occupied()


## A pause borrows no time from the route's own stop at a waypoint.
func paused() -> bool:
	return cue in [&"wait", &"heel"] and _free() and _idle() \
			and _dog.state != Enemy.State.ALERT and _visible(4.5)


func glance() -> Vector3:
	return _dog.global_position + Vector3.UP * 0.72


## Leave a clear patch for the dog's head at the end of a shared trail.
## The usual door, hiding place and navigation checks retain priority.
func beside_trail() -> bool:
	return _working and _free() and _man._cause == "dog" and _dog._cause == "trail" \
			and not _man._attention.occupied() and _man._target_spot == null and _man._rounding_spot == null \
			and _dog.state == Enemy.State.SEARCH and _dog.trail_seq < 0 \
			and _man.global_position.distance_to(_man.last_known) < 1.42 \
			and _dog.global_position.distance_to(_man.last_known) < 0.68 and _visible(1.65)


func heard_bark() -> void:
	_bark = true


func _command(which: StringName, duration: float) -> void:
	cue = which
	_age = 0.0
	_span = duration


func _cancel() -> void:
	cue = &""
	returning = 0.0


func _decide(dt: float) -> void:
	_quiet = maxf(0.0, _quiet - dt)
	returning = maxf(0.0, returning - dt)
	var trail := _dog._cause == "trail" and _dog._first_bark_in >= 0.0
	var ears := _dog.state == Enemy.State.PATROL and _dog.expression._listen > 0.65 \
			and not _dog.expression._muffled
	if _man.state == Enemy.State.ALERT or _dog.state == Enemy.State.ALERT \
			or _man._attention.tracking() or _man._target_spot != null:
		clear()
		return
	if _bark and _man._cause == "dog" and _dog._cause == "trail":
		_working = true
		_cancel()
	if _working and (_man._cause != "dog" or _dog._cause != "trail"):
		_working = false
		_sent = false
		_cancel()
	if _working and _man.state != Enemy.State.PATROL:
		# A bark can carry much farther than a hand signal. The dog
		# may have given up before the two come back into view.
		if _dog.state == Enemy.State.PATROL:
			if cue == &"seek":
				_cancel()
			return
		if not _sent and not _man._attention.occupied() and _visible(5.5):
			_sent = true
			_command(&"seek", SEND)
		return
	if not _idle():
		_cancel()
		return
	if _working and _dog.state == Enemy.State.PATROL and not trail:
		_working = false
		_sent = false
		if _visible(4.5):
			returning = JOIN
			_command(&"heel", RECALL)
		return
	if (ears or trail) and _quiet <= 0.0 and _visible(3.6):
		returning = 0.0
		_quiet = 4.0
		_command(&"wait", HALT)


func advance(dog: Dog, dt: float) -> void:
	if not is_instance_valid(dog.handler):
		if _dog != null:
			detach()
		return
	if dog.handler != _man:
		var bark_now := _bark
		detach()
		_bark = bark_now
		_dog = dog
		_man = dog.handler
		_man.dog_team = self
	if not _free():
		clear()
		return
	_decide(dt)
	_bark = false
	if cue != &"" and (_man._attention.occupied() or not _visible(5.5)):
		_cancel()
	_age += dt
	if _age >= _span:
		cue = &""
	strength = smoothstep(0.0, 0.26, _age) * smoothstep(0.0, 0.32, _span - _age) if cue != &"" else 0.0
	var scale := 0.53 if GameState.flag("reduce_motion") else 1.0
	_man.gait.signal_hand(cue, strength * scale, smoothstep(0.23, 0.75, _age))
	if _working and _man.state == Enemy.State.SEARCH and dog.casting() and beside_trail():
		# The dog works low, the man scans either side with his usual
		# search arc. Briefly lower the beam without changing its yaw.
		_man._aim_torch(_man.last_known, dt)


## At the end of the search close the ordinary loose following distance
## once. Follow a navigable point at the right knee, never teleport.
func follow(dt: float) -> bool:
	if (returning <= 0.0 and cue != &"wait") or not _free() or not _idle():
		return false
	if cue == &"wait":
		_dog._apply_gravity_only(dt)
		return true
	if returning <= 0.0 or not _visible(4.5):
		return false
	var heel := _man.global_position + _man.global_basis.x * SIDE
	if not _man._can_look_at(heel + Vector3.UP * 0.45):
		return false
	if _dog.global_position.distance_to(heel) > 0.44:
		_dog._move_towards(heel, _man.walk_speed * 1.52, dt)
	else:
		_dog.rotation.y = lerp_angle(_dog.rotation.y, _man.rotation.y, minf(1.0, 5.2 * dt))
		_dog._apply_gravity_only(dt)
	return true
