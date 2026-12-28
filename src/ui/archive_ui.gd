class_name ArchiveUI
extends CanvasLayer
## "Witness Archive" (docs/GAMEPLAY_AND_SHADERS.md, section 3).
## A two-page album. The index never reveals missing titles. The reader
## shows the document, provenance and an optional verified scan without
## perception effects. Only presentation changes when the order changes.
## The game is paused while it is open.

signal opened
signal closed

const PAPER := Color(0.92, 0.90, 0.85)
const INK := Color(0.08, 0.08, 0.08)
const INK_FAINT := Color(0.35, 0.35, 0.35)

const MARK := Color("345650")
const KeepsakeInk := preload("res://src/rendering/keepsake_ink.gd")
const ArchiveTape := preload("res://src/ui/archive_tape.gd")
const MEADOW := "res://assets/textures/ui/reunion_meadow.png"
const REUNION := "res://assets/textures/ui/reunion_print.png"

var _spread: Control
var _total: Label
var _by_act: Label
var _order: Button
var _pin: Button
var _jump: Button
var _before: Button
var _post_notes := false
var _epilogue_notes := false
var _epilogue_button: Button
var _chapter_switch: Button
var _road_button: Button
var _road_page: VBoxContainer
var _road_copy: RichTextLabel
var _road_label: Label
var _road_number := 0
var _road_ids: Array
var _road_link: Button
var _ribbon: ColorRect
var _preview: RichTextLabel
var _read: Button
var _close_button: Button
var _available: Array[String] = []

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
var _journal_by_date := false
var _document_page: VBoxContainer
var _photo_page: VBoxContainer
var _photo_button: Button
var _tape_button: Button
var _tape: ArchiveTape
var _photo_back: Button
var _print: TextureRect
var _photo_title: Label
var _photo_caption: Label
var _photo_keys: Label
var _photo_switch: Button
var _photo_flip: Button
var _showing_first := false
var _showing_back := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The journal is frequently never opened during a scene. Build on first use.
	# Keep the CanvasLayer and signals alive so owners can connect immediately.
	set_process_input(false)
	set_process_unhandled_input(false)


func _ensure_built() -> void:
	if is_instance_valid(_root):
		return
	_build()
	_root.hide()
	set_process_input(true)
	set_process_unhandled_input(true)


func _input(event: InputEvent) -> void:
	if not is_open or not _root.visible:
		return
	# ItemList consumes printable keys for incremental search.
	if _tape_button.is_visible_in_tree() and _tape_shortcut(event):
		_toggle_tape()
		get_viewport().set_input_as_handled()
		return
	# A is also "interact" in the level, which would close the archive.
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		var focus := get_viewport().gui_get_focus_owner() as Button
		if focus and (focus == _before or focus == _road_button or _road_page.is_ancestor_of(focus) or focus == _tape_button or _tape.is_ancestor_of(focus)):
			get_viewport().set_input_as_handled()
			focus.pressed.emit()


static func _tape_shortcut(event: InputEvent) -> bool:
	return (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_STICK) \
			or (event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_T or event.physical_keycode == KEY_T))


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if _tape_button.visible and _tape_shortcut(event):
		_toggle_tape()
		get_viewport().set_input_as_handled()
		return
	if _tape.visible and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_P or event.physical_keycode == KEY_P):
		_tape.toggle_play()
		get_viewport().set_input_as_handled()
		return
	if _photo_flip.is_visible_in_tree() and ((event is InputEventKey and event.pressed and not event.echo
			and (event.keycode == KEY_R or event.physical_keycode == KEY_R)) or
			(event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y)):
		_flip_photo()
		get_viewport().set_input_as_handled()
		return
	if _photo_button.visible and event is InputEventJoypadButton and event.pressed \
			and event.button_index == JOY_BUTTON_X:
		_toggle_photo()
		get_viewport().set_input_as_handled()
		return
	if (_road_page.visible or _photo_page.visible or _tape.visible) and (event.is_action_pressed("ui_cancel") or
			(event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)):
		_return_from_photo()
		get_viewport().set_input_as_handled()
		return
	var turning_print := _photo_switch.is_visible_in_tree()
	if _road_page.visible or _tape.visible or turning_print or (_tabs.is_visible_in_tree() and _tabs.current_tab < 2):
		var step := 0
		if event.is_action_pressed("ui_page_up"):
			step = -1
		elif event.is_action_pressed("ui_page_down"):
			step = 1
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
				step = -1
			elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				step = 1
		if step != 0:
			if _road_page.visible:
				_road_step(step)
			elif _tape.visible:
				_tape.step(step)
			elif turning_print:
				_switch_photo()
			else:
				var page := _doc_text if _tabs.current_tab == 0 else _note_text
				page.get_v_scroll_bar().value += step * page.size.y * 0.8
			get_viewport().set_input_as_handled()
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
	_ensure_built()
	_collect()
	# Only a reader changing tabs should update the bookmark. Hiding a scan
	# or restoring a leaf can also emit tab_changed.
	_tabs.hide()
	current_document = document_id
	_show_leaf(document_id)
	_doc_text.text = render_document(doc)
	_note_text.text = render_archive_note(doc)
	var path := "res://assets/textures/archive/%s.png" % document_id
	_scan.texture = load(path) as Texture2D if not doc.get("excerpt", false) and _verified(doc) and ResourceLoader.exists(path, "Texture2D") else null
	_tabs.set_tab_hidden(_scan.get_index(), _scan.texture == null)
	var tab := GameState.archive_tab if document_id == _bookmark() else 0
	_tabs.current_tab = tab if _can_read_tab(tab) else 0
	_tabs.visible = true
	if not is_open:
		_show()
	_doc_text.scroll_to_line(0)
	_note_text.scroll_to_line(0)
	_tabs.get_tab_bar().grab_focus()


