extends Node3D
## Five optional sound memories. Each answer is about what the boy does,
## never about changing the fate of a witness. No reaction window.
const DATA := "res://assets/data/listen81.json"
const AUDIO := "res://assets/audio/sfx/"
const PLACES := ["way_2_6","way_8_2","path_2_3","wood_3_2","bank_1_6"]
const START := ["floor_creak_01","step_player_board_01","step_boot_board_01","floor_creak_02","step_boot_board_01"]
const ANSWER := ["door_knock_01","step_player_board_01","step_player_board_01","wall_clock_01","home_drop"]
const QUIET := ["hinge_snap","floor_creak_02","home_scratch","home_nib","home_drop"]
const Detail := preload("res://src/rendering/sound81_detail.gd")
var closeup: Detail
var records: Array
var index := -1
var code := "-"
var answer := -1
var age := 0.
var source := AudioStreamPlayer3D.new()
var response := AudioStreamPlayer3D.new()
var pending: Array = []
var caption := ""
var scene_key := ""
var visited: Dictionary = {}


func _ready() -> void:
	records = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for p in [source,response]:
		add_child(p)
		p.max_distance = 16.
		p.unit_size = 3.
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	if FileAccess.file_exists(_path()):
		var page := JSON.new()
		if page.parse(FileAccess.get_file_as_string(_path()))==OK and page.data is Dictionary:
			visited = page.data


# A record of options already tried belongs to the reader. It can never
# provide evidence, restore a choice or unlock a story consequence.
static func _path() -> String:
	return GameState.save_path+".readings"


func configure(ep: Dictionary, state: Dictionary, facts: Array) -> void:
	index = -1
	for row in ep.steps:
		if row.clip in PLACES:
			index = PLACES.find(row.clip)
			break
	scene_key = str(ep.steps[0].clip)
	if scene_key.begins_with("way_"):
		code = state.choices[2]
	else:
		code = "0" if "way_beats" in facts else ("1" if "way_board" in facts else "-")
	answer = -1
	if index>=0 and state.has("listened") and state.listened[state.leg]!="-":
		answer = int(state.listened[state.leg])


func record(ep: Dictionary, state: Dictionary) -> void:
	if GameState._real_file_kept() or not GameState.save_warning().is_empty():
		return
	for row in ep.steps:
		if row.has("options"):
			var selected: String = state.choices[int(row.get("choice",state.leg))]
			if selected in ["0","1"]:
				visited[row.clip+selected] = true
	var file := FileAccess.open(_path()+".tmp",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(visited))
		file.close()
		if DirAccess.rename_absolute(_path()+".tmp",_path())!=OK:
			push_warning("Не удалось сохранить отметки прочитанных веток.")


func tried(row: Dictionary, id: int) -> bool:
	return visited.get(row.clip.trim_suffix("b")+str(id),false)==true


func available(h) -> bool:
	if index<0 or answer>=0 or h.state.get("done",false) or h.mode!="field":
		return false
	if h.current.clip.trim_suffix("b")!=PLACES[index]:
		return false
	if index==0:
		return h.body.position.distance_to(h.at(h._resolved(5).place))<18.
	return h.dist()<33.


func enter(h) -> void:
	if index==0:
		code = h.state.choices[2]
	closeup = Detail.new()
	add_child(closeup)
	closeup.build(index,h.env)
	request(-1,closeup.lens.global_transform)
	h._set_mode("listen")


func request(option: int, origin: Transform3D) -> void:
	answer = option
	age = 0.
	pending.clear()
	source.stop()
	response.stop()
	source.global_position = origin*Vector3(-1.4,1.14,-2.6)
	response.global_position = origin*Vector3(1.5,.9,2.)
	caption = records[index][5+option]
	var cue: String = START[index] if option<0 else (ANSWER[index] if option==0 else QUIET[index])
	var rhythm := index<2 and option<=0 or index==4 and option==0
	var long_first := rhythm and code=="1"
	pending.append([.02,cue,.67 if long_first else 1.13,option==1])
	if option!=1 and index!=3 or index==4:
		pending.append([.92 if long_first else .48,cue,1.12,option==0])
	if option==0 and index==0:
		pending.append([1.66,"door_knock_01",.69 if long_first else 1.1,true])
		pending.append([2.55 if long_first else 2.12,"door_knock_01",1.08,true])
	if rhythm and code!="-":
		caption += "     ·     "+("длинный, короткий" if long_first else "два коротких")
	if option>=0:
		pending.append([float(pending.back()[0])+.49,"echo81_%d_%d"%[index,option],1.,false])


func release_focus(h) -> void:
	if closeup:
		h.camera.make_current()
		closeup.queue_free()
		closeup = null
	source.stop()
	response.stop()
	pending.clear()


func tick(h,delta: float) -> void:
	if h.mode!="listen":
		return
	closeup.tick(delta,answer)
	age += delta
	while not pending.is_empty() and age>=pending[0][0]:
		var entry: Array = pending.pop_front()
		if entry[1].begins_with("echo81_"):
			h.voice.stream = load(AUDIO+entry[1]+".ogg")
			h.voice.volume_linear = GameState.world_volume()
			h.voice.play()
		else:
			closeup.tap()
			var p := response if entry[3] else source
			p.stream = load(AUDIO+entry[1]+".ogg")
			p.volume_db = -8.+linear_to_db(GameState.world_volume())
			p.pitch_scale = entry[2]
			p.play()
	h.panel.queue_redraw()


func choose(h,id: int) -> void:
	if answer>=0 or id==2:
		h._set_mode("field")
		return
	if not h.state.has("listened"):
		h.state.listened = "-".repeat(h.book.episodes.size())
	h.state.listened[h.state.leg] = str(id)
	request(id,closeup.lens.global_transform)
	h._remember()
	h._set_mode("listen")


func buttons() -> Array:
	var row: Array = records[index]
	return [row[2],row[3],"Отойти"] if answer<0 else ["Идти дальше"]


func summary() -> String:
	return str(records[index][7+answer]) if index>=0 and answer>=0 else ""
