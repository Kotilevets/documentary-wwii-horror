class_name StepSurface
extends RefCounted
## Footstep ground (plan item 4). Boards stay Player.BOARD_NOISE and
## step_player_board. Anything else is the row in assets/data/surfaces.json.
## dog_bias above LISTEN_BIAS is what makes a dog stop and listen; 1 does not,
## so the placed levels do not change.

const PATH := "res://assets/data/surfaces.json"
const LISTEN_BIAS := 1.5

static var _table: Dictionary = {}
static var _loaded := false


static func table() -> Dictionary:
	if not _loaded:
		_loaded = true
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_table = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	return _table


static func sample(tree: SceneTree, point: Vector3) -> Dictionary:
	var id := "ground"
	if tree != null:
		for n in tree.get_nodes_in_group("surfaces"):
			var zone := n as SurfaceZone
			if zone != null and zone.covers(point):
				id = zone.surface_id
				break
		if id == "ground" and BoardFloor.at(tree, point) != null:
			id = "boards"
	return row(id)


static func row(id: String) -> Dictionary:
	var raw: Variant = table().get(id, {})
	if typeof(raw) != TYPE_DICTIONARY:
		raw = {}
	var d: Dictionary = raw
	return {
		"id": id,
		"noise": float(d.get("noise", 1.0)),
		"step_id": str(d.get("step_id", "step_player")),
		"dog_bias": float(d.get("dog_bias", 1.0)),
		"action_noise": float(d.get("action_noise", 1.0)),
	}
