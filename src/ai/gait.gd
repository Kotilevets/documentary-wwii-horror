class_name Gait
extends Node
## Walk of an enemy or a dog (docs/ARCHITECTURE.md, "Шаги и походка").
## Legs and arms swing in step with the distance actually covered, so a
## figure that a scene moves by hand (the dream) walks too, and one held by
## a table or a wall does not tread on the spot. Every footfall is heard:
## boots on the ground, a hollow knock on boards (BoardFloor) and now and
## then a creak, light paws for a dog. The boy hears them coming while he
## hides; the enemies do not take them for his noise (Stealth is not told).
## Boots on the boards over a cellar shed dust on him
## (Player.boards_overhead).

signal stepped(at: Vector3, on_boards: bool)

## An authored floor may replace the generic creak with a particular loose board.
var board_response: Callable

enum Body { HUMAN, DOG }
const PatrolStride := preload("res://src/ai/patrol_stride.gd")
var _patrol: PatrolStride
const PatrolExpression := preload("res://src/ai/patrol_expression.gd")
const Roster := preload("res://src/rendering/patrol_roster.gd")
var expression: PatrolExpression
const PatrolCarry := preload("res://src/ai/patrol_carry.gd")
var rifle: PatrolCarry
const PatrolKit := preload("res://src/ai/patrol_kit.gd")
var kit: PatrolKit
var _look_goal := Vector2.ZERO
var _look := Vector2.ZERO
## Shoulder pitch, elbow flexion, lateral opening and blend. Both forms
## use these local angles. The handler decides when to ease in and out.
var hand_pose := Vector4.ZERO
## Street reaction, separate from the ordinary attention and hand signals.
## Crouch, right forearm cover, torso yaw, reserved.
var brace := Vector4.ZERO
var brace_look := Vector3.ZERO
var pace := 1.0
var _braced := false
const PatrolIdle := preload("res://src/ai/patrol_idle.gd")
var idle := PatrolIdle.new()
var _rubbing := false

## Footfalls farther than this from the boy are not played (saves players;
## they would be inaudible anyway).
const HEAR_RADIUS := 32.0
## A jump longer than this in one frame is a teleport, not a walk.
const TELEPORT := 1.0
## Below this speed (m/s) he is standing, not walking.
const STAND_SPEED := 0.25
## A step on boards that also creaks.
const CREAK_CHANCE := 0.35

## Distance per footfall and swing of the legs (rad) at walk and run.
const HUMAN := {"stride": [0.7, 1.15], "swing": [0.32, 0.62], "arm": 0.75, "bob": [0.02, 0.045]}
const DOG := {"stride": [0.45, 0.9], "swing": [0.4, 0.75], "arm": 0.0, "bob": [0.012, 0.03]}

var body: Body = Body.HUMAN
var walk_speed := 1.3
var run_speed := 3.4
## Footfalls so far (tests, debug).
var steps := 0
## Current swing of the legs, rad (0 = standing).
var swing := 0.0
## Smoothed horizontal speed, m/s.
var speed := 0.0

var _host: Node3D
var _visual: Node3D
var _visual_rest := Vector3.ZERO
var footing := 0.0
var _limbs: Array[Dictionary] = []
var _last := Vector3.ZERO
var _has_last := false
var _phase := 0.0
var _rested := false
var _rng := RandomNumberGenerator.new()


func setup(host: Node3D, visual: Node3D, kind: Body, walk: float, run: float) -> void:
	_host = host
	_visual = visual
	body = kind
	walk_speed = walk
	run_speed = maxf(run, walk + 0.1)
	_visual_rest = visual.position
	_limbs.clear()
	_patrol = null
	expression = null
	_look_goal = Vector2.ZERO
	_look = Vector2.ZERO
	hand_pose = Vector4.ZERO
	if kind == Body.HUMAN:
		if visual.has_node("Coat") and not visual.has_node("Shell") and visual.has_node("LegL") \
				and visual.has_node("LegR") and visual.has_node("ArmL") and visual.has_node("ArmR"):
			_patrol = PatrolStride.new()
			_patrol.bind(visual)
			var head := visual.get_node_or_null("Head") as MeshInstance3D
			if head and host is Enemy and (host as Enemy)._attention:
				var guard := host as Enemy
				if Roster.CAST.has(guard.portrait_id):
					_patrol.manner = Roster.dress(head, guard.portrait_id)
				expression = PatrolExpression.new(head, guard, _patrol.manner.w)
		else:
			_limb("LegL", 1.0, 1.0)
			_limb("LegR", -1.0, 1.0)
		_limb("ArmL", -1.0, HUMAN["arm"])
		_limb("ArmR", 1.0, HUMAN["arm"])
		# The armband is sewn on the left sleeve: it swings with that arm.
		_limb("Armband", -1.0, HUMAN["arm"], "ArmL")
	else:
		# Trot: diagonal pairs together.
		_limb("LegFL", 1.0, 1.0)
		_limb("LegBR", 1.0, 1.0)
		_limb("LegFR", -1.0, 1.0)
		_limb("LegBL", -1.0, 1.0)