func _collect() -> void:
	(_photo_button.get_parent() as HBoxContainer).visible = GameState.has_family_album()
	_photo_button.visible = GameState.has_first_print() or GameState.has_reunion_photo()
	_tape_button.visible = not GameState.family_tape().is_empty()
	var family := "Первый снимок" if GameState.has_first_print() else "Под яблоней"
	if GameState.has_first_print() and GameState.has_reunion_photo():
		family = "Два снимка"
	_photo_button.text = "Семейный альбом     ·     %s     ·     X на геймпаде" % family
	if _tape_button.visible:
		_photo_button.text = "Семейный альбом   ·   X"
	var ids: Array[String] = []
	for id in GameState.archive:
		var doc := ArchiveDB.get_document(id)
		if not doc.is_empty() and doc.get("type") != "reference" and not ids.has(id):
			ids.append(id)
	if GameState.archive_by_date:
		ids.sort_custom(_older)
	if _available.is_empty():
		_available = GameState.collectible_documents()
	_update_progress(ids)
	_order.disabled = ids.size() < 2
	_order.text = "По порядку находок" if GameState.archive_by_date else "По дате источника"
	# Sorting can change the captions even when the list is already chronological.
	if _journal_ids == ids and _journal_by_date == GameState.archive_by_date:
		return
	_journal_ids = ids
	_journal_by_date = GameState.archive_by_date
	_journal.clear()
	for i in ids.size():
		var doc := ArchiveDB.get_document(ids[i])
		var title := _loc(doc.get("title", {}), ids[i])
		var line := "%02d    %s" % [i + 1, title]
		if GameState.archive_by_date:
			var stamp := _date_key(ids[i]).left(4)
			line = "%s     ·     %s" % [line, stamp if stamp != "" else "без даты"]
		_journal.add_item(line)
		_journal.set_item_tooltip(i, title)


func _update_progress(ids: Array[String]) -> void:
	var lines := PackedStringArray()
	var found := 0
	var total := 0
	for i in GameState.ACTS.size():
		var owned := 0
		var count := 0
		for id in _available:
			var doc := ArchiveDB.get_document(id)
			if int(doc.get("act", 0)) == i + 1 and doc.get("type") != "reference":
				count += 1
				owned += int(ids.has(id))
		if count > 0:
			lines.append("%s     ·     %d из %d" % [GameState.ACTS[i].title, owned, count])
			total += count
			found += owned
	_total.text = "Найдено %d из %d за все прохождения" % [found, total] if total > 0 else "Найдено %d" % ids.size()
	_by_act.text = "\n".join(lines)
	_by_act.visible = not lines.is_empty()


# Dates on references or props do not date the objects in the game.
static func _date_key(id: String) -> String:
	var doc := ArchiveDB.get_document(id)
	return str(doc.get("date", "")) if _verified(doc) else ""


static func _older(a: String, b: String) -> bool:
	var x := _date_key(a)
	var y := _date_key(b)
	if x == y:
		return GameState.archive.find(a) < GameState.archive.find(b)
	return not x.is_empty() and (y.is_empty() or x < y)


func _selected_id() -> String:
	var indices := _journal.get_selected_items()
	return "" if indices.is_empty() else _journal_ids[indices[0]]


