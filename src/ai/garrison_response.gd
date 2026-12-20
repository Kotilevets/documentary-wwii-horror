extends RefCounted
## Act III, local to the existing one-shot street encounter. All times
## come from the sound clock. No extra timers, evidence or patrol orders.
const FIRST := &"GunCrew"
const SECOND := &"ExitGuard"
const WALKER := &"StreetPatrol"
const POSTS := [FIRST, SECOND, WALKER, &"YardGuard"]
const LAGS := [0.072, 0.145, 0.104, 0.187]
var _men: Array[Enemy] = []
var _active := false


func bind(level: LevelBase) -> void:
	for key in POSTS:
		_men.append(level.get_node_or_null(NodePath(key)) as Enemy)


func clear() -> void:
	if not _active:
		return
	_active = false
	for man in _men:
		if is_instance_valid(man) and is_instance_valid(man.gait):
			man.gait.relax()


static func _pulse(t: float, attack: float, hold: float, end: float) -> float:
	return smoothstep(0.0, attack, t) * (1.0 - smoothstep(hold, end, t))


static func _direction(man: Enemy, to: Vector3) -> float:
	var offset := to - man.global_position
	return angle_difference(man.rotation.y, atan2(-offset.x, -offset.z))


static func _ready_for(man: Enemy) -> bool:
	return is_instance_valid(man) and man.free_to_brace()


func _across() -> bool:
	var a := _men[0]
	var b := _men[1]
	if not _ready_for(a) or not _ready_for(b):
		return false
	if a.global_position.distance_squared_to(b.global_position) > 19.0 * 19.0 \
			or absf(_direction(a, b.global_position)) > 1.21 or absf(_direction(b, a.global_position)) > 1.21:
		return false
	return a._can_look_at(b.global_position + Vector3.UP * b.eye_height) \
			and b._can_look_at(a.global_position + Vector3.UP * a.eye_height)


## The two fixed posts face each other already. The gunner looks first.
## Keep them independent of PatrolPair's search and greeting behaviour.
func sample(street: Node) -> void:
	var age: float = street._elapsed
	var blast: float = age - street.BLAST
	var exchange := blast > 0.83 and blast < 2.26 and _across()
	var quiet := GameState.flag("reduce_motion")
	_active = true
	for i in _men.size():
		var man := _men[i]
		if not _ready_for(man):
			if is_instance_valid(man) and is_instance_valid(man.gait):
				man.gait.relax()
			continue
		var lag: float = LAGS[i]
		var first: float = age - street.FIRST - lag
		var volley: float = age - street.VOLLEY - lag
		var shock := blast - lag
		var force: float = street._strength(man.global_position)
		# Slowing only affects an ordinary walking leg of his round.
		# Changing a display setting must not change his travel time.
		if man.name == WALKER:
			var slow := 0.24 * _pulse(volley, 0.22, 0.49, 1.34)
			slow += 0.64 * _pulse(shock, 0.16, 0.54, 2.44)
			man.gait.pace = 1.0 - force * slow
		if quiet:
			continue
		var start := _pulse(first, 0.097, 0.13, 0.51)
		var short := _pulse(volley, 0.17, 0.52, 1.27)
		var duck := _pulse(shock, 0.18, 0.39, 1.18)
		var shield := _pulse(shock - 0.027, 0.217, 0.49, 0.97)
		var recoil := 0.0
		# Don't jolt on every report of the burst. A second check of
		# the shoulders follows its tail.
		if volley > 0.0 and volley < 1.0:
			recoil = 0.11 * _pulse(volley - 0.34, 0.10, 0.14, 0.43)
		var load := force * (start * 0.23 + short * 0.47 + recoil + duck)
		# Once he commits to covering his eyes, the hand must reach
		# the visor. Distance scales his recoil, not his arm's reach.
		var cover := 0.25 * force * _pulse(volley, 0.22, 0.39, 0.92) + smoothstep(0.0, 0.56, force) * shield
		var north := _pulse(first, 0.34, 0.71, 1.36) + _pulse(volley, 0.29, 0.73, 1.61)
		var check := _pulse(shock - 0.61, 0.32, 0.68, 1.58)
		var away := -signf(_direction(man, street.SHELL))
		var yaw := clampf(_direction(man, street.NORTH), -0.83, 0.83) * north
		yaw += 0.23 * away * duck + clampf(_direction(man, street.SHELL), -0.89, 0.89) * check
		var pitch := -0.3 * load - 0.048 * short + 0.06 * check
		var weight := maxf(maxf(load, north), maxf(duck, check))
		var torso := clampf(yaw * 0.28 + away * 0.16 * load, -0.41, 0.41)
		if exchange and i < 2:
			var t := blast - (0.89 if i == 0 else 1.10)
			var answer := _pulse(t, 0.34, 0.78, 1.13)
			var other := _men[1 - i]
			yaw = lerpf(yaw, _direction(man, other.global_position), answer)
			torso = lerpf(torso, yaw * 0.21, answer)
			pitch = lerpf(pitch, -0.115 * _pulse(t - 0.43, 0.12, 0.14, 0.34) if i == 1 else 0.0, answer)
			weight = maxf(weight, answer)
		man.gait.brace = Vector4(load, cover, torso, 0.0)
		man.gait.brace_look = Vector3(yaw - torso, pitch, clampf(weight, 0.0, 1.0))
