class_name ArchiveUI
extends CanvasLayer
## "Witness Archive" (docs/GAMEPLAY_AND_SHADERS.md, section 3).
## Document inspection: a clean realistic "scan" with no distortion
## (Perception suppression), tabs "Документ" / "Архивная справка".
## Journal (J): list of collected documents.
## The game is paused while it is open.

signal opened
signal closed

const PAPER := Color(0.92, 0.90, 0.85)
const INK := Color(0.08, 0.08, 0.08)
const INK_FAINT := Color(0.35, 0.35, 0.35)

var is_open := false
## In a level closing the archive returns the mouse to the look; in the
## main menu it stays visible.
var recapture_mouse := true
var current_document := ""

var _caption: Label
var _prev: Button
var _next: Button
var _index: Button
var _root: Control
var _journal: ItemList
var _tabs: TabContainer
var _doc_text: RichTextLabel
var _note_text: RichTextLabel
var _scan: TextureRect
var _journal_ids: Array[String] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("archive_journal") \
			or event.is_action_pressed("interact"):
		if Flicker.allow_swap():  # the paper comes and goes no faster than a flash can bear
			close()
		get_viewport().set_input_as_handled()


func open_document(document_id: String) -> void:
	var doc := ArchiveDB.get_document(document_id)
	if doc.is_empty():
		push_error("ArchiveUI: unknown document %s" % document_id)
		return
	current_document = document_id
	_collect()
	var i := _journal_ids.find(document_id)
	_caption.text = "Архив свидетеля"
	if i >= 0:
		_caption.text += "     ·     Лист %d из %d" % [i + 1, _journal_ids.size()]
	_prev.visible = i > 0
	_next.visible = i >= 0 and i + 1 < _journal_ids.size()
	_index.visible = true
	_doc_text.text = render_document(doc)
	_note_text.text = render_archive_note(doc)
	_tabs.current_tab = 0
	var path := "res://assets/textures/archive/%s.png" % document_id
	_scan.texture = load(path) as Texture2D if not doc.get("excerpt", false) and _verified(doc) and ResourceLoader.exists(path, "Texture2D") else null
	_tabs.set_tab_hidden(_scan.get_index(), _scan.texture == null)
	_tabs.visible = true
	_journal.visible = false
	if not is_open:
		_show()
	_doc_text.scroll_to_line(0)
	_note_text.scroll_to_line(0)
	_tabs.get_tab_bar().grab_focus()


func _collect() -> void:
	_journal_ids.clear()
	for id in GameState.archive:
		var doc := ArchiveDB.get_document(id)
		if not doc.is_empty() and doc.get("type") != "reference":
			_journal_ids.append(id)


func open_journal() -> void:
	if is_open:
		close()
		return
	_show_index()


func _show_index() -> void:
	_collect()
	_journal.clear()
	for id in _journal_ids:
		var doc := ArchiveDB.get_document(id)
		var title := _loc(doc.get("title", {}), id)
		_journal.add_item("Акт %d    ·    %s" % [int(doc.act), title])
	_caption.text = "Архив свидетеля     ·     Найдено %d" % _journal_ids.size()
	if _journal_ids.is_empty():
		_caption.text = "Здесь появятся найденные документы"
	_prev.visible = false
	_next.visible = false
	_index.visible = false
	_tabs.visible = false
	_journal.visible = true
	if not is_open:
		_show()
	if not _journal_ids.is_empty():
		_journal.select(maxi(0, _journal_ids.find(current_document)))
		_journal.ensure_current_is_visible()
		_journal.grab_focus()
	current_document = ""


func _turn(step: int) -> void:
	var i := _journal_ids.find(current_document)
	if i >= 0 and i + step >= 0 and i + step < _journal_ids.size():
		open_document(_journal_ids[i + step])


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	Perception.pop_suppression()
	get_tree().paused = false
	if recapture_mouse and not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _show() -> void:
	if not is_open:
		is_open = true
		Perception.push_suppression()
		get_tree().paused = true
	_root.visible = true
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened.emit()


# --- text rendering (static: used by tests) ------------------------------------

