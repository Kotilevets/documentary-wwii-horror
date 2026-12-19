extends RefCounted
## Plan a stationary search once, from visible geometry alone. These bearings
## are hints for facing, never new sightings, destinations or spot checks.
const RANGE := 5.5
const SEPARATION := 0.39


static func bearings(man: Enemy, centre: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var room := Stealth.room_at(man.global_position)
	var arc := deg_to_rad(85.0 if room != null else 65.0)
	for node in man.get_tree().get_nodes_in_group("board_floors"):
		var floor_box := node as BoardFloor
		if floor_box == null or (room != null and room != floor_box):
			continue
		_thresholds(man, floor_box, floor_box == room, centre, arc, result)
	for node in man.get_tree().get_nodes_in_group("hide_spots"):
		var spot := node as HideSpot
		if spot == null or spot.search_check == HideSpot.SearchCheck.NONE:
			continue
		var point := spot.check_point()
		var yaw := _bearing(man, point, centre, arc)
		if is_finite(yaw) and man._can_look_at(point):
			_offer(result, yaw)
	# With no landmarks, leave the generic search pattern to the caller.
	if result.is_empty():
		return result
	for sign_: float in [-1.0, 1.0]:
		var aim := centre + sign_ * 0.78
		var lane := Vector3.FORWARD.rotated(Vector3.UP, aim)
		var point := man.global_position + Vector3.UP * 1.1 + lane * 2.1
		if man._can_look_at(point):
			_offer(result, aim)
	return result


## Probe just beyond the wall, below window sills. From outside, probe into
## the room through the facing wall only. A run beside an obstruction
## gives one real, unobstructed ray through the gap, never an average across
## a partition. A bare floor with no obstructions is not a doorway.
static func _thresholds(man: Enemy, boards: BoardFloor, inside: bool, centre: float,
		arc: float, result: PackedFloat32Array) -> void:
	var local := boards.to_local(man.global_position)
	var half := boards.size * 0.5
	if absf(local.y) > 1.2 or absf(local.x) > half.x + RANGE or absf(local.z) > half.z + RANGE:
		return
	for normal: Vector3 in [Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]:
		var tangent := normal.cross(Vector3.UP)
		var edge := absf(half.dot(normal))
		if not inside and local.dot(normal) <= edge:
			continue
		var span := 2.0 * absf(half.dot(tangent))
		var count := clampi(ceili(span / 0.38), 3, 18)
		var base := normal * (edge + (0.36 if inside else -0.36)) + Vector3.UP * 0.72
		var wall := false
		var run := PackedFloat32Array()
		for i in count:
			var point := boards.to_global(base + tangent * span * ((i + 0.5) / count - 0.5))
			if point.distance_squared_to(man.global_position) > RANGE * RANGE:
				continue
			if man._can_look_at(point):
				var yaw := _bearing(man, point, centre, arc)
				if is_finite(yaw):
					run.append(yaw)
			else:
				wall = true
				if not run.is_empty():
					_offer(result, run[run.size() >> 1])
					run.clear()
		if wall and not run.is_empty():
			_offer(result, run[run.size() >> 1])


static func _bearing(man: Enemy, point: Vector3, centre: float, arc: float) -> float:
	var to := point - man.global_position
	var distance := Vector2(to.x, to.z).length()
	if distance < 0.6 or distance > RANGE or absf(to.y) > 2.0:
		return INF
	var yaw := atan2(-to.x, -to.z)
	if absf(angle_difference(centre, yaw)) > arc:
		return INF
	return yaw


static func _offer(result: PackedFloat32Array, yaw: float) -> void:
	if result.size() >= 3:
		return
	for prior in result:
		if absf(angle_difference(prior, yaw)) < SEPARATION:
			return
	result.append(yaw)