func _order_changed() -> void:
	if _journal_ids.size() < 2:
		return
	var viewing_photo := _photo_page.visible
	var reverse := _showing_back
	var id := _selected_id()
	var mark := _bookmark()
	GameState.save_archive_view(mark, not GameState.archive_by_date, GameState.archive_tab)
	_collect()
	if not current_document.is_empty():
		_show_leaf(current_document, _tape.visible)
	else:
		_preview_leaf(_journal_ids.find(id), _tape.visible)
	if _tape.visible:
		_ribbon.hide()
	if viewing_photo:
		_open_photo(_showing_first, reverse)


func _bookmark() -> String:
	var id := GameState.archive_bookmark
	return id if _journal_ids.has(id) and GameState.archive.has(id) else ""


func _toggle_bookmark() -> void:
	if not _journal_ids.has(current_document) or not GameState.archive.has(current_document):
		return
	if _bookmark() == current_document:
		GameState.save_archive_view("", GameState.archive_by_date, 0)
	else:
		GameState.save_archive_view(current_document, GameState.archive_by_date, _tabs.current_tab)
	_update_ribbon()


func _can_read_tab(tab: int) -> bool:
	return tab >= 0 and tab < _tabs.get_tab_count() and not _tabs.is_tab_hidden(tab)


func _tab_changed(tab: int) -> void:
	if not is_open or not _tabs.visible or current_document.is_empty() or current_document != _bookmark():
		return
	if tab != GameState.archive_tab and _can_read_tab(tab):
		GameState.save_archive_view(current_document, GameState.archive_by_date, tab)


func _jump_to_bookmark() -> void:
	var mark := _bookmark()
	if not mark.is_empty():
		open_document(mark)


func _update_ribbon() -> void:
	var mark := _bookmark()
	var at := _journal_ids.find(mark)
	var marked := at >= 0 and mark == current_document
	_ribbon.visible = marked
	_pin.visible = _journal_ids.has(current_document)
	_pin.text = "Убрать закладку" if marked else "Заложить лист"
	# Keep the four-button footer inside the 632px left leaf; the long
	# bookmark caption formerly expanded the whole photo index to 679px.
	_jump.text = "К закладке · %02d" % (at + 1) if at >= 0 else "Закладки нет"
	_jump.tooltip_text = "К закладке: лист %02d" % (at + 1) if at >= 0 else "Закладка пока не создана"
	_jump.disabled = at < 0 or marked


func _select_row(i: int) -> void:
	if i < 0 or i >= _journal_ids.size():
		_journal.deselect_all()
		return
	if not _journal.is_selected(i):
		_journal.select(i)
	_journal.ensure_current_is_visible()


func _show_leaf(id: String, keep_tape := false) -> void:
	if not keep_tape:
		_leave_photo()
	var i := _journal_ids.find(id)
	_select_row(i)
	_caption.text = "Документ"
	if i >= 0:
		_caption.text = "Лист %02d из %02d" % [i + 1, _journal_ids.size()]
	_prev.visible = i > 0
	_next.visible = i >= 0 and i + 1 < _journal_ids.size()
	_index.visible = true
	_preview.hide()
	_read.hide()
	_update_ribbon()


func open_journal() -> void:
	if is_open:
		close()
		return
	_show_index()


func _show_index() -> void:
	_ensure_built()
	var id := current_document if not current_document.is_empty() else _selected_id()
	_collect()
	var mark := _bookmark()
	if not is_open and not mark.is_empty():
		id = mark
	_preview_leaf(_journal_ids.find(id))
	if not is_open:
		_show()
	if not _journal_ids.is_empty():
		_journal.grab_focus()
	elif _photo_button.visible:
		_toggle_photo()
	elif _tape_button.visible:
		_toggle_tape()
	else:
		_close_button.grab_focus()


func _preview_leaf(i: int, keep_tape := false) -> void:
	if not keep_tape:
		_leave_photo()
	current_document = ""
	_tabs.hide()
	_prev.hide()
	_next.hide()
	_index.hide()
	_read.visible = not _journal_ids.is_empty()
	_preview.show()
	_update_ribbon()
	if _journal_ids.is_empty():
		_caption.text = "Оглавление"
		_preview.text = "Здесь появятся найденные документы. Их можно будет перечитать в любом акте."
		return
	i = clampi(i, 0, _journal_ids.size() - 1)
	_select_row(i)
	var doc := ArchiveDB.get_document(_journal_ids[i])
	var act := int(doc.get("act", 0)) - 1
	_caption.text = "Карточка %02d" % (i + 1)
	if act >= 0 and act < GameState.ACTS.size():
		_caption.text += "     ·     " + str(GameState.ACTS[act].title)
	var title := _loc(doc.get("title", {}), "")
	var out := "[font_size=32][b]%s[/b][/font_size]\n\n" % title
	out += _scene_note(doc)
	if _verified(doc):
		out += _source_heading(doc) + str(doc.archive_id)
	else:
		out += "Игровой реквизит"
	_preview.text = out + "\n\n" + _summary(doc)
	_preview.scroll_to_line(0)