## A limb swinging about the top of its own mesh (hip, shoulder), or of the
## mesh named `pivot_of`.
func _limb(node_name: String, sign_: float, scale_: float, pivot_of := "") -> void:
	var n := _visual.get_node_or_null(node_name) as Node3D
	if n == null:
		return
	var src := n
	if pivot_of != "":
		src = _visual.get_node_or_null(pivot_of) as Node3D
		if src == null:
			return
	var top := 0.0
	if src is MeshInstance3D and (src as MeshInstance3D).mesh != null:
		top = (src as MeshInstance3D).mesh.get_aabb().end.y
	var pivot := src.transform * Vector3(0, top, 0)
	_limbs.append({"node": n, "rest": n.transform, "pivot": pivot, "sign": sign_, "scale": scale_})


## One distance-driven cycle covers a left and a right footfall.
func cycle_fraction() -> float:
	return fposmod(_phase, 2.0) * 0.5


## World centre of the loaded boot, shared by the mud and the floorboards.
func boot_contact(at: Vector3) -> Vector3:
	var phase := cycle_fraction()
	var run := clampf(inverse_lerp(walk_speed, run_speed, speed), 0.0, 1.0)
	var stride := lerpf(HUMAN.stride[0], HUMAN.stride[1], run)
	var ankle := PatrolStride.foot(fposmod(phase, 0.5), stride, run)
	return at + _host.global_basis * Vector3(0.10 if phase >= 0.5 else -0.10, 0.0, ankle.y - 0.055)


## Desired visual bearing relative to the body, in radians. A positive yaw
## turns left, a positive pitch raises the chin. Leave sight and aim to Enemy.
func look_towards(yaw: float, pitch: float) -> void:
	if _patrol == null:
		return
	_look_goal = Vector2(clampf(yaw, deg_to_rad(-55), deg_to_rad(55)),
			clampf(pitch, deg_to_rad(-27), deg_to_rad(19)))


## Both the ordinary uniform and the alternate rig use the same timed turn.
func look_angles() -> Vector2:
	return _with_gesture(_look)


func _with_gesture(angles: Vector2) -> Vector2:
	var turn := idle.look
	var head := angles.lerp(Vector2(turn.x, turn.y), turn.z)
	return head.lerp(Vector2(brace_look.x, brace_look.y), brace_look.z)


func at_rest(for_talk := false) -> bool:
	var man := _host as Enemy
	# The fear rig shares the head turn and the world voice. Only the
	# human rig has the contact surfaces for the other four actions.
	return man and expression and (expression._head.is_visible_in_tree() \
			or (for_talk and expression._head in man._covered and man.visual.is_visible_in_tree())) \
			and man.free_to_brace() \
			and man._greet_left <= 0.0 and not man.dog_team and speed < 0.02 and swing == 0.0 \
			and brace == Vector4.ZERO and brace_look.z == 0.0 and pace == 1.0 \
			and (not rifle or rifle.readiness == 0.0)


## The underlying look keeps tracking throughout the response. Restore
## even an idle guard on the exact frame that an inspection takes over.
func relax() -> void:
	if idle.action != &"":
		idle.stop()
	pace = 1.0
	brace = Vector4.ZERO
	brace_look = Vector3.ZERO
	# An unarmed rig can skip _pose indefinitely at rest. Recover the
	# sleeves here too if a warp ends a gesture between physics ticks.
	if (_braced or _rubbing) and is_instance_valid(_visual) and _visual.is_inside_tree():
		_pose(HUMAN, clampf(inverse_lerp(walk_speed, run_speed, speed), 0.0, 1.0))
		_patrol.face(_look)
		if rifle:
			_hold(0.0)


