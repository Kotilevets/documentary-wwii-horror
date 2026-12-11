extends Node
## Local playtest notes (docs/ARCHITECTURE.md, «Заметки плейтеста»).
## Off until the player turns «Запись для автора» on. The file stays in
## user://telemetry/. Nothing is sent anywhere. No name, no machine id,
## no path, no free text: a fixed set of counters.

const DIR_NAME := "user://telemetry"
const KEEP := 20
const LOST_TIME := 90.0
const LOST_METERS := 2.0
const CELL := 4.0
const HEAT_EVERY := 2.0
const EVENT_KEYS := ["e", "build", "godot", "os", "minute", "scene", "cause", "sec", "cells", "x", "z", "s"]

## Tests point the files here and allow a headless run to write.
var dir_path := DIR_NAME
var record_in_tests := false

var _file: FileAccess
var _session := ""
var _scene_name := ""
var _scene_time := 0.0
var _along := 0.0
var _along_mark := 0.0
var _since_progress := 0.0
var _lost_sent := false
var _heat: Dictionary = {}
var _heat_clock := 0.0
var _route: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not get_tree().scene_changed.is_connected(_on_scene_changed):
		get_tree().scene_changed.connect(_on_scene_changed)
	if not GameState.settings_changed.is_connected(_on_settings):
		GameState.settings_changed.connect(_on_settings)
	_on_settings()


func _on_settings() -> void:
	if _active():
		if _file == null:
			_begin()
	elif _file != null:
		_end()


func _active() -> bool:
	if not GameState.flag("telemetry"):
		return false
	if Player.is_scripted_run() and not record_in_tests:
		return false
	return true


func _process(delta: float) -> void:
	if _file == null or not _active():
		return
	if get_tree().paused:
		return
	if _scene_name == "":
		return
	_scene_time += delta
	var level := get_tree().get_first_node_in_group("levels") as LevelBase
	if level == null or level.player == null:
		return
	var hidden := level.player.is_hidden
	var pursued := level._pursued()
	if _route.size() >= 2 and not hidden and not pursued:
		var along := along_route(_route, level.player.global_position)
		if along > _along_mark + LOST_METERS:
			_along_mark = along
			_since_progress = 0.0
			_lost_sent = false
		else:
			_since_progress += delta
			if not _lost_sent and progress_stalled(along - _along_mark, _since_progress, hidden, pursued):
				_lost_sent = true
				_write({"e": "lost", "scene": _scene_name})
		_along = along
	_heat_clock += delta
	if _heat_clock >= HEAT_EVERY:
		_heat_clock = 0.0
		var p := level.player.global_position
		var key := "%d,%d" % [int(floor(p.x / CELL)), int(floor(p.z / CELL))]
		_heat[key] = float(_heat.get(key, 0.0)) + HEAT_EVERY


## A death of the run: caught, a mine, or the interrogation. `cause` is one of those words.
func note_death(cause: String) -> void:
	if not _active():
		return
	if _file == null:
		_begin()
	var known := cause
	if known != "caught" and known != "mine" and known != "interrogation":
		known = "caught"
	_write({"e": "death", "cause": known, "scene": _scene_name})


func _on_scene_changed() -> void:
	if not _active():
		return
	if _file == null:
		_begin()
	_flush_scene()
	var scene := get_tree().current_scene
	if scene == null:
		return
	_begin_scene(scene)


func _begin_scene(scene: Node) -> void:
	_scene_name = scene.scene_file_path.get_file().get_basename()
	if _scene_name == "":
		_scene_name = str(scene.name)
	_scene_time = 0.0
	_along = 0.0
	_along_mark = 0.0
	_since_progress = 0.0
	_lost_sent = false
	_heat = {}
	_heat_clock = 0.0
	_route = PackedVector3Array()
	var level := scene as LevelBase
	if level != null:
		_route = route_of(level)
	_write({"e": "scene", "scene": _scene_name})


