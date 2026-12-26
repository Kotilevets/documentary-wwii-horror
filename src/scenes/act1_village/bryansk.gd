extends CanvasLayer
## Keep the fictional setting and the dated archival reference separate.
const TEXT := "res://assets/data/bryansk.json"


func attach(level: LevelBase, first_evening: bool) -> void:
	name = "Bryansk"
	layer = 9
	level.add_child(self)
	var copy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXT))
	level.slice_finished.connect(_document.bind(level, copy), CONNECT_ONE_SHOT)
	if not first_evening:
		return
	var intro := VBoxContainer.new()
	intro.name = "Opening"
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(intro)
	intro.add_theme_constant_override("separation", 6)
	for spec in [["place", 22], ["title", 49], ["fiction", 23]]:
		var line := MenuStyle.label(copy[spec[0]], spec[1], MenuStyle.BRIGHT)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
		line.add_theme_constant_override("shadow_outline_size", 4)
		intro.add_child(line)
	# The field guide and the interaction keys occupy the top left.
	intro.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	intro.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	intro.position += Vector2(-84.0, 68.0)
	intro.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(0.25)
	t.tween_property(intro, "modulate:a", 1.0, 1.15)
	t.tween_interval(5.1)
	t.tween_property(intro, "modulate:a", 0.0, 1.5)
	t.tween_callback(intro.queue_free)
	level.player.archive_ui.opened.connect(intro.hide, CONNECT_ONE_SHOT)
	var seq := level.get_node("Invasion") as InvasionSequence
	seq.beat_changed.connect(_beat_changed)


func _beat_changed(beat: InvasionSequence.Beat) -> void:
	if beat != InvasionSequence.Beat.PROLOGUE and has_node("Opening"):
		$Opening.hide()


func _document(level: LevelBase, copy: Dictionary) -> void:
	var note := MenuStyle.label(copy["record"], 25, Color(0.78, 0.78, 0.75))
	note.name = "Glinnoye"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.caption.get_parent().add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	note.position.y += 156.0
	note.modulate.a = 0.0
	create_tween().tween_property(note, "modulate:a", 1.0, 0.6)