func _read_selected() -> void:
	var id := _selected_id()
	if not id.is_empty():
		open_document(id)


func _turn(step: int) -> void:
	var i := _journal_ids.find(current_document)
	if i >= 0 and i + step >= 0 and i + step < _journal_ids.size():
		open_document(_journal_ids[i + step])


func close() -> void:
	if not is_open:
		return
	_leave_photo()
	is_open = false
	_root.visible = false
	set_process_input(false)
	set_process_unhandled_input(false)
	Perception.pop_suppression()
	get_tree().paused = false
	if recapture_mouse and not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _show() -> void:
	if not is_open:
		is_open = true
		set_process_input(true)
		set_process_unhandled_input(true)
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
	var catalogue := ""
	var transcript := ""
	for source in doc.get("sources", []):
		var url := str(source.get("url", "")).strip_edges()
		if not url.begins_with("https://"):
			continue
		if source.get("kind") == "catalogue" and str(source.get("title", "")).contains(ref):
			catalogue = url
		if source.get("kind") == "transcript":
			transcript = url
	return not catalogue.is_empty() and (not excerpt or (not transcript.is_empty() and transcript != catalogue))


static func _stamp(doc: Dictionary) -> String:
	var stamp := str(doc.get("date", ""))
	var parts := stamp.split("-")
	if parts.size() == 3:
		stamp = "%s.%s.%s" % [parts[2], parts[1], parts[0]]
	var label := _loc(doc.get("date_label", {}), "")
	if not label.is_empty():
		stamp = "%s   %s" % [label, stamp]
	if doc.has("place"):
		stamp = "%s   ·   %s" % [doc.place, stamp]
	return stamp


static func _scene_note(doc: Dictionary) -> String:
	var note := _loc(doc.get("scene_note", {}), "")
	return "" if note.is_empty() else note + "\n\n"


static func _source_heading(doc: Dictionary) -> String:
	var kind := "Фрагмент документа для сравнения" if doc.get("excerpt", false) else "Подлинный документ"
	var out := "[b]%s[/b]\n" % kind
	var title := _loc(doc.get("source_title", {}), "")
	if not title.is_empty():
		out += title + "\n"
	if doc.has("date"):
		out += "[color=#595959]%s[/color]\n" % _stamp(doc)
	return out


static func render_document(doc: Dictionary) -> String:
	var out := "[font_size=26][b]%s[/b][/font_size]\n" % _loc(doc.get("title", {}), "")
	var de_title: String = doc.get("title", {}).get("de", "")
	if de_title != "":
		out += "[i]%s[/i]\n" % de_title
	out += _scene_note(doc)
	if not _verified(doc):
		if doc.get("type") == "reference":
			return out + "[b]Архивная справка[/b]\n\n" + _summary(doc)
		out += "[b]Игровой реквизит[/b]\n\n%s\n\n" % _summary(doc)
		out += "[color=#595959]Во вкладке «Архивная справка» собраны материалы по теме.[/color]\n"
		return out
	out += _source_heading(doc)
	if doc.get("excerpt", false):
		out += "\n[font_size=23]%s[/font_size]\n" % str(doc.text[doc.original_language])
		out += "[color=#595959]%s\n" % doc.archive_id
		out += "[…] означает пропуск. Ссылка на полный текст в «Архивной справке».[/color]"
		return out
	out += "%s\n\n" % doc.archive_id
	var text: Dictionary = doc.get("text", {})
	if text.get("de", "") != "":
		out += "[b]Original:[/b]\n%s\n\n" % text.de
	if text.get("ru", "") != "":
		var heading := "Текст на русском" if doc.get("original_language") == "ru" else "Перевод"
		out += "[b]%s[/b]\n%s\n" % [heading, text.ru]
	return out


