extends Node3D
## A low reflection from the burning roofs, behind the west window frame.
## These lights are deliberately outside the stealth model.
const VillageFire := preload("res://src/rendering/village_fire.gd")
var _fire: VillageFire
var _spill := SpotLight3D.new()
var _glint := OmniLight3D.new()
var _seconds := 0.0


func attach(level: LevelBase, fire: VillageFire) -> void:
	name = "IzbaAlarm"
	level.add_child(self)
	_fire = fire
	for light: Light3D in [_spill, _glint]:
		light.set_meta(&"visual_bounce", true)
		light.light_energy = 0.0
		light.light_color = Color(1.0, 0.81, 0.63)
		light.light_specular = 0.25
		add_child(light)
	_spill.position = Vector3(-2.66, 1.66, 6.02)
	_spill.spot_range = 5.3
	_spill.spot_angle = 19.0
	_spill.spot_angle_attenuation = 0.76
	_spill.look_at(Vector3(0.5, 0.38, 6.9))
	_glint.position = Vector3(-2.37, 1.5, 6.1)
	_glint.omni_range = 1.9


func _process(delta: float) -> void:
	var light := _fire.intensity.dot(Vector2(0.6, 0.4))
	if not GameState.flag("reduce_motion"):
		_seconds += delta
		light *= 0.94 + 0.042 * sin(_seconds * 3.2) + 0.018 * sin(_seconds * 5.8)
	_spill.light_energy = light * 0.89
	_glint.light_energy = light * 0.075
