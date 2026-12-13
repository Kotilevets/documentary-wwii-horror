class_name SceneMusic
extends AudioStreamPlayer
## Local audition only. Read the selected MP3 directly from the ignored
## folder, without import sidecars, global playback or gameplay noise.

const PREVIEW := "res://music/preview.cfg"
const GAIN_DB := -23.0

var _fade: Tween


static func start(scene: Node, cue: String) -> void:
	if not FileAccess.file_exists(PREVIEW) or scene.has_node("SceneMusic"):
		return
	var config := ConfigFile.new()
	if config.load(PREVIEW) != OK:
		return
	var file := str(config.get_value("tracks", cue, ""))
	if file != file.get_file() or file.get_extension().to_lower() != "mp3":
		return
	var path := PREVIEW.get_base_dir().path_join(file)
	if not FileAccess.file_exists(path):
		return
	var track := AudioStreamMP3.load_from_file(path)
	if track == null:
		return
	track.loop = false
	var music := SceneMusic.new()
	music.name = "SceneMusic"
	music.stream = track
	music.bus = Sfx.WORLD_BUS
	music.process_mode = Node.PROCESS_MODE_PAUSABLE
	music.volume_db = -60.0
	scene.add_child(music)
	music.finished.connect(music.queue_free)
	music.play()
	music._fade = music.create_tween()
	music._fade.tween_property(music, "volume_db", GAIN_DB, 1.5)


static func fade_out(scene: Node) -> void:
	var music := scene.get_node_or_null("SceneMusic") as SceneMusic
	if music == null:
		return
	music._fade.kill()
	music._fade = music.create_tween()
	music._fade.tween_property(music, "volume_db", -60.0, 0.8)
	music._fade.tween_callback(music.queue_free)