static func render_archive_note(doc: Dictionary) -> String:
	var out := "[font_size=22][b]Архивная справка[/b][/font_size]\n\n"
	# Present the scene's sources before the separate, comparable artefact.
	for id in doc.get("related", []):
		var context := ArchiveDB.get_document(id)
		if context.get("scene_context", false):
			out += "[b]%s[/b]\n%s\n\n" % [_loc(context.title, id), _summary(context)]
			out += _render_sources(context.sources) + "\n"
	if _verified(doc):
		out += _source_heading(doc) + "\n"
	out += "%s\n\n" % _summary(doc)
	out += "[i]Ссылки открываются в браузере.[/i]\n\n"
	var heading := "Публикация документа" if _verified(doc) else "Источники по теме"
	out += "[b]%s[/b]\n" % heading + _render_sources(doc.get("sources", []))
	for ref_id in doc.get("related", []):
		var ref := ArchiveDB.get_document(ref_id)
		if ref.is_empty() or ref.get("scene_context", false):
			continue
		out += "\n[b]%s[/b]\n%s\n" % [_loc(ref.get("title", {}), ref_id), _summary(ref)]
		if _verified(ref):
			var kind := "Фрагмент документа" if ref.get("excerpt", false) else "Текст документа"
			var passage := str(ref.text.get("ru", ""))
			if passage.is_empty():
				passage = str(ref.text.get("de", ""))
			out += "\n[b]%s[/b]\n%s\n%s\n" % [kind, _stamp(ref), passage]
			out += "[color=#595959]%s[/color]\n\n" % str(ref.archive_id)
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
		var value := str(field.get(lang, "")).strip_edges()
		return str(field.get("ru", fallback)) if value.is_empty() else value
	return str(field) if field != null else fallback


# --- layout --------------------------------------------------------------------

