class_name Content
extends RefCounted
## «Содержание» (plan 6c): which tagged scenes soften, and whether the
## Act I opening can be skipped. The list is data. Default mode changes nothing.

const PATH := "res://assets/data/story/content_scenes.json"

static var _rows: Array = []
static var _loaded := false


static func rows() -> Array:
	if not _loaded:
		_loaded = true
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_rows = parsed if typeof(parsed) == TYPE_ARRAY else []
	return _rows


static func ids() -> Array[String]:
	var out: Array[String] = []
	for row in rows():
		if typeof(row) == TYPE_DICTIONARY:
			out.append(str(row.get("id", "")))
	return out


static func tagged(id: String) -> bool:
	return ids().has(id)


static func softens(id: String) -> bool:
	return GameState.content_mode() == "soften" and tagged(id)


static func skips_intro() -> bool:
	return GameState.content_mode() == "skip"


## Face to face after a capture. Softened: straight into the black.
static func seize_hold() -> float:
	return 0.0 if softens("capture") else LevelBase.SEIZE_HOLD
