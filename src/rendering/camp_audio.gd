extends Node
## One conversation at a time. Movement and the kitchen fire remain audible
## during a walk and stop with the viewport, including on an early exit.
const Visitor := preload("res://src/rendering/courier_audio.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
var wind := AudioStreamPlayer.new()
var fire := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var foot := AudioStreamPlayer.new()
var foley := AudioStreamPlayer.new()
var played: Array[int] = []
var stopped := false
var caption := ""
var left := 0.
var _alternate := false
static var _bird: AudioStreamWAV


func _ready() -> void:
	for p in [wind,fire,voice,foot,foley]:
		p.bus = Sfx.WORLD_BUS
		add_child(p)
	if not _bird:
		_bird = Visitor._sound(&"flute")
	wind.stream = Sfx.stream_for("wind")
	wind.volume_db = -15.
	wind.play()
	fire.stream = Stove._clip(&"fire")
	fire.volume_linear = 0.
	fire.play()


func sample(delta: float, distance: float, gain: float) -> void:
	left = maxf(0.,left-delta)
	fire.volume_linear = gain*.17*(1.-smoothstep(1.63,7.3,distance))
	wind.volume_linear = gain*.24


func say(id: int, clip: String) -> void:
	voice.stream = Sfx.stream_for(clip)
	voice.volume_db = Sfx.volume_of(clip)
	voice.play()
	played.append(id)


func step(boards: bool) -> void:
	_alternate = not _alternate
	var key := "step_player_board" if boards else ("step_gravel" if _alternate else "step_mud")
	foot.stream = Sfx.stream_for(key)
	foot.volume_db = -5. if boards else -11.
	foot.pitch_scale = .93 if _alternate else 1.04
	foot.play()
	caption = "plank" if boards else "foot"
	left = .52


func cue(key: String) -> void:
	caption = key
	left = 1.41 if key=="flute" else .85
	foley.stream = _bird if key=="flute" else Sfx.stream_for("cup_clink" if key=="soup" else "kit_clasp")
	foley.volume_db = -12. if key=="flute" else -7.
	foley.play()


func stop() -> void:
	stopped = true
	for p in [wind,fire,voice,foot,foley]:
		p.stop()