func equip() -> void:
	_patrol.equipped = true
	rifle = PatrolCarry.new()
	rifle.name = "FieldGear"
	_host.add_child(rifle)
	kit = PatrolKit.new()
	kit.name = "Webbing"
	_host.add_child(kit)
	kit.bind(_visual, (_host as Enemy).kind)
	_hold(0.0, true)


func _hold(delta: float, reset := false) -> void:
	var guard := _host as Enemy
	const LIFT := [0.0, 0.39, 0.69, 1.0]
	var raised: float = LIFT[guard.state]
	if guard.passive or guard._caught:
		raised = 0.0
	var free := maxf(brace.y, hand_pose.w)
	var motion := clampf(swing / HUMAN.swing[0], 0.0, 1.0)
	var grip := rifle.advance(delta, raised, cycle_fraction(), motion, maxf(free, idle.reach),
			_patrol._carry, reset, idle.check)
	rifle.transform = _visual.transform * grip
	_patrol.grasp(grip, free, idle)
	kit.advance(delta, cycle_fraction(), motion, speed, reset)


func signal_hand(cue: StringName, strength: float, progress := 1.0) -> void:
	if _patrol == null:
		return
	var next := Vector4.ZERO
	var weight := clampf(strength, 0.0, 1.0)
	if weight > 0.0:
		match cue:
			&"halt":
				# Elbow out, forearm upright, palm forward beyond the helmet.
				next = Vector4(1.35, 1.32, 0.82, weight)
			&"flank":
				# A short waist-high sweep outwards, turning the palm down.
				var sweep := smoothstep(0.18, 0.66, progress)
				next = Vector4(0.24, 0.61, 0.18, weight).lerp(Vector4(0.02, 0.16, 0.99, weight), sweep)
			&"wait": next = Vector4(0.56, 1.43, 0.57, weight)
			&"seek": next = Vector4(1.16, -0.16, 0.23, weight)
			&"heel":
				# Reach out, then draw the glove back alongside the knee.
				next = Vector4(0.51, 0.08, 0.72, weight).lerp(Vector4(-0.56, 0.84, 0.23, weight), progress)
	if next != hand_pose:
		if weight > 0.0 and idle.action != &"":
			idle.stop()
		hand_pose = next
		_patrol.signal_hand(next)
		if rifle:
			_hold(0.0)


func _turn_head(delta: float, reset := false) -> void:
	var quiet := reset or GameState.flag("reduce_motion") or (_host is Enemy and (_host as Enemy).passive)
	if quiet:
		_look_goal = Vector2.ZERO
		_look = Vector2.ZERO
	else:
		# Limit travel after a sudden noise, then ease into the final pose.
		var error := _look_goal - _look
		var step := error * (1.0 - exp(-16.0 * delta))
		_look += step.limit_length(4.0 * delta)
		if _look.distance_squared_to(_look_goal) < 0.0000001:
			_look = _look_goal
	var angles := look_angles()
	_patrol.face(angles, idle.tilt)
	if expression:
		var goal := _with_gesture(_look_goal)
		expression.advance(delta, _host as Enemy, goal, angles, _patrol.rise103, quiet)
	if rifle:
		_hold(delta, reset)
	elif idle.reach > 0.0:
		_patrol.grasp(Transform3D.IDENTITY, 0.0, idle)
		_rubbing = true
	elif _rubbing:
		for arm in _patrol._arms:
			arm.set_instance_shader_parameter(&"grasp", Vector4.ZERO)
		_rubbing = false
	_patrol.sync_yoke104()


## Move the neutral height without accumulating the stride's vertical bob.
func set_footing(offset: float) -> void:
	if footing == offset:
		return
	_visual.position.y += offset - footing
	_visual_rest.y += offset - footing
	footing = offset


func _params() -> Dictionary:
	return HUMAN if body == Body.HUMAN else DOG


