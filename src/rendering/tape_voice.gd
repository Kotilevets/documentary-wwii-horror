extends Node
## A take is just the chosen questions in order. The same timeline drives
## the people at the table, the tape monitor and the album player.
signal finished
const DATA := "res://assets/data/tape.json"
const GAP := .38
const LEADER := .48
const TAIL := .51
var playing := false
var paused := false
var index := 0
var elapsed := .0
var duration := .0
var speaker := ""
var text := ""
var level := .0
var title := ""
var line := -1
var _line_time := .0
var _items: Array[int] = []
var _starts: Array[float] = []
var _voice := AudioStreamPlayer.new()
var _motor := AudioStreamPlayer.new()
var _words: Dictionary
var _live := false
static var _hiss: AudioStreamWAV


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA))


static func titles() -> Array:
	return story().titles


func _ready() -> void:
	_words = story()
	for p in [_voice,_motor]:
		p.bus = Sfx.WORLD_BUS
		add_child(p)
	if not _hiss:
		_hiss = _transport()
	_motor.stream = _hiss


func play(order: Array[int], start := 0, live := false) -> void:
	stop()
	if order.is_empty():
		return
	_live = live
	_items = order.duplicate()
	for choice in order:
		if choice<0 or choice>=_words.titles.size():
			stop()
			return
		_starts.append(duration)
		duration += LEADER+TAIL+GAP*2.
		for offset in 3:
			duration += float(_words.lines[4+3*choice+offset].seconds)
	seek(start)


func pause(on: bool) -> void:
	if not playing:
		return
	paused = on
	_voice.stream_paused = on
	_motor.stream_paused = on


func stop() -> void:
	_finish()
	_items.clear()
	_starts.clear()
	title = ""
	duration = .0
	elapsed = .0
	index = 0


func _finish() -> void:
	playing = false
	paused = false
	_motor.stop()
	_voice.stop()
	_motor.stream_paused = false
	_voice.stream_paused = false
	_clear()


func _clear() -> void:
	_line_time = .0
	text = ""
	speaker = ""
	level = .0
	line = -1


func seek(position: int) -> void:
	if _items.is_empty():
		return
	_finish()
	index = clampi(position,0,_items.size()-1)
	elapsed = _starts[index]
	title = _words.titles[_items[index]]
	playing = true
	_motor.volume_db = -12. if _live else -5.
	_motor.play()


func topic_elapsed() -> float:
	return elapsed-_starts[index] if playing else .0


func mark_live(scene: Node) -> void:
	var clip := str(_words.lines[line].clip) if playing and _live and line>=0 else ""
	preload("res://src/rendering/performance84.gd").mark(scene,clip,_line_time,_voice)


func advance(dt: float) -> void:
	if not playing or paused:
		return
	elapsed = minf(elapsed+maxf(.0,dt),duration)
	if elapsed>=duration:
		_finish()
		finished.emit()
		return
	while index+1<_items.size() and elapsed>=_starts[index+1]:
		index += 1
		title = _words.titles[_items[index]]
	var t := elapsed-_starts[index]-LEADER
	for offset in 3:
		var id := 4+3*_items[index]+offset
		var cue: Dictionary = _words.lines[id]
		if t<.0:
			break
		if t<float(cue.seconds):
			_line_time = t
			if line!=id:
				line = id
				speaker = cue.speaker
				text = cue.text
				var key: String = cue.clip if _live else cue.monitor
				_voice.stream = Sfx.stream_for(key)
				_voice.volume_db = Sfx.volume_of(key)
				_voice.play(t)
			var frame := t*20.
			var data: Array = cue.levels
			var i := mini(data.size()-1,int(frame))
			level = lerpf(data[i],data[mini(i+1,data.size()-1)],frame-i)*.01
			return
		t -= float(cue.seconds)+GAP
	_clear()


static func _transport() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6771
	var bytes := PackedByteArray()
	bytes.resize(44100*2)
	var prev := .0
	for i in 44100:
		var t := i/22050.
		var noise := rng.randf_range(-1.,1.)
		var motor := .008*sin(TAU*100.*t)+.003*sin(TAU*205.*t)
		var air := .013*(noise-.47*prev)*(.79+.19*sin(15.*TAU*t))
		bytes.encode_s16(i*2,roundi((air+motor)*32767.))
		prev = noise
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	clip.data = bytes
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = 44100
	return clip
