extends LevelBase
## Act II vertical slice "Дорога (Свидетель)" (CLAUDE.md, 3): night road
## north from the village. Through the burned village past a police
## patrol; around the road checkpoint through a field of tripwires; past
## the transit camp and its searchlight; the gallows at the crossroads; the
## forest. Layout is built by act2_layout.gd.
## Checkpoints (LevelBase.checkpoints): the burned village, the field, the
## haystack mid-field past the wire, in its shadow (out of the searchlight's
## reach: tests/playthrough_runner.gd). After the camp there is nothing left to be caught by but the camp
## guard himself, and the gallows stand in his sight - no checkpoint there.

const WINDOW_TOY := preload("res://src/rendering/hamlet.gd").WINDOW_TOY
@onready var home: MemoryFlash = $Layout/BurnedVillage/Memory
var saw_toy := false
var _toy_time := 0.0
@onready var road := preload("res://src/scenes/act2_road/october.gd").new()


func _scuff(at: Vector3, strength: float) -> void:
	if player.global_position.distance_squared_to(at) <= 81.0:
		Sfx.play_at("step_gravel", at, strength, self)


func _start_story(full: bool) -> void:
	preload("res://src/rendering/pressed_grass.gd").attach(self)
	preload("res://src/rendering/fence_motion.gd").attach(self)
	preload("res://src/rendering/loose_stones.gd").attach(self)
	get_node("LooseStones").scuffed.connect(_scuff)
	preload("res://src/rendering/beam_mist.gd").attach($Layout/Camp/Tower)
	var kettle := preload("res://src/story/kettle_memory.gd").new()
	kettle.name = "KettleMemory"
	add_child(kettle)
	road.attach(self, full)
	var sight := $Layout/Gallows/Sight as DreadSight
	sight.witnessed.connect(road.save_observations)
	if not full:
		return
	# Out of black, with the act's title.
	fade.modulate.a = 1.0
	caption.text = ""
	var t := create_tween()
	t.tween_interval(3.)
	t.tween_property(fade, "modulate:a", 0.0, 2.5)


## The remembered facade has no collision. The toy may only be seen
## from the street side, while the image has actually come into focus.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if road.is_inside_tree():
		road.advance(delta)
	if saw_toy or _ending:
		return
	if not home.house_visible() or player.is_input_locked() or player.busy() \
			or player.archive_ui.is_open or TraumaEcho.showing_in(get_tree()):
		_toy_time = 0.0
		return
	var toy := home.to_global(WINDOW_TOY + Vector3.UP * 0.16)
	if player.camera.global_position.x <= toy.x or not Gaze.looks_at(player.camera, toy, 0.25, 7.0):
		_toy_time = 0.0
		return
	_toy_time += delta
	if _toy_time >= 0.65:
		saw_toy = true
		road.save_observations()


func _story_state() -> Dictionary:
	var sight := get_node_or_null("Layout/Gallows/Sight") as DreadSight
	var state := {"saw_crossroads": sight != null and sight.seen, "saw_toy": saw_toy}
	state.merge(road.record())
	return state


func _apply_story_state(state: Dictionary) -> void:
	road.restore(state)
	saw_toy = state.get("saw_toy", false) == true
	var sight := get_node_or_null("Layout/Gallows/Sight") as DreadSight
	if sight != null:
		sight.seen = state.get("saw_crossroads", false) == true


func commit_bread() -> void:
	if checkpoint_index < 0:
		return
	var path := "Layout/Pickup_bread"
	var items: Array = _checkpoint.items
	for i in items.size():
		if items[i][0] == "res://assets/data/items/bread.tres":
			items[i][1] -= 1
			if items[i][1] <= 0:
				items.remove_at(i)
			break
	if _taken.has(path) and not _checkpoint.taken.has(path):
		_checkpoint.taken.append(path)
	_persist_run()
