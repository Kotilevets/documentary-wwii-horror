extends RefCounted
## A short, local exchange. The pair stores neither a player nor a target.
## Each guard keeps his own patrol index, evidence and search clock.
enum Task { PASS, COVER, SPLIT }
const GREETING := 1.06
const GAP := 6.5
const COMMON := 3.2
var mode: Task
var first: Enemy
var second: Enemy
var _span := 0.0
var _left := 0.0
var _start := 0.0
var _lane_a := 0.0
var _lane_b := 0.0
var _lamp: Enemy


static func available(man: Enemy) -> bool:
	return man.pair == null and man._on_round() and not man.studying.is_finite() \
			and man._watch_left <= 0.0 and man._target_spot == null and man._rounding_spot == null \
			and (not man.dog_team or not man.dog_team.busy())


## Only when BOTH heard the same action themselves. The nearer guard
## finishes approaching. His companion keeps a little room to work.
static func hold_short(man: Enemy) -> bool:
	if man._cause != "heard" or man._attention == null or man._attention.tracking():
		return false
	var reach := man.global_position.distance_to(man.last_known)
	if reach < 0.92 or reach > 1.52 or not available(man) \
			or man.get_parent().scene_file_path != GameState.ACTS[0].scene:
		return false
	for node in man.get_tree().get_nodes_in_group("enemies"):
		var peer := node as Enemy
		if peer == null or peer == man or peer.get_parent() != man.get_parent() \
				or peer.state not in [Enemy.State.SUSPICIOUS, Enemy.State.SEARCH] \
				or peer._cause != "heard" or not available(peer) or peer.is_listening() \
				or peer._attention.tracking() or peer.last_known.distance_to(man.last_known) > 0.28:
			continue
		var distance := peer.global_position.distance_to(man.last_known)
		if distance >= reach or (peer.state == Enemy.State.SEARCH and distance > 0.62):
			continue
		if _sees(man, peer) and man._can_look_at(man.last_known + Vector3.UP * 0.85):
			return true
	return false


## Two free searchers need not open the same cupboard together. Do
## not look at its occupant or mark it checked on another man's behalf.
static func taken(man: Enemy, spot: HideSpot) -> bool:
	if not man._on_round() or man.get_parent().scene_file_path != GameState.ACTS[0].scene:
		return false
	for node in man.get_tree().get_nodes_in_group("enemies"):
		var peer := node as Enemy
		if peer == null or peer == man or peer._inspecting != spot or peer.get_parent() != man.get_parent():
			continue
		if peer.passive or peer.posted or peer._caught or peer.hold_position or peer.has_script_route() \
				or peer.searches_hiding_spots or not peer.is_visible_in_tree() or not peer.can_process():
			continue
		if peer.global_position.distance_to(man.global_position) <= GAP and _sees(man, peer):
			return true
	return false


static func _sees(a: Enemy, b: Enemy) -> bool:
	return a._can_look_at(b.global_position + Vector3.UP * b.eye_height)


static func _facing(a: Enemy, b: Enemy) -> bool:
	return -a.global_basis.z.dot((b.global_position - a.global_position).normalized()) >= -0.10


## Triggered once on arrival at a waypoint or at an independently reached
## search point. The nearest eligible peer must have his own evidence.
static func meet(man: Enemy, searching: bool) -> void:
	if not available(man) or man.get_parent().scene_file_path != GameState.ACTS[0].scene:
		return
	if not searching and (man._greet_left > 0.0 or man.suspicion > 0.0 or man._attention.occupied()):
		return
	var near := GAP if searching else 4.2
	var partner: Enemy
	for item in man.get_tree().get_nodes_in_group("enemies"):
		var peer := item as Enemy
		if peer == null or peer == man or peer.get_parent() != man.get_parent() \
				or peer.state != man.state or not available(peer):
			continue
		var distance := man.global_position.distance_to(peer.global_position)
		if distance < 0.85 or distance >= near:
			continue
		if searching:
			if peer._search_time < 1.65 or peer.last_known.distance_to(man.last_known) > COMMON:
				continue
		elif peer._greet_left > 0.0 or peer.suspicion > 0.0 or peer._attention.occupied() \
				or not _facing(man, peer) or not _facing(peer, man):
			continue
		if _sees(man, peer) and _sees(peer, man):
			partner = peer
			near = distance
	if partner:
		new().bind(partner, man, Task.SPLIT if searching else Task.PASS)


