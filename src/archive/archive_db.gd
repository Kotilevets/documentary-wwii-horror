extends Node
## Loads in-game document texts from res://assets/data/archive/*.json
## (CLAUDE.md, section 4). Logic lives here; texts live only in JSON.
## Format: see assets/data/archive/README.md.

const ARCHIVE_DIR := "res://assets/data/archive"

var _documents: Dictionary = {}  # id -> Dictionary


func _ready() -> void:
	_load_all()


func get_document(id: String) -> Dictionary:
	return _documents.get(id, {})


func has_document(id: String) -> bool:
	return _documents.has(id)


func _load_all() -> void:
	var dir := DirAccess.open(ARCHIVE_DIR)
	if dir == null:
		push_warning("ArchiveDB: folder not found: %s" % ARCHIVE_DIR)
		return
	for file_name in dir.get_files():
		if file_name.get_extension() == "json":
			_load_file(ARCHIVE_DIR.path_join(file_name))


func _load_file(path: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_ARRAY:
		push_error("ArchiveDB: %s must contain a JSON array" % path)
		return
	for entry in data:
		if typeof(entry) != TYPE_DICTIONARY or not entry.has("id"):
			push_error("ArchiveDB: entry without id in %s" % path)
			continue
		if entry.get("sources", []).is_empty():
			push_warning("ArchiveDB: %s has no sources [НЕ ПОДТВЕРЖДЕНО]" % entry.id)
		var verdict := check_entry(entry)
		if verdict == "error":
			push_error("ArchiveDB: %s photo is not allowed yet" % entry.id)
			continue
		if verdict == "warn":
			push_warning("ArchiveDB: %s photo has no license or source [НЕ ПОДТВЕРЖДЕНО]" % entry.id)
		_documents[entry.id] = entry


func photo_of(id: String) -> Dictionary:
	var photo: Variant = get_document(id).get("photo", {})
	return photo if typeof(photo) == TYPE_DICTIONARY else {}


## "ok", "warn" (a photo that would be shown has no license or source), or
## "error" (real names without the author's approval, or a ready file missing).
static func check_entry(entry: Dictionary) -> String:
	var photo: Variant = entry.get("photo", {})
	if typeof(photo) != TYPE_DICTIONARY or (photo as Dictionary).is_empty():
		return "ok"
	var p: Dictionary = photo
	if bool(p.get("names_real_people", false)) and not bool(p.get("author_approved", false)):
		return "error"
	var status := str(p.get("status", "pending"))
	if status == "ready" or status == "local_only":
		if str(p.get("license", "")) == "" or str(p.get("source_url", "")) == "":
			return "warn"
		if status == "ready" and not FileAccess.file_exists(str(p.get("file", ""))):
			return "error"
	return "ok"


## A photograph for the screen: grey, so it stays inside the color rule.
## The file on disk is not rewritten.
static func grayscale(image: Image) -> Image:
	var copy := image.duplicate()
	copy.convert(Image.FORMAT_L8)
	return copy
