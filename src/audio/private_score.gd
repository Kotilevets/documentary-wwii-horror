class_name PrivateScore
extends RefCounted
## Only the game-owned profile copies are used after import. A slot never
## derives its destination from a supplied path, ID3 tag or configuration.
const NAMES := {
	"menu": "1. Главная тема (Напев  Колыбельная).mp3",
	"dream": "Сон между актами искажённая память.mp3",
	"dugout": "Землянка у костра Акт III (вариант с гармонью).mp3",
}
const SLOTS := ["main", "alt"]
const ROOT := "user://soundtrack"
const LIMIT := 64 * 1024 * 1024


static func alt_name(cue: String) -> String:
	return str(NAMES[cue]).get_basename() + ("1.mp3" if cue == "dream" else " 1.mp3")


static func _normal(name: String) -> String:
	return " ".join(name.to_lower().split(" ", false))


static func identify(path: String) -> Array:
	var name := _normal(path.get_file())
	for cue: String in NAMES:
		if name == _normal(NAMES[cue]):
			return [cue, "main"]
		if name == _normal(alt_name(cue)):
			return [cue, "alt"]
	return []


static func _location(cue: String, slot: String) -> String:
	return ROOT.path_join(cue + "-" + slot + ".mp3")


static func _existing(path: String) -> String:
	# A power loss between the two renames leaves a complete backup.
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		return path + ".bak"
	return path


static func available(cue: String, slot: String) -> bool:
	return NAMES.has(cue) and slot in SLOTS and FileAccess.file_exists(_existing(_location(cue, slot)))


static func selected(cue: String) -> String:
	if not NAMES.has(cue):
		return ""
	if available(cue, "alt") and FileAccess.file_exists(ROOT.path_join(cue + ".alt")):
		return "alt"
	for slot: String in SLOTS:
		if available(cue, slot):
			return slot
	return ""


static func choose(cue: String, slot: String) -> bool:
	if not available(cue, slot):
		return false
	var marker := ROOT.path_join(cue + ".alt")
	if slot == "main":
		return not FileAccess.file_exists(marker) or DirAccess.remove_absolute(marker) == OK
	var handle := FileAccess.open(marker, FileAccess.WRITE)
	if handle == null:
		return false
	handle.close()
	return true


static func _read(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	var size := file.get_length()
	if size < 4 or size > LIMIT:
		return PackedByteArray()
	var data := file.get_buffer(size)
	file.close()
	if data.size() != size:
		return PackedByteArray()
	# Reject unrelated files before asking the MP3 decoder to inspect them.
	if not ((data[0] == 0x49 and data[1] == 0x44 and data[2] == 0x33)
			or (data[0] == 0xff and (data[1] & 0xe0) == 0xe0)):
		return PackedByteArray()
	return data


static func _decode(data: PackedByteArray) -> AudioStreamMP3:
	if data.is_empty():
		return null
	var stream := AudioStreamMP3.load_from_buffer(data)
	if stream == null or not is_finite(stream.get_length()) or stream.get_length() <= 0.0:
		return null
	stream.loop = false
	return stream


static func load_track(cue: String) -> AudioStreamMP3:
	var slot := selected(cue)
	if slot.is_empty():
		return null
	return _decode(_read(_existing(_location(cue, slot))))


static func import_file(source: String, cue: String, slot: String) -> bool:
	if not NAMES.has(cue) or slot not in SLOTS or source.get_extension().to_lower() != "mp3":
		return false
	# Accept local OS picker/drop paths only. No URLs or network shares.
	source = source.replace("\\", "/")
	if not source.is_absolute_path() or source.begins_with("//") or source.contains("://"):
		return false
	if source.simplify_path().to_lower().begins_with(ProjectSettings.globalize_path(ROOT).to_lower() + "/"):
		return false
	var data := _read(source)
	if _decode(data) == null:
		return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT)) != OK:
		return false
	var path := _location(cue, slot)
	var tmp := path + ".tmp"
	var old := path + ".bak"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(data)
	file.close()
	if FileAccess.get_file_as_bytes(tmp) != data:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, old) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(old):
			DirAccess.rename_absolute(old, path)
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	return true


static func _owned_paths() -> Array[String]:
	var files: Array[String] = []
	for cue: String in NAMES:
		files.append(ROOT.path_join(cue + ".alt"))
		for slot: String in SLOTS:
			var path := _location(cue, slot)
			files.append_array([path, path + ".bak", path + ".tmp"])
	return files


static func has_copies() -> bool:
	# A power loss can leave just the staging file. Keep removal available.
	for path in _owned_paths():
		if FileAccess.file_exists(path):
			return true
	return false


static func clear_copies() -> bool:
	# Never enumerate or recursively remove the profile directory.
	var ok := true
	for path in _owned_paths():
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			ok = false
	return ok
