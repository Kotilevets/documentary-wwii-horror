extends RefCounted
## Run in the virtual display check with an open, fully collected album.
## The host may be reading either tab. Leave that leaf and its tab open.

static func check(reader: ArchiveUI, verify: Callable) -> void:
	var book := reader._spread.get_global_rect()
	var leaf := reader.current_document
	var tab := reader._tabs.current_tab
	var before := GameState.archive.duplicate()
	var pinned := GameState.archive_bookmark
	var pinned_tab := GameState.archive_tab
	var order := GameState.archive_by_date
	verify.call(reader._root.get_global_rect().encloses(book)
			and book.get_center().is_equal_approx(reader._root.get_global_rect().get_center()),
			"the album is centred and fits in the logical viewport")
	verify.call(reader._journal.is_visible_in_tree() and reader._tabs.is_visible_in_tree()
			and not reader._journal.get_global_rect().intersects(reader._tabs.get_global_rect()),
			"index and document occupy separate leaves")
	verify.call(reader._total.text.contains("3 из 3") and reader._by_act.text.contains("2 из 2")
			and reader._by_act.text.contains("1 из 1"), "counts cover collected objects, not source references")
	verify.call(reader._total.text.contains("за все прохождения") and reader._total.size.x <= 632,
			"the collection count explains persistence and fits the index")
	reader._index.pressed.emit()
	verify.call(reader._preview.visible and reader._selected_id() == leaf and reader._journal.has_focus(),
			"index retains the current leaf and gives focus to the list")
	reader._read.pressed.emit()
	verify.call(reader.current_document == leaf and not reader._preview.visible, "the current card opens in place")
	if pinned == leaf:
		reader._pin.pressed.emit()
	reader._tabs.current_tab = 0
	reader._pin.pressed.emit()
	verify.call(reader._ribbon.visible and GameState.archive_bookmark == leaf and GameState.archive_tab == 0,
			"a bookmark points to the object id and the open tab")
	reader._tabs.current_tab = 1
	if not GameState.archive_by_date:
		reader._order.pressed.emit()
	verify.call(reader.current_document == leaf and reader._ribbon.visible and reader._tabs.current_tab == 1
			and GameState.archive_by_date and GameState.archive_tab == 1 and GameState.archive == before
			and reader._journal_ids == ["act1_registration_notice", "act1_kommandantur_order", "act2_arbeitsamt_summons"],
			"chronology keeps the active source open and the undated prop last")
	verify.call(reader._journal.get_item_text(0).contains("1941") and reader._journal.get_item_text(1).contains("1942")
			and reader._journal.get_item_text(2).contains("без даты"),
			"source chronology labels only the dated documents")
	var other := "act1_kommandantur_order" if leaf != "act1_kommandantur_order" else "act2_arbeitsamt_summons"
	reader.open_document(other)
	verify.call(not reader._ribbon.visible and not reader._jump.disabled and reader._tabs.current_tab == 0,
			"a different leaf opens on its own document")
	reader._tabs.current_tab = 1
	reader._tabs.current_tab = 0
	verify.call(GameState.archive_tab == 1, "reading another source leaves the bookmark alone")
	reader.close()
	reader.open_journal()
	verify.call(reader._selected_id() == leaf and reader._preview.visible and not reader._jump.disabled
			and GameState.archive_by_date, "reopening the index selects the marked card")
	reader._jump.pressed.emit()
	verify.call(reader.current_document == leaf and reader._ribbon.visible and reader._tabs.current_tab == 1,
			"the ribbon returns to the source tab on the right leaf")
	reader.open_document("ref_chgk")
	reader._pin.pressed.emit()
	verify.call(not reader._pin.visible and GameState.archive_bookmark == leaf,
			"an uncollected reference cannot replace a bookmark")
	# Simulate a scan that was available when the bookmark was saved.
	GameState.archive_tab = 2
	reader._jump.pressed.emit()
	verify.call(reader.current_document == leaf and reader._tabs.current_tab == 0 and GameState.archive_tab == 2,
			"a missing scan falls back to the document without rewriting the mark")
	reader._pin.pressed.emit()
	verify.call(GameState.archive_bookmark.is_empty() and GameState.archive_tab == 0
			and not reader._ribbon.visible and reader._jump.disabled and GameState.archive_by_date,
			"removing the mark clears its tab but keeps the ordering preference")
	reader._order.pressed.emit()
	verify.call(reader._journal_ids == before and GameState.archive == before and reader.get_tree().paused,
			"sorting preserves the pause and the original order of discovery")
	for i in before.size():
		var title := reader._journal.get_item_text(i)
		verify.call(not title.contains("194") and not title.contains("без даты") and not title.contains("№ 18"),
				"an in-world find does not inherit an archive source date or number")
	reader.close()
	reader.open_journal()
	verify.call(reader._jump.disabled and reader._selected_id() == leaf and not GameState.archive_by_date,
			"without a bookmark the index still opens at the current leaf in discovery order")
	GameState.save_archive_view(pinned, order, pinned_tab)
	reader.open_document(leaf)
	reader._tabs.current_tab = tab