func _patch(at: Vector2, dimensions: Vector2, colour: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = at
	rect.size = dimensions
	rect.color = colour
	_spread.add_child(rect)
	return rect


func _build_spread() -> void:
	_spread = Control.new()
	_root.add_child(_spread)
	_spread.set_anchors_preset(Control.PRESET_CENTER)
	_spread.offset_left = -830
	_spread.offset_right = 830
	_spread.offset_top = -462
	_spread.offset_bottom = 462
	# Cover, cut edges, facing leaves and a sewn binding. No moving paper
	# or full-screen white transitions while the player turns the leaves.
	_patch(Vector2(-14, -10), Vector2(1688, 952), Color("302f2b"))
	_patch(Vector2(-5, 6), Vector2(1670, 924), PAPER.darkened(0.35))
	_patch(Vector2(-2, 3), Vector2(1664, 924), PAPER.darkened(0.17))
	_patch(Vector2.ZERO, Vector2(734, 924), PAPER.darkened(0.035))
	_patch(Vector2(734, 0), Vector2(926, 924), PAPER)
	for i in 6:
		var w := 36.0 - i * 5.0
		_patch(Vector2(734 - w, 0), Vector2(w * 2, 924), Color(0, 0, 0, 0.04))
	_patch(Vector2(733, 0), Vector2(2, 924), INK_FAINT)
	for i in 7:
		var y := 72.0 + i * 130.0
		_patch(Vector2(723, y), Vector2(22, 4), INK_FAINT)
		_patch(Vector2(724, y), Vector2(20, 2), PAPER.darkened(0.18))
	_ribbon = _patch(Vector2(1558, -8), Vector2(38, 65), MARK)
	_ribbon.hide()


func _column(at: Vector2, width: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.position = at
	box.size = Vector2(width, 836)
	box.add_theme_constant_override("separation", 16)
	_spread.add_child(box)
	return box


func _label(parent: Control, title: String, height: int, colour: Color = INK) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("line_spacing", 9)
	parent.add_child(label)
	return label


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = INK_FAINT
	parent.add_child(line)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_build_spread()
	_build_index()
	var box := _column(Vector2(789, 44), 822)
	_document_page = box
	_build_photo_page()
	_tape = ArchiveTape.new()
	_spread.add_child(_tape)
	_tape.build(self)
	_caption = _label(box, "", 25)
	_rule(box)
	_preview = _make_text("Карточка")
	box.add_child(_preview)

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
	_tabs.tab_changed.connect(_tab_changed)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	box.add_child(actions)
	_pin = _button(actions, "Заложить лист", _toggle_bookmark)
	_read = _button(actions, "Открыть документ", _read_selected)
	_label(actions, "Прокрутка    PgUp / PgDn    ·    LB / RB", 18, INK_FAINT)
	_rule(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	_prev = _button(row, "Предыдущий лист", _turn.bind(-1))
	_index = _button(row, "Все находки", _show_index)
	_next = _button(row, "Следующий лист", _turn.bind(1))
	_close_button = _button(row, "Закрыть", close)


func _build_index() -> void:
	var left := _column(Vector2(50, 44), 632)
	_label(left, "Архив свидетеля", 39)
	_rule(left)
	_total = _label(left, "", 25, MARK)
	_by_act = _label(left, "", 20)
	_rule(left)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 32)
	left.add_child(line)
	_label(line, "Оглавление", 24)
	_order = _button(line, "По дате источника", _order_changed)
	_journal = ItemList.new()
	_journal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal.add_theme_color_override("font_color", INK)
	_journal.add_theme_color_override("font_selected_color", PAPER)
	_journal.add_theme_color_override("font_hovered_color", INK)
	_journal.add_theme_color_override("font_hovered_selected_color", PAPER)
	_journal.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = MARK
	for key in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		_journal.add_theme_stylebox_override(key, highlight)
	var hover := StyleBoxFlat.new()
	hover.bg_color = PAPER.darkened(0.12)
	_journal.add_theme_stylebox_override("hovered", hover)
	_journal.add_theme_font_size_override("font_size", 20)
	_journal.add_theme_constant_override("v_separation", 30)
	_journal.add_theme_constant_override("item_margin", 9)
	_journal.add_theme_constant_override("outline_size", 0)
	_journal.item_activated.connect(func(i: int) -> void: open_document(_journal_ids[i]))
	_journal.item_clicked.connect(func(i: int, _p: Vector2, b: int) -> void:
		if b == MOUSE_BUTTON_LEFT:
			open_document(_journal_ids[i]))
	_journal.item_selected.connect(func(i: int) -> void:
		if i >= 0 and i < _journal_ids.size() and _journal_ids[i] != current_document:
			_preview_leaf(i))
	left.add_child(_journal)
	_rule(left)
	var family := HBoxContainer.new()
	left.add_child(family)
	_photo_button = _button(family, "Семейный альбом", _toggle_photo)
	_tape_button = _button(family, "Голос на память   ·   T / RS", _toggle_tape)
	family.hide()
	_label(left, "Закладка запоминает лист и открытую вкладку.", 19, INK_FAINT)
	var row := HBoxContainer.new()
	left.add_child(row)
	_jump = _button(row, "К закладке", _jump_to_bookmark)
	_before = _button(row, "До войны  ·  Коля", _before_war)
	_road_button = _button(row, "Источники II–III", _road_notes)
	_epilogue_button = _button(row, "Эпилог", _road_notes.bind(true))
	_road_page = _column(Vector2(789, 44), 822)
	_road_page.hide()
	_road_label = _label(_road_page, "", 25, MARK)
	_rule(_road_page)
	_road_copy = _make_text("Источники")
	_road_page.add_child(_road_copy)
	_rule(_road_page)
	_label(_road_page, "Листать    PgUp / PgDn    ·    LB / RB       Ссылки открываются в браузере.", 19, INK_FAINT)
	var controls := HBoxContainer.new()
	_road_page.add_child(controls)
	_button(controls, "Назад", _road_step.bind(-1))
	_road_link = _button(controls, "Открыть источник", _road_online)
	_button(controls, "Далее", _road_step.bind(1))
	_chapter_switch = _button(controls, "Акт III", _other_chapter)
	_button(controls, "К альбому", _return_from_photo)


func _other_chapter() -> void:
	_epilogue_notes = false
	_post_notes = not _post_notes
	_show_chapter()


func _road_notes(home := false) -> void:
	if _road_page.visible and home == _epilogue_notes:
		_return_from_photo()
		return
	_leave_photo()
	_document_page.hide()
	_ribbon.hide()
	_road_page.show()
	_epilogue_notes = home
	_post_notes = false
	for level in get_tree().get_nodes_in_group("levels"):
		if is_instance_valid(level) and level.is_ancestor_of(self) and level.has_node("Connection"):
			_post_notes = true
			break
	_show_chapter()
	_road_page.get_child(-1).get_child(2).grab_focus()


func _show_chapter() -> void:
	if _epilogue_notes:
		var sign := ArchiveDB.get_document("epilogue_sign")
		_road_ids = [sign.id] + sign.related
	elif _post_notes:
		var bundle := ArchiveDB.get_document("act3_pass_bundle")
		_road_ids = [bundle.id] + bundle.related
	else:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/road_october.json"))
		_road_ids = d.notes
	_chapter_switch.text = "Акт II" if _post_notes else "Акт III"
	_road_number = 0
	_road_step(0)


func _road_step(step: int) -> void:
	_road_number = wrapi(_road_number + step, 0, _road_ids.size())
	var ref := ArchiveDB.get_document(_road_ids[_road_number])
	var chapter := "Акт III. Связной" if _post_notes else "Акт II. Дорога"
	if _epilogue_notes:
		chapter = "Эпилог. За мостом"
	_road_label.text = "%s      /      Брянщина      /      %02d   из   %02d" % [chapter, _road_number+1, _road_ids.size()]
	_road_copy.text = "[font_size=32][b]%s[/b][/font_size]\n\n%s\n\n[b]Публикации[/b]\n%s" % [
			_loc(ref.title, ""), _summary(ref), _render_sources(ref.sources)]
	_road_copy.scroll_to_line(0)


func _road_online() -> void:
	var doc := ArchiveDB.get_document(_road_ids[_road_number])
	_open_link(doc.sources[-1].url if doc.id == "ref_dolgiy" else doc.sources[0].url)


func _before_war() -> void:
	if not is_open or not _root.visible:
		return
	var replay := preload("res://src/ui/before_war.gd").new()
	var resume := _tape.visible and _tape.playing and not _tape.paused
	if resume:
		_tape.toggle_play()
	_root.hide()
	set_process_input(false)
	set_process_unhandled_input(false)
	replay.closed.connect(func() -> void:
		_root.show()
		set_process_input(true)
		set_process_unhandled_input(true)
		if resume:
			_tape.toggle_play()
		_before.grab_focus())
	replay.open_on(self, 0, true)


## Keep the document live underneath. Returning preserves its tab, scroll
## position, bookmark and chronological index without adding a source.
func _toggle_tape() -> void:
	if not is_open or not _tape_button.visible:
		return
	if _tape.visible:
		_return_from_photo()
		return
	_leave_photo()
	_document_page.hide()
	_ribbon.hide()
	_tape.listen(GameState.family_tape())


func _toggle_photo() -> void:
	if not is_open or not _photo_button.visible:
		return
	if _photo_page.visible:
		_return_from_photo()
		return
	_open_photo(GameState.has_first_print())


func _open_photo(first: bool, reverse := false) -> void:
	_road_page.hide()
	if _tape.visible:
		_tape.leave()
	_display_print(first, reverse)
	_document_page.hide()
	_ribbon.hide()
	_photo_page.show()
	_photo_back.grab_focus()


func _switch_photo() -> void:
	if _photo_switch.is_visible_in_tree():
		if _photo_flip.has_focus():
			_photo_switch.grab_focus()
		_display_print(not _showing_first)


func _flip_photo() -> void:
	if _photo_flip.is_visible_in_tree():
		_display_print(true, not _showing_back)


func _print_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_print.accept_event()
		_flip_photo()


func _display_print(first: bool, reverse := false) -> void:
	_showing_first = first
	var note := GameState.first_inscription() if first else -1
	_showing_back = reverse and note >= 0
	_photo_flip.visible = note >= 0
	_photo_flip.text = "К снимку · R / Y" if _showing_back else "Оборот · R / Y"
	_print.mouse_filter = Control.MOUSE_FILTER_STOP if note >= 0 else Control.MOUSE_FILTER_IGNORE
	_print.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if note >= 0 else Control.CURSOR_ARROW
	var pair := GameState.has_first_print() and GameState.has_reunion_photo()
	_photo_switch.visible = pair
	_photo_keys.visible = pair
	var number := "2 / 2" if first else "1 / 2"
	var title := "Первый снимок" if first else "Под яблоней"
	if _showing_back:
		title = "Обратная сторона"
	_photo_title.text = (number if pair else "Семейный альбом") + "     ·     " + title
	_photo_switch.text = "Под яблоней" if first else "Первый снимок"
	if _showing_back:
		# The transparent graphite strokes sit on the ivory mount.
		_print.texture = KeepsakeInk.texture(note)
		_photo_caption.text = KeepsakeInk.TEXT[note]
	elif first:
		var exposure := GameState.first_print()
		exposure.generate_mipmaps()
		_print.texture = ImageTexture.create_from_image(exposure)
		_photo_caption.text = "Внук Лиды впервые сам выбрал, что попадёт в кадр.\nНа ветку он поставил синицу Павла Ивановича."
	else:
		var source := MEADOW if GameState.reunion_in_meadow() else REUNION
		_print.texture = load(source) as Texture2D
		_photo_caption.text = "Николай с другом на месте старого лагеря.\nКогда-то они посадили здесь яблочные семечки."


func _leave_photo() -> void:
	if _road_page.visible:
		_road_page.hide()
	elif _tape.visible:
		_tape.leave()
	elif not _photo_page.visible:
		return
	_photo_page.hide()
	_showing_back = false
	_print.texture = null
	_document_page.show()
	_update_ribbon()


func _return_from_photo() -> void:
	if _road_page.visible:
		_leave_photo()
		(_epilogue_button if _epilogue_notes else _road_button).grab_focus()
		return
	var from_tape := _tape.visible
	_leave_photo()
	if _tabs.visible:
		_tabs.get_tab_bar().grab_focus()
	elif _journal_ids.is_empty():
		(_tape_button if from_tape else _photo_button).grab_focus()
	else:
		_journal.grab_focus()


func _build_photo_page() -> void:
	var page := _column(Vector2(789, 44), 822)
	_photo_page = page
	page.hide()
	var heading := HBoxContainer.new()
	page.add_child(heading)
	_photo_title = _label(heading, "", 25, MARK)
	_photo_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_keys = _label(heading, "Листать    PgUp / PgDn    ·    LB / RB", 18, INK_FAINT)
	_rule(page)
	var mount := PanelContainer.new()
	var border := StyleBoxFlat.new()
	border.bg_color = Color("fffaf0")
	border.set_content_margin_all(15)
	border.shadow_color = Color(0.13, 0.09, 0.05, 0.28)
	border.shadow_size = 6
	border.shadow_offset = Vector2(2, 4)
	mount.add_theme_stylebox_override("panel", border)
	mount.custom_minimum_size = Vector2(822, 558)
	page.add_child(mount)
	_print = TextureRect.new()
	_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_print.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_print.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print.gui_input.connect(_print_input)
	mount.add_child(_print)
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := Polygon2D.new()
			corner.position = Vector2(396 + 412*x, 264 + 280*y)
			corner.polygon = PackedVector2Array([Vector2.ZERO, Vector2(-48*x, 0), Vector2(0, -48*y)])
			corner.color = Color("514939")
			_print.add_child(corner)
	_photo_caption = _label(page, "", 23)
	_photo_caption.add_theme_constant_override("line_spacing", 4)
	_photo_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_photo_caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rule(page)
	var actions := HBoxContainer.new()
	page.add_child(actions)
	_photo_switch = _button(actions, "", _switch_photo)
	_photo_flip = _button(actions, "", _flip_photo)
	_photo_flip.hide()
	_photo_back = _button(actions, "Вернуться к записям", _return_from_photo)
	_button(actions, "Закрыть архив", close)


func _button(row: HBoxContainer, title: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.add_theme_font_size_override("font_size", 19)
	btn.custom_minimum_size = Vector2(0, 46)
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
		c.add_theme_font_size_override("font_size", 20)
		var bar := (c as TabContainer).get_tab_bar()
		bar.add_theme_font_size_override("font_size", 20)
		c.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		c.add_theme_stylebox_override("tab_selected", frame.call(PAPER.darkened(0.12)))
		c.add_theme_stylebox_override("tab_unselected", frame.call(PAPER))
		c.add_theme_stylebox_override("tab_hovered", frame.call(PAPER.darkened(0.06)))
		c.add_theme_color_override("font_selected_color", INK)
		c.add_theme_color_override("font_unselected_color", INK_FAINT)
		c.add_theme_color_override("font_hovered_color", INK)
	elif c is Button:
		c.add_theme_stylebox_override("normal", frame.call(PAPER))
		c.add_theme_stylebox_override("disabled", frame.call(PAPER.darkened(0.04)))
		c.add_theme_color_override("font_disabled_color", INK_FAINT)
		c.add_theme_stylebox_override("hover", frame.call(PAPER.darkened(0.06)))
		c.add_theme_stylebox_override("pressed", frame.call(PAPER.darkened(0.12)))
		c.add_theme_color_override("font_focus_color", INK)
		c.add_theme_color_override("font_color", INK)
		c.add_theme_color_override("font_hover_color", INK)
		c.add_theme_color_override("font_pressed_color", INK)


func _open_link(meta: Variant) -> void:
	var url := str(meta).strip_edges()
	if url.begins_with("https://") or url.begins_with("http://"):
		OS.shell_open(url)


func _make_text(title: String) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.name = title
	for key in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		t.add_theme_font_size_override(key, 21)
	t.add_theme_constant_override("line_separation", 6)
	t.bbcode_enabled = true
	t.selection_enabled = true
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.add_theme_color_override("default_color", INK)
	t.meta_clicked.connect(_open_link)
	return t
