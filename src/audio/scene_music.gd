class_name SceneMusic
extends AudioStreamPlayer
## Scene-owned music. Only the World bus hears it, never gameplay AI.

const PREVIEW := "res://music/preview.cfg"
# The package excludes the whole local music folder, including its cfg.
# Keep the three original names available beside the executable as well.
const TAKES := {
	"menu": "1. Главная тема (Напев  Колыбельная).mp3",
	"dream": "Сон между актами искажённая память.mp3",
	"dugout": "Землянка у костра Акт III (вариант с гармонью).mp3",
}
const SCORE_DIR := "res://assets/audio/score"
const RATE := 8000
static var _loops: Array[AudioStreamWAV] = []
var _layer := -1
var _gain := 0.0
var _leaving := false
var _cue := ""
var _presence := 0.0


static func start(scene: Node, cue: String) -> void:
	if not TAKES.has(cue) or scene.has_node("SceneMusic"):
		return
	if cue in ["menu", "dream"]:
		score(scene, 0.84 if cue == "dream" else 1.0)
	var folder := PREVIEW.get_base_dir()
	if not FileAccess.file_exists(PREVIEW) and not scene.scene_file_path.is_empty():
		folder = OS.get_executable_path().get_base_dir().path_join("music")
	var track := load_take(folder, cue)
	if track != null:
		_attach(scene, "SceneMusic", track, -1, 1.0, cue)


static func load_take(folder: String, cue: String) -> AudioStreamMP3:
	if not TAKES.has(cue):
		return null
	var path := resolve_take(folder, cue)
	if not path.is_empty():
		var preview := AudioStreamMP3.load_from_file(path)
		if preview != null and preview.get_length() > 0.0:
			preview.loop = false
			return preview
	# Imported recordings use Godot remaps. Local configuration cannot
	# redirect a packaged cue or change the shared import's loop settings.
	var bundled := SCORE_DIR.path_join(str(TAKES[cue]))
	if not ResourceLoader.exists(bundled, "AudioStreamMP3"):
		return null
	var recording := ResourceLoader.load(bundled, "AudioStreamMP3") as AudioStreamMP3
	if recording == null or recording.get_length() <= 0.0:
		return null
	if recording.loop:
		recording = recording.duplicate() as AudioStreamMP3
		recording.loop = false
	return recording


static func take_name(config: ConfigFile, cue: String) -> String:
	if not TAKES.has(cue):
		return ""
	var file := str(config.get_value("tracks", cue, TAKES[cue]))
	if file != file.get_file() or file.contains(":") or file.contains("\\") or file.get_extension().to_lower() != "mp3":
		return ""
	return file


static func resolve_take(folder: String, cue: String) -> String:
	var cfg := folder.path_join("preview.cfg")
	var config := ConfigFile.new()
	if FileAccess.file_exists(cfg) and config.load(cfg) != OK:
		return ""
	var file := take_name(config, cue)
	if file.is_empty():
		return ""
	var path := folder.path_join(file)
	if FileAccess.file_exists(path):
		return path
	if file != TAKES[cue]:
		return ""
	# The supplied dream alternate has no space before its trailing 1.
	var suffix := "1.mp3" if cue == "dream" else " 1.mp3"
	var alternate := folder.path_join(file.get_basename() + suffix)
	return alternate if FileAccess.file_exists(alternate) else ""


static func score(scene: Node, pitch: float = 1.0) -> void:
	if scene.scene_file_path.is_empty() or scene.has_node("Undertone"):
		return
	if _loops.is_empty():
		_loops.append(_tone(146.875, 220.0))
		_loops.append(_tone(155.5, 219.875))
	_attach(scene, "Undertone", _loops[0], 0, pitch)
	_attach(scene, "Tension", _loops[1], 1, pitch)


static func _attach(scene: Node, title: String, audio: AudioStream, layer: int, pitch: float, cue: String = "") -> void:
	var music := SceneMusic.new()
	music.name = title
	music.stream = audio
	music.bus = Sfx.WORLD_BUS
	music.pitch_scale = pitch
	music.process_mode = Node.PROCESS_MODE_PAUSABLE
	music.volume_db = -100.0
	music._layer = layer
	music._cue = cue
	music._presence = 1.0 if layer < 0 else 0.0
	scene.add_child(music)
	music.finished.connect(music.queue_free)
	music.play()


static func _tone(root: float, top: float) -> AudioStreamWAV:
	# All partials and envelopes close on sample zero after eight seconds.
	var count := RATE * 8
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in count:
		var t := TAU * i / RATE
		var swell := 0.22 + 0.15 * sin(t / 8.0)
		var wave := 0.38 * sin(root * t) + swell * sin(top * t)
		wave += 0.15 * sin((root + 0.125) * t) + 0.07 * sin(root * 3.0 * t)
		pcm.encode_s16(i * 2, int(32760.0 * wave))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	audio.data = pcm
	audio.loop_end = count
	audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return audio


## x is the recorded cue, y the low drone, z the dissonant layer.
## Don't double the bed when a real take is present. Tension can still
## enter above it as the melody retreats, without speeding up the take.
static func mix_for(panic: float, recorded: float) -> Vector3:
	var stress := smoothstep(0.18, 0.92, panic)
	var weight := clampf(recorded, 0.0, 1.0)
	return Vector3(0.085 * weight * (1.0 - 0.68 * stress),
			0.070 * (1.0 - stress) * (1.0 - weight),
			0.058 * stress * (1.0 - 0.18 * weight))


static func tail_weight(length: float, elapsed: float) -> float:
	if length <= 0.0:
		return 0.0
	return smoothstep(0.0, minf(length * 0.4, 3.0), length - elapsed)


func _process(delta: float) -> void:
	var scene := get_parent()
	var boy := Stealth.player as Player
	var hush := is_instance_valid(boy) and (boy.is_hidden or (boy.breath != null and boy.breath.holding))
	var panic := PanicSystem.level if scene.is_in_group("levels") else 0.0
	var take := scene.get_node_or_null("SceneMusic") as SceneMusic
	if _layer < 0:
		# A resumed road scene can have left the dugout without crossing its trigger again.
		if _cue == "dugout" and scene.has_method("guide_stage") and scene.call("guide_stage") != "DUGOUT":
			_leaving = true
		_presence = tail_weight(stream.get_length(), get_playback_position())
	var weight := take._presence if take != null and not take._leaving else 0.0
	var gains := mix_for(panic, weight)
	var target: float = gains[_layer + 1]
	var fade := scene.get_node_or_null("Overlay/Fade") as ColorRect
	if fade != null:
		target *= 1.0 - fade.modulate.a
	var volume := clampf(float(GameState.settings.get("music_volume", 0.65)), 0.0, 1.0)
	target *= volume
	if hush or _leaving:
		target = 0.0
	var tau := 0.07 if hush or volume == 0.0 else (0.24 if target < _gain else 0.95)
	_gain = lerpf(_gain, target, 1.0 - exp(-delta / tau))
	volume_db = linear_to_db(maxf(0.00001, _gain))
	if _leaving and _gain < 0.0001:
		queue_free()


static func fade_out(scene: Node) -> void:
	for key in ["SceneMusic", "Undertone", "Tension"]:
		var music := scene.get_node_or_null(key) as SceneMusic
		if music != null and (key == "SceneMusic" or GameState.act_index(scene.scene_file_path) < 0):
			music._leaving = true
