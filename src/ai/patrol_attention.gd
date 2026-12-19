extends RefCounted
## One guard's short-term attention. All headings are absolute yaw angles.
## No reference to the player is stored. Only the senses supply new evidence.
const RoomScan := preload("res://src/ai/room_scan.gd")
const ECHO_WINDOW := 1.45
const SEPARATION := 0.18
const MAX_GAP := 1.65

var _look_left := 0.0
var _sound := Vector3.ZERO
var _muffled := false
var _first := Vector3.ZERO
var _echo_age := INF
var _sighting := Vector3.ZERO
var _sight_left := 0.0
var _span := 0.0
var _directions := PackedFloat32Array()
var _flank := 0.0
var _idle := 0.0


func clear() -> void:
	_look_left = 0.0
	_sight_left = 0.0
	_echo_age = INF
	_directions.clear()
	_span = 0.0


func tick(delta: float) -> void:
	_look_left = maxf(0.0, _look_left - delta)
	_sight_left = maxf(0.0, _sight_left - delta)
	_echo_age += delta
	_idle = fposmod(_idle + delta, 6.7)


func sight(point: Vector3) -> void:
	_sighting = point
	_sight_left = 0.38
	_echo_age = INF
	_look_left = 0.0


func occupied() -> bool:
	return tracking() or _look_left > 0.0


func tracking() -> bool:
	return _sight_left > 0.0


## One noise attracts a glance. Two separate, clear sounds from the boy
## near one another can interrupt an ongoing search. Simultaneous events
## (two surfaces on the same step) cannot confirm one another.
func hear(point: Vector3, muffled: bool, repeatable: bool, clear_action := false) -> bool:
	# A definite interaction (door, lid, hay) already orders an approach.
	# Let its own location replace the short memory of a lost sighting.
	if clear_action:
		_sight_left = 0.0
		_echo_age = INF
	if tracking() or (muffled and _look_left > 0.0 and not _muffled):
		return false
	_sound = point
	_muffled = muffled
	_look_left = 0.54 if muffled else 1.04
	if not repeatable or muffled or _echo_age < SEPARATION:
		return false
	if _echo_age <= ECHO_WINDOW and _first.distance_to(point) <= MAX_GAP:
		_echo_age = INF
		return true
	_first = point
	_echo_age = 0.0
	return false


func begin(man: Enemy, centre: float, seconds: float) -> void:
	_echo_age = INF
	_span = seconds
	_directions = RoomScan.bearings(man, centre)
	var side := 1.0 if hash(String(man.name)) % 2 == 0 else -1.0
	if _directions.is_empty():
		for offset: float in [side * 0.76, -side * 0.63]:
			var ray := Vector3.FORWARD.rotated(Vector3.UP, centre + offset)
			if man._can_look_at(man.global_position + Vector3.UP * 1.2 + ray * 1.5):
				_directions.append(centre + offset)


## The head leads the torso into the next fixated direction. Give the
## first and last part of the search to the original bearing.
func aim(man: Enemy, lead: float) -> float:
	var centre := man._search_yaw
	if tracking():
		return _yaw(man, _sighting)
	if _look_left > 0.0 and not _muffled:
		return _yaw(man, _sound)
	var normal := _scan(man, lead, centre)
	return man.pair.bearing(man, lead, normal) if man.pair else normal


func _scan(man: Enemy, lead: float, centre: float) -> float:
	if _directions.is_empty() or _span <= 0.0:
		return centre
	var t := (_span - man._search_time + lead) / _span
	if t < 0.13 or t >= 0.85:
		return centre
	var slot := floori((t - 0.13) / 0.72 * _directions.size())
	return _directions[mini(slot, _directions.size() - 1)]


## The partner initially faces the sighting, then covers the outside
## shoulder. Try the other shoulder if a close wall blocks this one.
func cover(man: Enemy, caller: Vector3) -> void:
	_flank = 0.0
	# Sweep away from the caller himself, even if he turned while chasing.
	var side := 1.0 if angle_difference(_yaw(man, caller), man._watch_yaw) >= 0 else -1.0
	for offset: float in [side * 0.61, -side * 0.61]:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, man._watch_yaw + offset)
		if man._can_look_at(man.global_position + Vector3.UP * 1.2 + dir * 3.2):
			_flank = offset
			break


func covering(man: Enemy, lead: float) -> float:
	var age := man._watch_length - man._watch_left + lead
	var move := smoothstep(0.42, 0.86, age)
	var back := smoothstep(man._watch_length - 0.43, man._watch_length, age)
	return man._watch_yaw + _flank * (move - back)


func _yaw(man: Enemy, point: Vector3) -> float:
	var to := point - man.global_position
	return atan2(-to.x, -to.z) if Vector2(to.x, to.z).length() > 0.06 else man.rotation.y


func _at(man: Enemy, point: Vector3, scale_yaw := 1.0) -> void:
	var to := point - (man.global_position + Vector3.UP * man.eye_height)
	var pitch := atan2(to.y, maxf(0.1, Vector2(to.x, to.z).length()))
	var yaw := angle_difference(man.rotation.y, _yaw(man, point))
	man.gait.look_towards(yaw * scale_yaw, pitch)


func pose(man: Enemy) -> void:
	var peer := man.pair.glance(man) if man.pair else Vector3.INF
	if man.is_inspecting():
		_at(man, man._inspecting.check_point())
	elif tracking():
		_at(man, _sighting)
	elif man.is_listening():
		_at(man, man.last_known + Vector3.UP * 0.74)
	elif _look_left > 0.0 and man.state != Enemy.State.ALERT:
		_at(man, _sound + Vector3.UP * 0.68, 0.38 if _muffled else 1.0)
	elif man.studying.is_finite():
		_at(man, man.studying)
	elif peer.is_finite():
		_at(man, peer)
	elif man.dog_team and man.dog_team.paused():
		_at(man, man.dog_team.glance())
	elif man.state == Enemy.State.SEARCH and _span > 0.0:
		man.gait.look_towards(angle_difference(man.rotation.y, aim(man, 0.21)), -0.13)
	elif man._watch_left > 0.0:
		man.gait.look_towards(angle_difference(man.rotation.y, covering(man, 0.22)), -0.045)
	elif man.state == Enemy.State.PATROL and man._on_round() and man._wait > 0.0:
		var t := man.wait_at_point - man._wait
		var side := 1.0 if man._route_idx % 2 == 0 else -1.0
		var glance := smoothstep(0.16, 0.54, t) * smoothstep(0.1, 0.58, man._wait)
		man.gait.look_towards(0.41 * side * glance, -0.076 * glance)
	elif man.hold_position and man.state == Enemy.State.PATROL and not man.has_script_route():
		var t := fposmod(_idle + float(hash(String(man.name)) % 31) * 0.2, 6.7)
		man.gait.look_towards(0.31 * (smoothstep(0.35, 0.81, t) - smoothstep(1.38, 2.1, t)), 0.0)
	else:
		man.gait.look_towards(0.0, 0.0)
