class_name Story
extends RefCounted
## Choice flags and the one rule that picks a line (plan item 3a).
## A condition is only AND, equality, and min/max. A pending author slot
## never replaces a line that is already in the game.

const FLAGS_PATH := "res://assets/data/story/flags.json"

static var _catalog: Dictionary = {}
static var _loaded := false


static func catalog() -> Dictionary:
	if not _loaded:
		_loaded = true
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(FLAGS_PATH))
		_catalog = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	return _catalog


static func has_flag(id: String) -> bool:
	return catalog().has(id)


static func default_of(id: String) -> Variant:
	var spec: Dictionary = catalog().get(id, {})
	return spec.get("default", null)


## Declared flags, defaults first, then whatever was saved.
static func merged(stored: Dictionary) -> Dictionary:
	var out := {}
	for id in catalog():
		out[id] = default_of(id)
	for id in stored:
		if catalog().has(id):
			out[id] = stored[id]
	return out


## True when every key in `when` holds. An empty condition holds.
static func matches(when: Dictionary, flags: Dictionary) -> bool:
	for key in when:
		var need: Variant = when[key]
		var have: Variant = flags.get(key, null)
		if typeof(need) == TYPE_DICTIONARY:
			var bounds: Dictionary = need
			if bounds.has("min") and float(have) < float(bounds["min"]):
				return false
			if bounds.has("max") and float(have) > float(bounds["max"]):
				return false
		elif typeof(need) == TYPE_BOOL:
			if bool(have) != need:
				return false
		elif typeof(need) == TYPE_FLOAT or typeof(need) == TYPE_INT:
			if not is_equal_approx(float(have), float(need)):
				return false
		else:
			if str(have) != str(need):
				return false
	return true


## A string stays. A pending slot is skipped. The first match wins,
## otherwise `fallback` (the line the game already had).
static func line(value: Variant, flags: Dictionary, fallback: String = "") -> String:
	if typeof(value) == TYPE_STRING:
		return value
	if typeof(value) == TYPE_ARRAY:
		var plain := fallback
		for item in value:
			if typeof(item) == TYPE_STRING:
				plain = item
				break
			if typeof(item) != TYPE_DICTIONARY:
				continue
			if str(item.get("text_status", "")) == "pending":
				continue
			var when: Variant = item.get("when", {})
			if typeof(when) != TYPE_DICTIONARY:
				when = {}
			if matches(when, flags):
				return str(item.get("text", fallback))
		return plain
	if typeof(value) == TYPE_DICTIONARY:
		if str(value.get("text_status", "")) == "pending":
			return fallback
		var when: Variant = value.get("when", {})
		if typeof(when) != TYPE_DICTIONARY:
			when = {}
		if matches(when, flags):
			return str(value.get("text", fallback))
		return fallback
	return fallback


static func question_fits(q: Dictionary, flags: Dictionary) -> bool:
	if str(q.get("text_status", "")) == "pending":
		return false
	var when: Variant = q.get("when", {})
	if typeof(when) != TYPE_DICTIONARY or (when as Dictionary).is_empty():
		return true
	return matches(when, flags)


## A saved flag block: unknown keys and wrong types are dropped.
static func clean_flags(raw: Variant, dropped: Array) -> Dictionary:
	var out := {}
	if raw == null:
		return out
	if typeof(raw) != TYPE_DICTIONARY:
		dropped.append("flags")
		return out
	for id in raw:
		var name := str(id)
		if not catalog().has(name):
			dropped.append("flags." + name)
			continue
		var spec: Dictionary = catalog()[name]
		var value: Variant = _coerce(raw[id], spec)
		if value == null:
			dropped.append("flags." + name)
			continue
		out[name] = value
	return out


static func accepts(id: String, value: Variant) -> bool:
	if not catalog().has(id):
		return false
	return _coerce(value, catalog()[id]) != null


static func _coerce(value: Variant, spec: Dictionary) -> Variant:
	var kind := str(spec.get("type", ""))
	match kind:
		"bool":
			if typeof(value) != TYPE_BOOL:
				return null
			return value
		"int":
			if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
				return null
			var n := int(value)
			if spec.has("min"):
				n = maxi(n, int(spec["min"]))
			if spec.has("max"):
				n = mini(n, int(spec["max"]))
			return n
		"enum":
			var values: Variant = spec.get("values", [])
			if typeof(values) != TYPE_ARRAY or not (values as Array).has(value):
				return null
			return value
		"string":
			if typeof(value) != TYPE_STRING:
				return null
			return value
		_:
			return null
