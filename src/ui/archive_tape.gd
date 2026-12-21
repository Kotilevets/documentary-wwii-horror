extends VBoxContainer
## The archive uses the same monitor mix and timing as the recorder at home.
## This page owns no checkpoint and never saves a playback position.

const TapeVoice := preload("res://src/rendering/tape_voice.gd")
const PHOTO := "res://assets/textures/ui/camp_print.png"
var voice := TapeVoice.new()
var index: int:
	get: return voice.index
var playing: bool:
	get: return voice.playing
var paused: bool:
	get: return voice.paused
var _order: Array[int] = []
var _title: Label
var _time: Label
var _speaker: Label
var _words: Label
var _progress: ColorRect
var _play: Button
var _prev: Button
var _next: Button
var _back: Button
var _photo: TextureRect


func build(book) -> void:
	hide()
	set_process(false)
	position = Vector2(789, 44)
	size = Vector2(822, 836)
	add_theme_constant_override("separation", 13)
	add_child(voice)
	var heading := HBoxContainer.new()
	add_child(heading)
	var nameplate: Label = book._label(heading, "Голос на память", 28, book.MARK)
	nameplate.size_flags_horizontal = SIZE_EXPAND_FILL
	book._label(heading, "Семейная запись    ·    Художественный вымысел", 18, book.INK_FAINT)
	book._rule(self)

	var mount := PanelContainer.new()
	mount.custom_minimum_size = Vector2(612, 416)
	mount.size_flags_horizontal = SIZE_SHRINK_CENTER
	var mat := StyleBoxFlat.new()
	mat.bg_color = Color("fffaf0")
	mat.set_content_margin_all(12)
	mat.shadow_color = Color(0.13, 0.09, 0.05, 0.28)
	mat.shadow_size = 6
	mat.shadow_offset = Vector2(2, 4)
	mount.add_theme_stylebox_override("panel", mat)
	add_child(mount)
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mount.add_child(_photo)

	var cue := HBoxContainer.new()
	add_child(cue)
	_title = book._label(cue, "", 24, book.MARK)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_time = book._label(cue, "", 21, book.INK_FAINT)
	var track := ColorRect.new()
	track.custom_minimum_size.y = 5
	track.color = book.PAPER.darkened(0.15)
	add_child(track)
	_progress = ColorRect.new()
	_progress.color = book.MARK
	_progress.anchor_bottom = 1.0
	track.add_child(_progress)
	var dialogue := VBoxContainer.new()
	dialogue.size_flags_vertical = SIZE_EXPAND_FILL
	dialogue.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(dialogue)
	_speaker = book._label(dialogue, "", 21, book.MARK)
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words = book._label(dialogue, "", 27)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.add_theme_constant_override("line_spacing", 3)
	var actions := HBoxContainer.new()
	add_child(actions)
	_prev = book._button(actions, "Назад   ·   PgUp / LB", step.bind(-1))
	_play = book._button(actions, "", toggle_play)
	_next = book._button(actions, "Дальше   ·   PgDn / RB", step.bind(1))
	book._rule(self)
	var nav := HBoxContainer.new()
	add_child(nav)
	_back = book._button(nav, "Вернуться к записям", book._return_from_photo)
	book._button(nav, "Закрыть архив", book.close)


func listen(order: Array[int]) -> void:
	_order = order.duplicate()
	_photo.texture = load(PHOTO) as Texture2D
	show()
	voice.play(_order)
	_prev.visible = _order.size() > 1
	_next.visible = _prev.visible
	_play.grab_focus()
	_refresh()
	set_process(true)


func leave() -> void:
	set_process(false)
	voice.stop()
	_photo.texture = null
	hide()


func toggle_play() -> void:
	if not visible:
		return
	if playing:
		voice.pause(not paused)
	else:
		voice.play(_order)
	_refresh()


func step(direction: int) -> void:
	if visible and _order.size() > 1:
		voice.seek(posmod(index + direction, _order.size()))
		_refresh()


func _process(delta: float) -> void:
	if playing and not paused:
		voice.advance(delta)
		_refresh()


func _refresh() -> void:
	_title.text = "%02d / %02d    ·    %s" % [index + 1, _order.size(), voice.title]
	_time.text = "%s    /    %s" % [_clock(voice.elapsed), _clock(voice.duration)]
	_progress.anchor_right = voice.elapsed / maxf(voice.duration, 0.001)
	_speaker.text = voice.speaker
	_words.text = voice.text if playing else "Конец записи"
	_play.text = ("Сначала" if not playing else ("Продолжить" if paused else "Пауза")) + "   ·   P"


static func _clock(seconds: float) -> String:
	var whole := floori(seconds)
	return "%02d:%02d" % [floori(seconds / 60.0), whole % 60]
