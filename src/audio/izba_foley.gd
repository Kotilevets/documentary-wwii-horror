extends Node
## Short world sounds in the starting house. The draft supplies the wind
## envelope and the actual impact. Only physics ticks touch the sound rays.
## The house owns the voices, including their tails on scene exit.
const IMPACT := [
	[0.04, "curtain_gust", 1.0],
	[0.13, "cup_clink", 1.0],
	[0.38, "lantern_bail", 1.0],
	[0.55, "lime_fall", 1.0],
	[1.30, "lantern_bail", 0.59],
	[2.22, "lantern_bail", 0.32],
]
const EARSHOT_SQ := 16.0 * 16.0
var _source := {}
var _west := Vector3.ZERO
var _use_west := true
var _next := IMPACT.size()
var _first_kick := false
var _age := 0.0
var _rest := 0.0
var _gust := 0.0
var _rising := false
var _cloth: AudioStreamPlayer3D


func hang(field: Node3D, cup: Vector3, bail: Vector3, plaster: Node3D) -> void:
	name = "HouseSounds"
	field.add_child(self)
	var linen := field.get_node("Linen")
	_west = (linen.get_node("West") as Node3D).global_position
	_source = {
		"curtain_gust": (linen.get_node("Front") as Node3D).global_position,
		"cup_clink": field.to_global(cup),
		"lantern_bail": field.to_global(bail),
		"lime_fall": plaster.to_global(Vector3(0.13, 0.05, -0.19)),
	}


func set_moving(enabled: bool) -> void:
	set_physics_process(enabled)
	if enabled:
		return
	_next = IMPACT.size()
	_rest = 0.0
	_gust = 0.0
	_rising = false
	for player: AudioStreamPlayer3D in get_children():
		player.stop()
		player.queue_free()


func strike(first: bool) -> void:
	_first_kick = first
	_age = 0.0
	_next = 0
	# Leave the opening moments of the search clear for boots and voices.
	_rest = 10.0


func wind(gust: float) -> void:
	# Two thresholds prevent a slow wave from rattling the same curtain
	# twice. A missed wave stays missed even if the player comes closer.
	if gust < 0.19:
		_rising = true
	_gust = gust


func _physics_process(delta: float) -> void:
	_rest = maxf(0.0, _rest - delta)
	if _next < IMPACT.size():
		_age += delta
		while _next < IMPACT.size() and _age >= IMPACT[_next][0]:
			var cue: Array = IMPACT[_next]
			_next += 1
			var id: String = cue[1]
			if id == "lime_fall" and not _first_kick:
				continue
			_sound(id, _source[id], cue[2])
	if not _rising or _gust < 0.32:
		return
	_rising = false
	if _rest > 0.0:
		return
	_rest = 6.4
	_sound("curtain_soft", _west if _use_west else _source["curtain_gust"], 1.0)
	_use_west = not _use_west


func _sound(id: String, at: Vector3, gain: float) -> void:
	var ear := get_viewport().get_camera_3d()
	if ear == null or ear.global_position.distance_squared_to(at) >= EARSHOT_SQ:
		return
	if id.begins_with("curtain_"):
		if is_instance_valid(_cloth) and _cloth.playing:
			# Let a fresh gust take over from the quiet movement.
			_cloth.create_tween().tween_property(_cloth, "volume_db", -70.0, 0.12)
		_cloth = Sfx.play_at(id, at, gain, self)
	else:
		Sfx.play_at(id, at, gain, self)
