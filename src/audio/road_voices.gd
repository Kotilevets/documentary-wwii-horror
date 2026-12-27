extends Node3D
## Witnesses describe many voices carrying into the surrounding district.
## The soundtrack is a dramatization and never feeds the patrol's hearing.
const ROOT := "res://assets/audio/sfx/road_"
var _bed := AudioStreamPlayer3D.new()
var _inner := AudioStreamPlayer.new()
var _outside := AudioStreamPlayer3D.new()
var _sub := Label.new()
var _voices: Dictionary
var _remaining := 0.
var _near := false
var line_id := ""
var _length := 0.
var _level_map: Dictionary
var _level: LevelBase


func attach(level: LevelBase, data: Dictionary) -> void:
	name = "RoadVoices"
	_level = level
	_voices = data.speech
	_level_map = data.levels
	level.add_child(self)
	var murmur := load(ROOT + "yard.ogg").duplicate() as AudioStreamOggVorbis
	murmur.loop = true
	_bed.stream = murmur
	_bed.position = Vector3(-9., 1.74, -103.)
	_bed.unit_size = 12.
	_bed.max_distance = 57.
	_bed.volume_db = -16.
	_bed.max_db = -15.
	_bed.attenuation_filter_cutoff_hz = 1950.
	_outside.unit_size = 8.
	_outside.max_db = -2.
	_outside.max_distance = 26.
	for p in [_bed, _inner, _outside]:
		p.bus = Sfx.WORLD_BUS
		add_child(p)
	var strip := CanvasLayer.new()
	strip.layer = 7
	add_child(strip)
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub.add_theme_font_size_override("font_size", 32)
	_sub.add_theme_color_override("font_color", Color("f5f2e8"))
	_sub.add_theme_color_override("font_outline_color", Color(0,0,0,.91))
	_sub.add_theme_constant_override("outline_size", 7)
	_sub.add_theme_constant_override("line_spacing", 6)
	strip.add_child(_sub)
	_sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub.offset_left = -789.
	_sub.offset_right = 789.
	_sub.offset_top = -242.
	_sub.offset_bottom = -128.
	_sub.hide()


func line_age() -> float:
	if idle():
		return -1.
	return preload("res://src/rendering/performance84.gd").playback(_outside if _outside.playing else _inner,_length-_remaining)


func level_at(key: String) -> float:
	if key != line_id or idle():
		return 0.
	var i := floori(line_age() * 20.)
	var values: Array = _level_map[key]
	return float(values[i]) * .01 if i >= 0 and i < values.size() else 0.


func idle() -> bool:
	return _remaining <= 0.


func say(key: String, origin := Vector3.ZERO) -> void:
	var line: Array = _voices[key]
	var take := load(ROOT + key + ".ogg") as AudioStreamOggVorbis
	line_id = key
	_remaining = take.get_length() + .36
	_length = _remaining
	_sub.text = "%s\n%s" % [line[0], line[1]]
	_sub.show()
	if origin == Vector3.ZERO:
		_inner.stream = take
		_inner.volume_db = -4.
		_inner.play()
	else:
		_outside.stream = take
		_outside.position = origin
		_outside.play()


func advance(pos: Vector3, ending: bool) -> void:
	var audible := not ending and pos.distance_squared_to(_bed.position) < 56.*56.
	if audible != _near:
		_near = audible
		if _near:
			_bed.play()
		else:
			_bed.stop()
	if ending and _remaining > 0.:
		_inner.stop()
		_outside.stop()
		_remaining = 0.
	_remaining = maxf(0., _remaining - get_physics_process_delta_time())
	_sub.visible = _remaining > 0. and not _level.player.satchel.is_open and not TraumaEcho.showing_in(get_tree())
