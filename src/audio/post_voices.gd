extends Node
## Spoken fiction, separate from the patrol hearing model and archive sources.
const ROOT := "res://assets/audio/sfx/post_"
var _local := AudioStreamPlayer.new()
var _there := AudioStreamPlayer3D.new()
var _paper := AudioStreamPlayer3D.new()
var _text := Label.new()
var _lines: Dictionary
var _envelopes: Dictionary
var key := ""
var left := 0.
var age := 0.


func attach(root: LevelBase, lines: Dictionary) -> void:
	name = "PostVoices"
	_lines = lines
	_envelopes = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/act3/envelopes.json"))
	root.add_child(self)
	for speaker in [_local, _there, _paper]:
		speaker.bus = Sfx.WORLD_BUS
		add_child(speaker)
	_local.volume_db = -4.
	_there.unit_size = 7.
	_there.max_distance = 23.
	_there.max_db = -3.
	_paper.unit_size = 4.
	_paper.max_db = -10.
	_paper.stream = load(ROOT + "tear.ogg")
	var strip := CanvasLayer.new()
	strip.layer = 7
	add_child(strip)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 32)
	_text.add_theme_color_override("font_color", Color("f5f2e8"))
	_text.add_theme_color_override("font_outline_color", Color(0,0,0,.91))
	_text.add_theme_constant_override("outline_size", 7)
	_text.add_theme_constant_override("line_spacing", 6)
	strip.add_child(_text)
	_text.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_text.offset_left = -706.
	_text.offset_right = 706.
	_text.offset_top = -272.
	_text.offset_bottom = -128.
	_text.hide()


func say(id: String, at := Vector3.ZERO) -> void:
	stop()
	key = id
	age = 0.
	var take := load(ROOT + id + ".ogg") as AudioStreamOggVorbis
	var line: Array = _lines[id]
	_text.text = "%s\n%s" % [line[0], line[1]]
	left = take.get_length() + .26
	_text.show()
	if at == Vector3.ZERO:
		_local.stream = take
		_local.play()
	else:
		_there.position = at
		_there.stream = take
		_there.play()


func tear(at: Vector3) -> void:
	_paper.position = at
	_paper.play()


func speech_time() -> float:
	return preload("res://src/rendering/performance84.gd").playback(_there if _there.playing else _local,age)


func strength() -> float:
	var values: Array = _envelopes.get(key, [])
	var i := floori(speech_time() * 20.)
	return float(values[i]) * .01 if i < values.size() else 0.


func stop() -> void:
	_local.stop()
	_there.stop()
	key = ""
	left = 0.
	_text.hide()


func advance(delta: float, obscured: bool) -> void:
	if left > 0.:
		age += delta
		left = maxf(0., left - delta)
		if left == 0.:
			key = ""
	_text.visible = left > 0. and not obscured
