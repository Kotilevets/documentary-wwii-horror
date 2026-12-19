extends Node
## A visual aftereffect, independent of the act's minimum enemy distortion.
## It never writes to the panic meter or the camera transform.
var strength := 0.0
var _boy: Player
var _film: MeshInstance3D
var _scene: Node


func _ready() -> void:
	_boy = get_parent() as Player
	_scene = _boy.get_parent()
	_film = _boy.camera.get_node("PostProcess/BasePass")
	Perception.suppression_changed.connect(clear)
	Perception.act_changed.connect(clear)
	GameState.settings_changed.connect(_refresh)


func _refresh() -> void:
	if GameState.flag("reduce_motion"):
		clear()


func clear() -> void:
	if strength != 0.0:
		_apply(0.0)


func _process(delta: float) -> void:
	if strength == 0.0 and PanicSystem.level <= 0.24:
		return
	if not _boy.camera.current or _boy.is_input_locked() or _boy.archive_ui.is_open \
			or GameState.flag("reduce_motion") or Perception.is_suppressed() or Perception.in_safe_zone() \
			or Perception.sepia > 0.0 or Perception.illusion_factor <= 0.0 or TraumaEcho.showing_in(get_tree()):
		clear()
		return
	var fear := smoothstep(0.24, 0.83, PanicSystem.level)
	var target := fear * Perception.illusion_factor
	# Take a while to recognise the change and a little longer to shake it off.
	var next := move_toward(strength, target, delta * (0.50 if target > strength else 0.35))
	if next != strength:
		_apply(next)


func _apply(amount: float) -> void:
	strength = amount
	_film.set_instance_shader_parameter(&"unease", amount)
	for clock in get_tree().get_nodes_in_group(&"uneasy_clocks"):
		if _scene.is_ancestor_of(clock):
			clock.set_unease(amount)