func _flush_scene() -> void:
	if _scene_name == "" or _file == null:
		return
	_write({"e": "scene_time", "scene": _scene_name, "sec": int(round(_scene_time))})
	var cells: Array = []
	for key in _heat:
		var sec := int(round(float(_heat[key])))
		if sec < 4:
			continue
		var parts := str(key).split(",")
		if parts.size() != 2:
			continue
		cells.append({"x": int(parts[0]), "z": int(parts[1]), "s": sec})
		if cells.size() >= 40:
			break
	if not cells.is_empty():
		_write({"e": "heat", "scene": _scene_name, "cells": cells})
	_scene_name = ""


func _begin() -> void:
	if _file != null:
		return
	DirAccess.make_dir_recursive_absolute(dir_path)
	_rotate()
	_session = "%08x" % (randi() & 0xffffffff)
	var path := dir_path.path_join("session_%s.jsonl" % _session)
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		return
	var now := Time.get_datetime_dict_from_system()
	_write({
		"e": "session_start",
		"build": GameState.build_stamp(),
		"godot": Engine.get_version_info().string,
		"os": OS.get_name(),
		"minute": "%04d-%02d-%02dT%02d:%02d" % [now.year, now.month, now.day, now.hour, now.minute],
	})
	var scene := get_tree().current_scene
	if scene != null:
		_begin_scene(scene)


func _end() -> void:
	if _file == null:
		return
	_flush_scene()
	_write({"e": "session_end"})
	_file.close()
	_file = null
	_session = ""


func _write(ev: Dictionary) -> void:
	if _file == null:
		return
	var clean := {}
	for k in ev:
		if EVENT_KEYS.has(str(k)):
			clean[k] = ev[k]
	_file.store_line(JSON.stringify(clean))
	_file.flush()


func _rotate() -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var dated: Array = []
	for n in dir.get_files():
		if n.begins_with("session_") and n.ends_with(".jsonl"):
			dated.append({"n": n, "t": FileAccess.get_modified_time(dir_path.path_join(n))})
	dated.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.t) < int(b.t))
	while dated.size() > KEEP:
		DirAccess.remove_absolute(dir_path.path_join(str(dated[0].n)))
		dated.remove_at(0)


func _exit_tree() -> void:
	_end()


## How far `p` is along the polyline, in metres. The closest point on any
## segment, not the nearest segment's start: a loop must not jump ahead.
static func along_route(points: PackedVector3Array, p: Vector3) -> float:
	if points.size() < 2:
		return 0.0
	var best_d := INF
	var best_a := 0.0
	var acc := 0.0
	var q := Vector3(p.x, 0.0, p.z)
	for i in points.size() - 1:
		var a := Vector3(points[i].x, 0.0, points[i].z)
		var b := Vector3(points[i + 1].x, 0.0, points[i + 1].z)
		var ab := b - a
		var len := ab.length()
		var t := 0.0
		if len > 0.001:
			t = clampf((q - a).dot(ab) / (len * len), 0.0, 1.0)
		var d := q.distance_to(a + ab * t)
		if d < best_d:
			best_d = d
			best_a = acc + len * t
		acc += len
	return best_a


## Lost: the route has not moved LOST_METERS forward in LOST_TIME seconds,
## and he is neither hidden nor being chased.
static func progress_stalled(moved: float, elapsed: float, hidden: bool, pursued: bool) -> bool:
	return elapsed >= LOST_TIME and moved < LOST_METERS and not hidden and not pursued


static func route_of(level: LevelBase) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var spawns := level.get_node_or_null("Spawns")
	if spawns == null:
		return pts
	var names: Array = level.route_markers
	if names.is_empty():
		names = level.checkpoints
	for n in names:
		var m := spawns.get_node_or_null(str(n)) as Node3D
		if m != null:
			pts.append(m.global_position)
	return pts
