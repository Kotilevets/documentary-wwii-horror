extends RefCounted
## Sensory response only. No noise emission, panic gain, movement, or enemy
## callbacks. Project actual visible bodies, never a remembered position.
const SAMPLE_TIME := 1.0 / 12.0
const MAX_DISTANCE := 6.2

var focus := Vector4.ZERO
var strain := 0.0
var pressure := 0.0
var impact := 0.0
var _hit := 0.0
var _across := 0.5
var _wait := 0.0
var _sample := Vector3.ZERO
var _base: MeshInstance3D
var _boards: ShaderMaterial
var _hand
var _paused := false


func bind(p: Player) -> void:
	_base = p.camera.get_node("PostProcess/BasePass")
	_boards = p.hide_overlay.material


func reset() -> void:
	_wait = 0.0
	_hit = 0.0
	_across = 0.5
	_sample = Vector3.ZERO
	strain = 0.0
	pressure = 0.0
	impact = 0.0
	focus = Vector4.ZERO
	_base.set_instance_shader_parameter(&"edge_focus", focus)
	_boards.set_shader_parameter(&"shelter", 0.0)
	_boards.set_shader_parameter(&"impact", 0.0)
	_boards.set_shader_parameter(&"strain", 0.0)
	_boards.set_shader_parameter(&"pressure", 0.0)
	if is_instance_valid(_hand):
		_hand.stop()


func enter(spot: HideSpot) -> void:
	reset()
	var kind := 0
	if spot.use_sound == "hay_rustle":
		kind = 1
	elif spot.search_check == HideSpot.SearchCheck.LOOK:
		kind = 2
	_boards.set_shader_parameter(&"shelter_kind", kind)
	_boards.set_shader_parameter(&"shelter", 1.0)


## Only a step already heard directly overhead can disturb the near board.
func overhead(p: Player, at: Vector3, weight: float) -> void:
	var right := p.camera.global_basis.x
	var offset := at - p.current_hide_spot.global_position
	_across = clampf(0.5 + offset.dot(right) * 0.34, 0.06, 0.94)
	_hit = maxf(_hit, 0.45 + weight * 0.55)


func _clear_line(p: Player, from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | IzbaDoor.DOOR_LAYER)
	ray.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Screen centre of a visible part of the figure, plus its proximity.
## Test the torso first, then the head. No hint on the far side of a wall.
func _visible_patrol(p: Player) -> Vector3:
	var cam := p.camera
	var size := cam.get_viewport().get_visible_rect().size
	var eye := cam.global_position
	var best := Vector3.ZERO
	for node in p.get_tree().get_nodes_in_group("enemies"):
		var man := node as Enemy
		if not man or man.passive or not man.is_visible_in_tree() or not man.can_process():
			continue
		var distance := eye.distance_to(man.global_position + Vector3.UP * man.eye_height * 0.7)
		var k := 1.0 - smoothstep(1.05, MAX_DISTANCE, distance)
		if k <= best.z:
			continue
		for ratio: float in [0.71, 0.97]:
			var point := man.drawn_point(man.global_position + Vector3.UP * (man.eye_height * ratio))
			if cam.is_position_behind(point):
				continue
			var uv := cam.unproject_position(point) / size
			if uv.x < 0.01 or uv.x > 0.99 or uv.y < 0.025 or uv.y > 0.975:
				continue
			if _clear_line(p, eye, point):
				best = Vector3(uv.x, uv.y, k)
				break
	return best


func update(p: Player, delta: float, opened: float) -> void:
	var blocked := p.is_input_locked() or p.is_seated or p.archive_ui.is_open or not p.camera.current \
			or Perception.is_suppressed() or Perception.in_safe_zone() or Perception.sepia > 0.01
	var still := GameState.flag("reduce_motion")
	if blocked or still:
		if not _paused or _hit > 0:
			reset()
		_paused = true
		if p.is_hidden:
			_boards.set_shader_parameter(&"shelter", 1.0 - opened if still and not blocked else 0.0)
		return

	_paused = false
	_wait -= delta
	if _wait <= 0.0:
		_wait = SAMPLE_TIME
		_sample = _visible_patrol(p)
	var power := _sample.z * (0.25 + 0.75 * smoothstep(0.045, 0.67, PanicSystem.level))
	pressure = move_toward(pressure, power, delta * (2.4 if power > pressure else 1.65))
	if not p.is_hidden:
		var side := smoothstep(0.12, 0.36, absf(_sample.x - 0.5)) if power > 0 else 0.0
		var goal := Vector2(_sample.x, _sample.y) if power > 0 else Vector2(0.5, 0.5)
		var centre := Vector2(focus.x, focus.y).lerp(goal, 1.0 - exp(-delta * 13.0))
		if focus.z <= 0.0:
			centre = goal
		var reach := move_toward(focus.w, side, delta * 3.4)
		var next := Vector4(centre.x, centre.y, pressure, reach) if pressure > 0 else Vector4.ZERO
		if focus != next:
			focus = next
			_base.set_instance_shader_parameter(&"edge_focus", focus)
		return

	var effort := 0.0
	if p.breath and p.breath.cues:
		effort = (1.0 - p.breath.shown_air) if p.breath.holding else p.breath.strain
	strain = move_toward(strain, effort, delta * (1.8 if effort > strain else 1.05))
	_hit = move_toward(_hit, 0.0, delta * 1.86)
	impact = move_toward(impact, _hit, delta * 5.2)
	var cover := clampf(1.0 - opened, 0.0, 1.0)
	var near := maxf(pressure, 0.67 * p.shown_leak())
	_boards.set_shader_parameter(&"shelter", cover)
	_boards.set_shader_parameter(&"strain", strain)
	_boards.set_shader_parameter(&"pressure", near)
	_boards.set_shader_parameter(&"impact", impact)
	_boards.set_shader_parameter(&"impact_x", _across)
	if cover <= 0.001:
		if is_instance_valid(_hand):
			_hand.stop()
		return
	if not is_instance_valid(_hand):
		_hand = preload("res://src/player/shelter_hand.gd").new()
		_hand.name = "ShelterHand"
		p.hide_overlay.add_child(_hand)
	_hand.present(strain, near, impact, p.shown_leak(), delta)
	_hand.modulate.a = cover