static func _summary(doc: Dictionary) -> String:
	return _loc(doc.get("player_note", doc.get("archive_note", {})), "")


static func _verified(doc: Dictionary) -> bool:
	var words: Dictionary = doc.get("text", {})
	var ref := str(doc.get("archive_id", "")).strip_edges()
	if doc.get("text_status") != "verified" or ref.is_empty():
		return false
	if str(words.get("ru", "")).strip_edges().is_empty() and str(words.get("de", "")).strip_edges().is_empty():
		return false
	var excerpt := bool(doc.get("excerpt", false))
	if excerpt and (str(doc.get("date", "")).is_empty() or str(doc.get("place", "")).is_empty()
			or str(words.get(str(doc.get("original_language", "")), "")).strip_edges().is_empty()):
		return false
	var catalogue := false
	var transcript := false
	for source in doc.get("sources", []):
		if not str(source.get("url", "")).begins_with("https://"):
			continue
		if str(source.get("title", "")).contains(ref):
			catalogue = true
		if source.get("kind") == "transcript":
			transcript = true
	return catalogue and (not excerpt or transcript)


static func render_document(doc: Dictionary) -> String:
	var out := "[font_size=26][b]%s[/b][/font_size]\n" % _loc(doc.get("title", {}), "")
	var de_title: String = doc.get("title", {}).get("de", "")
	if de_title != "":
		out += "[i]%s[/i]\n" % de_title
	if doc.has("date"):
		var stamp := str(doc.date)
		var parts := stamp.split("-")
		if parts.size() == 3:
			stamp = "%s.%s.%s" % [parts[2], parts[1], parts[0]]
		if doc.has("place"):
			stamp = "%s   ·   %s" % [doc.place, stamp]
		out += "[color=#595959]%s[/color]\n" % stamp
	out += "\n"
	if not _verified(doc):
		out += "[b]Игровой реквизит[/b]\n\n%s\n\n" % _summary(doc)
		out += "[color=#595959]Подлинный текст документа ещё не внесён. Во вкладке «Архивная справка» собраны материалы по теме.[/color]\n"
		return out
	if doc.get("excerpt", false):
		out += "[b]Фрагмент документа[/b]\n\n"
		out += "[font_size=23]%s[/font_size]\n\n" % str(doc.text[doc.original_language])
		out += "[color=#595959]%s\n\nМноготочие в скобках обозначает пропуск. " % doc.archive_id
		out += "Полный текст доступен по ссылке в «Архивной справке».[/color]\n"
		return out
	out += "[b]Подлинный документ[/b]    %s\n\n" % doc.archive_id
	var text: Dictionary = doc.get("text", {})
	if text.get("de", "") != "":
		out += "[b]Original:[/b]\n%s\n\n" % text.de
	if text.get("ru", "") != "":
		var heading := "Текст на русском" if doc.get("original_language") == "ru" else "Перевод"
		out += "[b]%s[/b]\n%s\n" % [heading, text.ru]
	return out


static func render_archive_note(doc: Dictionary) -> String:
	var out := "[font_size=22][b]Архивная справка[/b][/font_size]\n\n"
	out += "%s\n\n" % _summary(doc)
	out += "[i]Ссылки открываются в браузере.[/i]\n\n"
	var heading := "Публикация документа" if _verified(doc) else "Источники по теме"
	out += "[b]%s[/b]\n" % heading + _render_sources(doc.get("sources", []))
	for ref_id in doc.get("related", []):
		var ref := ArchiveDB.get_document(ref_id)
		if ref.is_empty():
			continue
		out += "\n[b]%s[/b]\n%s\n" % [_loc(ref.get("title", {}), ref_id), _summary(ref)]
		out += _render_sources(ref.get("sources", []))
	return out


## A source with a link is a link; a book without one is plain text (an empty link
## would open nothing).
static func _render_sources(sources: Array) -> String:
	var out := ""
	for s in sources:
		var url := str(s.get("url", ""))
		var title := str(s.get("title", url))
		out += ("• [url=%s]%s[/url]\n" % [url, title]) if url != "" else "• %s\n" % title
	return out


