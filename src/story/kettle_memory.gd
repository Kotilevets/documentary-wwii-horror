extends Node3D
## The cold hearth across the road. For a moment the kettle sounds just
## as it will in the investigator's office. Nothing here enters Stealth.

## Local to the Hearths batch in hamlet.gd. The spout points up and north.
const KETTLE := Vector3(7.9, 1.1, 4.47)
const SPOUT := Vector3(0, 0.274, -0.34)
const RANGE := 5.0

@onready var _road := get_parent() as LevelBase
@onready var _home := get_node("../Layout/BurnedVillage/Memory") as MemoryFlash
var _held := 0.0
var _remaining := 0.0
var _steam: SmoulderSmoke
var _simmer: AudioStreamPlayer3D
var _lid: AudioStreamPlayer3D


func _physics_process(delta: float) -> void:
	var eye := _road.player.camera
	var hearth := _road.get_node_or_null("FieldScenery/Hearths") as MeshInstance3D
	if hearth == null or not hearth.is_visible_in_tree() or not GameState.flag("scenery"):
		_break_off()
		return
	var pot := hearth.to_global(KETTLE)
	if eye.global_position.distance_squared_to(pot) > RANGE * RANGE or not _quiet():
		_break_off()
		return
	if _remaining > 0.0:
		_remaining -= delta
		if _remaining <= 0.0:
			_finish()
			return
		if _steam != null:
			_steam.visible = not GameState.flag("reduce_motion")
			if _remaining <= _steam.lifetime:
				_steam.emitting = false
		if is_instance_valid(_simmer):
			_simmer.volume_db = Sfx.volume_of("kettle_simmer") + linear_to_db(minf(0.9, _remaining))
		return
	# A glance at the overturned cup counts too. Seeing the little horse
	# in the opposite window makes recognition faster, never compulsory.
	if not Gaze.looks_at(eye, pot + Vector3(-0.06, 0.17, 0.15), 0.52, RANGE):
		_held = 0.0
		return
	_held += delta
	var familiar: bool = _road.get("saw_toy")
	if _held >= (0.32 if familiar else 0.65):
		_remaining = 4.4 if familiar else 3.0
		_lid = Sfx.play_at("kettle_lid", pot + Vector3.UP * 0.25, 0.75, self)
		if familiar:
			_simmer = Sfx.play_at("kettle_simmer", pot + SPOUT, 0.9, self)
		if not GameState.flag("reduce_motion"):
			_raise_steam(pot + SPOUT)


func _quiet() -> bool:
	var boy := _road.player
	return _road.echo_allowed() and not boy.is_hidden and not boy.is_input_locked() \
			and not boy.busy() and not boy.archive_ui.is_open and PanicSystem.level <= _home.calm_below \
			and not _home.active and not _home.ghost.visible and not _road._pursued() \
			and not TraumaEcho.holds_memories_off(get_tree())


func _break_off() -> void:
	_held = 0.0
	if _remaining > 0.0:
		_finish()


func _finish() -> void:
	set_physics_process(false)
	_remaining = 0.0
	for sound in [_simmer, _lid]:
		if is_instance_valid(sound):
			sound.stop()
			sound.queue_free()
	if _steam != null:
		_steam.hide()
		_steam.queue_free()


func _raise_steam(at: Vector3) -> void:
	# Same soft alpha-hashed particles as the ruined chimneys. Ordinary
	# blended particles disappear behind the full-screen film pass.
	_steam = SmoulderSmoke.new()
	_steam.name = "Steam"
	_steam.position = to_local(at)
	_steam.height = 0.68
	_steam.wind = Vector3(0.055, 0.0, 0.22)
	add_child(_steam)
	_steam.amount = 42
	_steam.preprocess = 0.0
	_steam.direction = Vector3(0, 1, -0.32).normalized()
	_steam.spread = 4.0
	_steam.emission_box_extents = Vector3(0.009, 0.005, 0.009)
	# A particle billboard can discard its instance scale. Size the actual
	# quad for the spout instead of inheriting the chimney's metre-wide puff.
	var puff := _steam.mesh as QuadMesh
	puff.size = Vector2(0.115, 0.14)
	var material := puff.material as StandardMaterial3D
	material.billboard_keep_scale = true
	material.albedo_color = Color(0.48, 0.48, 0.48)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_steam.scale_amount_min = 0.88
	_steam.scale_amount_max = 1.1
	var expansion := Curve.new()
	expansion.add_point(Vector2(0, 0.34))
	expansion.add_point(Vector2(0.6, 0.95))
	_steam.scale_amount_curve = expansion
	_steam.color_ramp.set_color(1, Color(0.48, 0.48, 0.48, 0.29))
	_steam.color_ramp.set_color(2, Color(0.38, 0.38, 0.38, 0.15))
	_steam.restart()
