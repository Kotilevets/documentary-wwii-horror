extends RefCounted
## Run a small patrol high above the village, outside the opening sequence.
## Tick the guards explicitly. No change to the actual patrol or the boy.

const GUARD := preload("res://src/ai/enemy.tscn")
const DOG := preload("res://src/ai/dog.tscn")
const DT := 1.0 / 60.0


static func _guard(level: LevelBase, at: Vector3, scene: PackedScene = GUARD) -> Enemy:
	var man := scene.instantiate() as Enemy
	man.position = at
	man.patrol_route = level.get_node("PatrolRoad")
	man.gravity = 0.0
	level.add_child(man)
	man.set_physics_process(false)
	man.nav_agent = null
	return man


static func _lose(caller: Enemy, boy: Player) -> void:
	caller._set_state(Enemy.State.ALERT)
	caller._update_state(boy, true, DT)
	# Another clue changed the pursuer's destination since he saw the boy.
	caller.last_known = caller.global_position
	caller._update_state(null, false, DT)


static func check(level: LevelBase, verify: Callable) -> void:
	var at := level.player.global_position + Vector3(0, 100, -6)
	var caller := _guard(level, at)
	var blocked := _guard(level, at + Vector3(0, 0, 2))
	var dog := _guard(level, at + Vector3(-2, 0, 0), DOG)
	var busy := _guard(level, at + Vector3(2, 0, 0))
	var nearby := _guard(level, at + Vector3(4, 0, 0))
	var farther := _guard(level, at + Vector3(8, 0, 0))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 4, 0.3)
	shape.shape = box
	wall.add_child(shape)
	wall.position = at + Vector3(0, 1, 1)
	level.add_child(wall)
	await level.get_tree().physics_frame
	await level.get_tree().physics_frame

	caller._set_state(Enemy.State.ALERT)
	caller._update_state(null, false, DT)
	verify.call(caller.state == Enemy.State.SEARCH and caller._call_cooldown == 0.0,
			"an alarm without visual pursuit never calls another patrol")
	busy.script_goto([at])
	nearby._wait = 0.75
	var known := nearby.last_known
	var here := nearby.global_position
	var sighting := level.player.global_position
	_lose(caller, level.player)
	verify.call(caller.state == Enemy.State.SEARCH and nearby._watch_left > 0.0
			and blocked._watch_left == 0.0 and dog._watch_left == 0.0 and busy._watch_left == 0.0
			and farther._watch_left == 0.0, "one free neighbour answers, skipping walls, dogs and scripted guards")
	_lose(caller, level.player)
	verify.call(farther._watch_left == 0.0, "a repeat call cannot recruit a second guard")
	for i in 20:
		nearby._update_state(null, false, DT)
	var bearing := sighting - here
	bearing.y = 0.0
	verify.call((-nearby.global_basis.z).dot(bearing.normalized()) > 0.99 and nearby.global_position.is_equal_approx(here)
			and nearby.last_known == known and nearby.suspicion == 0.0 and not nearby.is_searching(),
			"he faces the last visual bearing in place without receiving coordinates or checking cover")
	verify.call(nearby._watch_length >= Enemy.WATCH_MIN and nearby._watch_length <= Enemy.WATCH_MAX,
			"the patrolman's own listening rhythm sets a short bounded pause")
	for i in ceili(nearby._watch_left / DT) + 2:
		nearby._update_state(null, false, DT)
	verify.call(nearby._watch_left == 0.0 and nearby._wait > 0.0 and nearby._wait < 0.75
			and nearby._route_idx == 0 and nearby.state == Enemy.State.PATROL, "he resumes the same patrol stop")
	caller.stand_down()
	nearby.stand_down()
	nearby.posted = true
	farther.global_position = at + Vector3(Enemy.CALL_RANGE + 1.0, 0, 0)
	_lose(caller, level.player)
	verify.call(caller._call_cooldown == 0.0, "a posted guard and a distant patrol cannot answer")
	nearby.posted = false
	_lose(caller, level.player)
	verify.call(nearby._watch_left > 0.0, "standing down clears the previous call on both sides")
	nearby.alert_to(at, 0.5)
	verify.call(nearby._watch_left == 0.0 and nearby.is_listening(), "a direct alarm interrupts the glance")
	var nook := HideSpot.new()
	nook.search_check = HideSpot.SearchCheck.LOOK
	nook.position = at + Vector3(1, 0, 0)
	level.add_child(nook)
	var hatch := HideSpot.new()
	hatch.position = at
	level.add_child(hatch)
	caller.stand_down()
	caller.global_position = at
	caller._set_state(Enemy.State.ALERT)
	caller._checked.assign([nook, hatch])
	caller._tried.assign([nook])
	caller._recheck_near(at + Vector3(5, 0, 0))
	verify.call(caller._spot_in_reach() == null, "a distant sighting leaves checked cover alone")
	caller.last_known = at
	caller._chase_sighting = at
	caller._update_state(null, false, DT)
	verify.call(caller._spot_in_reach() == nook and caller._checked == [hatch] and caller._tried == [nook],
			"a fresh sighting reopens one visible nook, never a hatch")
	caller._inspect(false, DT)
	caller._end_inspection()
	caller.last_known = at
	caller._update_state(null, false, DT)
	verify.call(caller._spot_in_reach() == null and caller._checked.has(nook),
			"the same sighting cannot start a second inspection loop")
	for node in [caller, blocked, dog, busy, nearby, farther, wall, nook, hatch]:
		node.queue_free()
	await level.get_tree().process_frame
