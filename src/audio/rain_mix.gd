extends Node
## One outdoor bed and one indoor roof, both owned by the level. Mix
## continuously through the threshold. Neither is an AI stimulus.
var yard: AudioStreamPlayer
var roof: AudioStreamPlayer
var cover := 0.0
var _ready_mix := false


func _ready() -> void:
	yard = _layer("rain_yard")
	roof = _layer("rain_roof")


func _layer(id: String) -> AudioStreamPlayer:
	var layer := AudioStreamPlayer.new()
	layer.name = id
	layer.bus = Sfx.WORLD_BUS
	layer.stream = Sfx.stream_for(id)
	layer.volume_db = -80.0
	add_child(layer)
	return layer


func set_active(on: bool) -> void:
	for layer in [yard, roof]:
		if not on:
			layer.stop()
		elif layer.stream != null and not layer.playing:
			layer.play()
	if not on:
		_ready_mix = false


func mix_at(delta: float, intensity: float, under_roof: bool, breeze: float) -> void:
	var target := 1.0 if under_roof else 0.0
	cover = move_toward(cover, target, 1.65 * delta) if _ready_mix else target
	_ready_mix = true
	var amount := sqrt(intensity)
	yard.volume_db = Sfx.volume_of("rain_yard") + linear_to_db(maxf(0.0004,
			amount * lerpf(1.0, 0.17, cover) * (0.87 + 0.08 * breeze)))
	roof.volume_db = Sfx.volume_of("rain_roof") + linear_to_db(maxf(0.0004, amount * cover))