func _physics_process(delta: float) -> void:
	if _host == null or delta <= 0.0 or not _host.is_inside_tree():
		return
	var pos := _host.global_position
	if not _has_last:
		_last = pos
		_has_last = true
		if _patrol != null:
			_turn_head(delta)
		return
	var d := Vector2(pos.x - _last.x, pos.z - _last.z).length()
	_last = pos
	if d > TELEPORT:
		relax()
		if _patrol != null:
			_turn_head(delta, true)
		return
	if kit:
		kit.tick_audio(delta)
	speed = lerpf(speed, d / delta, clampf(delta * 10.0, 0.0, 1.0))
	var p := _params()
	var run_k := clampf(inverse_lerp(walk_speed, run_speed, speed), 0.0, 1.0)
	var walking := speed >= STAND_SPEED
	var target := lerpf(p["swing"][0], p["swing"][1], run_k) if walking else 0.0
	swing = move_toward(swing, target, delta * 2.5)
	var before := floori(_phase)
	_phase += d / lerpf(p["stride"][0], p["stride"][1], run_k)
	if walking and floori(_phase) != before:
		_footfall(pos, run_k)
	if idle.action != &"":
		if d > 0.001 or not at_rest(idle.action == &"talk"):
			idle.stop()
		else:
			idle.advance(_host as Enemy, delta)
	_pose(p, run_k)
	if _patrol != null:
		_patrol.breathe(delta, _rested and not _braced, run_k, float(idle.action==&"talk"))
		_turn_head(delta)


## Legs apart at each footfall, passing each other between them; the body
## lowest on the footfall.
func _pose(p: Dictionary, run_k := 0.0) -> void:
	if not rifle and not _rubbing and idle.reach == 0.0 and swing == 0.0 and _rested \
			and not _braced and brace == Vector4.ZERO:
		return
	_braced = brace != Vector4.ZERO
	_rested = swing == 0.0
	var c := cos(_phase * PI)
	for l in _limbs:
		var angle: float = swing * float(l["sign"]) * float(l["scale"]) * c
		if _patrol != null:
			# As the forearms fold up, the elbows drive farther back.
			angle -= minf(swing, run_k * 0.296 + 0.044)
		if body == Body.DOG and l["node"] is MeshInstance3D:
			# The leading diagonal plants at each whole phase. Only the
			# returning pair lifts. The pad is levelled by the fur shader.
			var swing_phase := maxf(0.0, -sin(_phase * PI) * float(l["sign"]))
			var lift := lerpf(0.055, 0.102, run_k) * swing_phase * swing_phase
			lift *= clampf(swing / DOG["swing"][0], 0.0, 1.0)
			(l["node"] as MeshInstance3D).set_instance_shader_parameter(&"paw_pose", Vector2(angle, lift))
		var pivot: Vector3 = l["pivot"]
		(l["node"] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, angle), pivot) \
				* Transform3D(Basis(), -pivot) * (l["rest"] as Transform3D)
	var swing_max: float = p["swing"][1]
	var bob: float = lerpf(p["bob"][0], p["bob"][1], clampf(swing / swing_max, 0.0, 1.0))
	if _patrol != null:
		var target := lerpf(p["swing"][0], p["swing"][1], run_k)
		var weight := clampf(swing / target, 0.0, 1.0)
		bob *= (1.0 - c * c) * weight
		if GameState.flag("reduce_motion"):
			bob *= 0.35
		_patrol.pose(cycle_fraction(), lerpf(p["stride"][0], p["stride"][1], run_k),
				run_k, swing, weight, bob, brace)
	else:
		bob *= (1.0 - absf(c)) * signf(swing)
	_visual.position = _visual_rest + Vector3.UP * bob


func _footfall(at: Vector3, run_k: float) -> void:
	steps += 1
	var boards := BoardFloor.at(get_tree(), at + Vector3.UP * 0.05) != null
	stepped.emit(at, boards)
	var loud := lerpf(0.6, 1.0, run_k)
	var p := Stealth.player as Node3D
	if p == null or p.global_position.distance_to(at) <= HEAR_RADIUS:
		if body == Body.DOG:
			Sfx.play_at("step_paw", at, loud)
		else:
			Sfx.play_at("step_boot_board" if boards else "step_boot", at, loud)
			if kit and p and p.global_position.distance_squared_to(at) < 100.0:
				kit.contact(steps, loud, boards)
			if boards:
				var creak := _rng.randf() < CREAK_CHANCE
				if board_response.is_valid():
					board_response.call(at, loud)
				elif creak:
					Sfx.play_at("floor_creak", at, 0.8)
	if boards and body == Body.HUMAN and p is Player:
		(p as Player).boards_overhead(at, loud)
