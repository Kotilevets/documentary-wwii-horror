extends RefCounted
## One wind clock for both windows, the lamp and the cup. Only a physical
## kick chips the lime. A checkpoint starts with the fragments at rest.
const Studies := preload("res://src/rendering/study_props.gd")
const Plaster := preload("res://src/rendering/plaster_fall.gd")
const Foley := preload("res://src/audio/izba_foley.gd")
const SETTLED := 5.0
const BAIL := Vector3(-1.4, 1.409, 7.2)
const CUP := Vector3(-1.86, 0.75, 7.345)
const CUP_SIZE := 1.23

var age := -1.0
var gust := 0.0
var shock := 0.0
var angle := 0.0
var _moving := false
var _sound: Foley
var _door: IzbaDoor
var _lamp: MeshInstance3D
var _rest: Transform3D
var _linen: Node3D
var _plaster: Node3D
var _tea: ShaderMaterial
var _film: MeshInstance3D
var _surface := Vector3.ZERO
var _kick_time := -1.0
var _time := 0.0


func listen(level: LevelBase) -> void:
	_door = level.get_node("IzbaDoor")
	_door.kicked.connect(_impact)
	_film = level.player.camera.get_node("PostProcess/BasePass")
	if _door.start_open:
		age = SETTLED


func furnish(field: Node3D) -> void:
	_linen = field.get_node("Linen")
	_lamp = field.get_node_or_null("Lantern")
	if _lamp == null:
		_lamp = field.get_node("StockLamp")
	_rest = _lamp.transform
	_plaster = Plaster.attach(field)
	_make_cup(field)
	_sound = Foley.new()
	_sound.hang(field, _surface, BAIL, _plaster)


func set_moving(enabled: bool) -> void:
	_moving = enabled
	if _sound:
		_sound.set_moving(enabled)
	if not enabled:
		_kick_time = -1.0
		if age >= 0.0:
			age = SETTLED
	if _lamp:
		_show()


func _impact() -> void:
	if _moving:
		_sound.strike(age < 0.0)
	if age < 0.0:
		age = 0.0 if _moving else SETTLED
	_kick_time = _time if _moving else -1.0
	if _lamp:
		_show()


func advance(seconds: float) -> void:
	if age >= 0.0 and age < SETTLED:
		age = minf(SETTLED, age + maxf(0.0, seconds - _time))
	_time = seconds
	_show()


func _show() -> void:
	# Same travelling wave as the grass outside, sampled at the sill.
	var air := smoothstep(0.0, 1.28, absf(_door.rotation.y))
	var phase := -1.5 * 0.52 - 3.7 * 0.23 - 1.65 * _time
	var wind := 0.53 + 0.32 * sin(phase) + 0.14 * sin(phase * 2.19)
	gust = clampf((0.55 + air * 0.67) * wind, 0.0, 1.0) if _moving else 0.0
	var t := _time - _kick_time if _kick_time >= 0.0 else SETTLED
	shock = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.16, 1.12, t))
	_linen.set_draft(_time if _moving else 0.0, gust, shock)
	if _moving:
		_sound.wind(gust)
	# Damped free response of a 21 cm pendulum. The bail stays on
	# the hook and the existing gameplay light stays inside the globe.
	var sway := 0.045 * sin(phase + 0.72) * gust * smoothstep(0.0, 0.6, _time)
	var kick := sin(6.82 * t) * exp(-0.48 * t) * (1.0 - smoothstep(3.2, SETTLED, t))
	angle = clampf(sway + 0.203 * kick, -0.19, 0.19)
	var turn := Basis(Vector3(0.65, 0, -0.76).normalized(), angle)
	_lamp.transform = Transform3D(turn * _rest.basis, BAIL + turn * (_rest.origin - BAIL))
	if _plaster.age != age:
		_plaster.set_age(age)
	var state := Vector3(_time if _moving else 0.0, gust, kick)
	_tea.set_shader_parameter(&"draft", state)
	# In the prologue the room is sepia and the window shadows are off.
	# Let the cup use the same depth sample even then, close to the table.
	var eye := _film.get_viewport().get_camera_3d()
	var nearby := _moving and eye != null and eye.global_position.distance_squared_to(_surface) < 16.0
	_film.set_instance_shader_parameter(&"tea_air", state if nearby else Vector3.ZERO)


func _make_cup(field: Node3D) -> void:
	# Local centre of the enamel cylinder, away from the handle.
	var mug := Studies.place(field, "mug", CUP, -1.32, CUP_SIZE)
	var radius := 0.053
	_surface = CUP + Vector3.UP * 0.087
	if mug:
		_surface = mug.to_global(Vector3(0.0026, 0.0707, 0.0025))
	else:
		var props := preload("res://src/rendering/hamlet.gd").new()
		props._place(field, "TinCup", CUP, 12.0, props._enamel_cup.bind(
				Vector3.ZERO, Basis(Vector3.UP, -0.22), 0.79))
		radius = 0.044
	Studies.contact(field, "CupContact", Vector3(_surface.x, CUP.y, _surface.z), Vector2.ONE * radius * 3.25)
	var bread := field.get_parent().get_node_or_null("IzbaA/Bread") as Pickup
	if bread and not bread.is_queued_for_deletion():
		var base := field.to_local(bread.global_position) - Vector3.UP * 0.04
		var shadow := Studies.contact(field, "BreadContact", base, Vector2(0.224, 0.142))
		if shadow:
			bread.tree_exiting.connect(shadow.queue_free, CONNECT_ONE_SHOT)
	var surface := MeshInstance3D.new()
	surface.name = "Tea"
	var disc := CylinderMesh.new()
	disc.radial_segments = 48
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.002
	surface.mesh = disc
	surface.position = _surface
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	surface.visibility_range_end = 12.0
	_tea = ShaderMaterial.new()
	_tea.shader = preload("res://src/rendering/shaders/tea.gdshader")
	surface.material_override = _tea
	field.add_child(surface)
	_film.set_instance_shader_parameter(&"tea_source", _surface)