static func _loc(field, fallback: String) -> String:
	if field is Dictionary:
		var lang := TranslationServer.get_locale().substr(0, 2)
		return field.get(lang, field.get("ru", fallback))
	return str(field) if field != null else fallback


# --- layout --------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var paper := PanelContainer.new()
	paper.set_anchors_preset(Control.PRESET_CENTER)
	paper.custom_minimum_size = Vector2(860, 900)
	paper.position = -paper.custom_minimum_size * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.content_margin_left = 48
	style.content_margin_right = 48
	style.content_margin_top = 40
	style.content_margin_bottom = 40
	paper.add_theme_stylebox_override("panel", style)
	_root.add_child(paper)

	var box := VBoxContainer.new()
	paper.add_child(box)

	box.add_theme_constant_override("separation", 14)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 25)
	_caption.add_theme_color_override("font_color", INK)
	box.add_child(_caption)

	_tabs = TabContainer.new()
	_tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_paper_controls(_tabs)
	box.add_child(_tabs)
	_doc_text = _make_text("Документ")
	_note_text = _make_text("Архивная справка")
	_tabs.add_child(_doc_text)
	_tabs.add_child(_note_text)
	_scan = TextureRect.new()
	_scan.name = "Скан"
	_scan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_scan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.add_child(_scan)
	_tabs.set_tab_hidden(_scan.get_index(), true)

	_journal = ItemList.new()
	_journal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal.add_theme_color_override("font_color", INK)
	_journal.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_journal.add_theme_font_size_override("font_size", 20)
	_journal.add_theme_constant_override("v_separation", 16)
	_journal.item_activated.connect(func(i: int) -> void: open_document(_journal_ids[i]))
	_journal.item_clicked.connect(func(i: int, _p: Vector2, _b: int) -> void: open_document(_journal_ids[i]))
	box.add_child(_journal)

	var row := HBoxContainer.new()
	box.add_child(row)
	_prev = _button(row, "Предыдущий лист", _turn.bind(-1))
	_index = _button(row, "Все находки", _show_index)
	_next = _button(row, "Следующий лист", _turn.bind(1))
	_button(row, "Закрыть", close)


func _button(row: HBoxContainer, title: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.pressed.connect(action)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_paper_controls(btn)
	row.add_child(btn)
	return btn


## Paper look for default-theme controls: no grey panels, ink-colored text,
## thin ink frames for tabs and the button.
func _style_paper_controls(c: Control) -> void:
	var frame := func(bg: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = INK_FAINT
		s.set_border_width_all(1)
		s.set_content_margin_all(6)
		return s
	if c is TabContainer:
		c.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		c.add_theme_stylebox_override("tab_selected", frame.call(PAPER.darkened(0.12)))
		c.add_theme_stylebox_override("tab_unselected", frame.call(PAPER))
		c.add_theme_stylebox_override("tab_hovered", frame.call(PAPER.darkened(0.06)))
		c.add_theme_color_override("font_selected_color", INK)
		c.add_theme_color_override("font_unselected_color", INK_FAINT)
		c.add_theme_color_override("font_hovered_color", INK)
	elif c is Button:
		c.add_theme_stylebox_override("normal", frame.call(PAPER))
		c.add_theme_stylebox_override("hover", frame.call(PAPER.darkened(0.06)))
		c.add_theme_stylebox_override("pressed", frame.call(PAPER.darkened(0.12)))
		c.add_theme_color_override("font_focus_color", INK)
		c.add_theme_color_override("font_color", INK)
		c.add_theme_color_override("font_hover_color", INK)
		c.add_theme_color_override("font_pressed_color", INK)


func _open_link(meta: Variant) -> void:
	if str(meta) != "":
		OS.shell_open(str(meta))


func _make_text(title: String) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.name = title
	for key in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		t.add_theme_font_size_override(key, 19)
	t.bbcode_enabled = true
	t.selection_enabled = true
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.add_theme_color_override("default_color", INK)
	t.meta_clicked.connect(_open_link)
	return t
