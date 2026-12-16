extends RefCounted
## Run in the virtual display check with an open, fully collected album.
## The host may be reading either tab. Leave that leaf and its tab open.

static func check(reader: ArchiveUI, verify: Callable) -> void:
	var book := reader._spread.get_global_rect()
	var leaf := reader.current_document
	var tab := reader._tabs.current_tab
	var before := GameState.archive.duplicate()
	var pinned := ArchiveUI._bookmark
	var order := reader._by_date
	verify.call(reader._root.get_global_rect().encloses(book)
			and book.get_center().is_equal_approx(reader._root.get_global_rect().get_center()),
			"the album is centred and fits in the logical viewport")
	verify.call(reader._journal.is_visible_in_tree() and reader._tabs.is_visible_in_tree()
			and not reader._journal.get_global_rect().intersects(reader._tabs.get_global_rect()),
			"index and document occupy separate leaves")
	verify.call(reader._total.text.contains("3 из 3") and reader._by_act.text.contains("2 из 2")
			and reader._by_act.text.contains("1 из 1"), "counts cover collected objects, not source references")
	reader._index.pressed.emit()
	verify.call(reader._preview.visible and reader._selected_id() == leaf and reader._journal.has_focus(),
			"index retains the current leaf and gives focus to the list")
	reader._read.pressed.emit()
	verify.call(reader.current_document == leaf and not reader._preview.visible, "the current card opens in place")
	if ArchiveUI._bookmark == leaf:
		reader._pin.pressed.emit()
	reader._pin.pressed.emit()
	verify.call(reader._ribbon.visible and ArchiveUI._bookmark == leaf, "a bookmark points to the object id")
	reader._tabs.current_tab = 1
	if not reader._by_date:
		reader._order.pressed.emit()
	verify.call(reader.current_document == leaf and reader._ribbon.visible and reader._tabs.current_tab == 1
			and reader._journal_ids == ["act1_registration_notice", "act1_kommandantur_order", "act2_arbeitsamt_summons"],
			"chronology keeps the active source open and the undated prop last")
	var other := "act1_kommandantur_order" if leaf != "act1_kommandantur_order" else "act2_arbeitsamt_summons"
	reader.open_document(other)
	verify.call(not reader._ribbon.visible and not reader._jump.disabled, "a different leaf can return to the bookmark")
	reader._jump.pressed.emit()
	verify.call(reader.current_document == leaf and reader._ribbon.visible, "the ribbon returns to the right leaf")
	reader._pin.pressed.emit()
	verify.call(ArchiveUI._bookmark.is_empty() and not reader._ribbon.visible and reader._jump.disabled,
			"removing the mark disables its shortcut")
	reader._order.pressed.emit()
	verify.call(reader._journal_ids == before and GameState.archive == before and reader.get_tree().paused,
			"sorting preserves the pause and the original order of discovery")
	if reader._by_date != order:
		reader._order.pressed.emit()
	ArchiveUI._bookmark = pinned
	reader.open_document(leaf)
	reader._tabs.current_tab = tab