func bind(a: Enemy, b: Enemy, task: Task) -> void:
	mode = task
	first = a
	second = b
	a.pair = self
	b.pair = self
	if mode == Task.PASS:
		a._greet_left = 9.0
		b._greet_left = 9.0
		_span = GREETING
		_left = _span
		return
	# Use only the original watch interval or the remaining overlap of
	# two real searches. Never prolong a search to finish a gesture.
	_span = b._watch_length if mode == Task.COVER else minf(a._search_time, b._search_time)
	_start = a._search_time
	# Only light a reserve lamp if the other lamp is already on.
	if a.torch_on != b.torch_on:
		var reserve := b if a.torch_on else a
		if reserve.has_torch and reserve.torch != null:
			_lamp = reserve
			_lamp.torch_on = true
	if mode == Task.SPLIT:
		var right := Vector3.RIGHT.rotated(Vector3.UP, a._search_yaw)
		var side := 1.0 if (b.global_position - a.global_position).dot(right) >= 0.0 else -1.0
		_lane_a = _sector(a, side)
		_lane_b = _sector(b, -side)


## Prefer a visible doorway or opening on the outside shoulder. Fall back
## to clear ground, then to the original centre. A wall is never a lane.
static func _sector(man: Enemy, side: float) -> float:
	var centre := man._search_yaw
	for yaw: float in man._attention._directions:
		var offset := angle_difference(centre, yaw) * side
		if offset > 0.39 and offset < 1.33:
			return yaw
	for offset: float in [0.74, 0.45]:
		var aim := centre + side * offset
		var dir := Vector3.FORWARD.rotated(Vector3.UP, aim)
		if man._can_look_at(man.global_position + Vector3.UP * 1.1 + dir * 3.2):
			return aim
	return centre


func age() -> float:
	if mode == Task.COVER:
		return _span - second._watch_left
	if mode == Task.PASS:
		return _span - _left
	return _start - first._search_time


func _usable() -> bool:
	if not is_instance_valid(first) or not is_instance_valid(second) \
			or not first._on_round() or not second._on_round():
		return false
	if mode == Task.PASS:
		return _left > 0.0 and first.state == Enemy.State.PATROL and second.state == Enemy.State.PATROL \
				and not first.studying.is_finite() and not second.studying.is_finite()
	if first.state != Enemy.State.SEARCH:
		return false
	if mode == Task.COVER:
		return second._watch_left > 0.0 and second.state == Enemy.State.PATROL
	return second.state == Enemy.State.SEARCH and age() < _span


func release() -> void:
	if is_instance_valid(_lamp):
		_lamp.torch_on = false
	_lamp = null
	for man: Enemy in [first, second]:
		if is_instance_valid(man) and man.pair == self:
			man.pair = null
			if mode != Task.PASS and is_instance_valid(man.gait):
				man.gait.signal_hand(&"", 0.0)


func update(man: Enemy, dt: float) -> void:
	if mode == Task.PASS and man == first:
		_left -= dt
	if not _usable() or (man == first and (not _sees(first, second) or not _sees(second, first))):
		release()
		return
	if mode == Task.PASS:
		return
	var t := age()
	var caller := man == first
	var phase := clampf((t - (0.03 if caller else 0.47)) / (1.0 if caller else 0.92), 0.0, 1.0)
	var blend := smoothstep(0.0, 0.24, phase) * (1.0 - smoothstep(0.64, 1.0, phase))
	if GameState.flag("reduce_motion"):
		blend *= 0.53
	man.gait.signal_hand(&"halt" if caller else &"flank", blend, phase)
	if man.torch_on and man.torch:
		# One short pool near the point, one long beam past it.
		var reach := 1.34 if caller else 5.3
		var point := man.global_position - man.global_basis.z * reach
		man._aim_torch(point, dt)


## At first both look at one another. A fresh sight or sound is handled
## earlier by PatrolAttention. The head leads the torso into its sector.
func glance(man: Enemy) -> Vector3:
	var t := age()
	var other := second if man == first else first
	if mode == Task.PASS:
		if t < (0.04 if man == first else 0.23) or t > (0.73 if man == first else 0.96):
			return Vector3.INF
		if not _facing(man, other):
			return Vector3.INF
	elif t < (0.06 if man == first else 0.23) or t > (0.89 if man == first else 0.76):
		return Vector3.INF
	return other.global_position + Vector3.UP * other.eye_height


func bearing(man: Enemy, lead: float, normal: float) -> float:
	if mode == Task.PASS:
		return normal
	var t := age() + lead
	if mode == Task.COVER:
		# The answering guard already has an outside bearing. Hold the
		# first guard on the approach until that guard turns back.
		return lerp_angle(man._search_yaw, normal, smoothstep(_span - 0.44, _span, t))
	var lane := _lane_a if man == first else _lane_b
	var move := smoothstep(0.44, 1.12, t) if man == first else smoothstep(0.83, 1.52, t)
	var back := smoothstep(_span - 0.83, _span, t)
	return lerp_angle(man._search_yaw, lane, move * (1.0 - back))
