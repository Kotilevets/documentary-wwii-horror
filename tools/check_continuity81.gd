extends Node
## Exercise optional listening with real controls, actual chapter scenes and isolated saves.
const Home := preload("res://src/scenes/epilogue/homecoming.gd")
const Mark := preload("res://src/scenes/epilogue/bookmark80.gd")
const Way := preload("res://src/scenes/long_way/chapter.gd")
const Story := preload("res://src/scenes/epilogue/epilogue.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0
const LEGS := [2,8,2,3,1]
const STOPS := [6,2,3,2,6]


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func village_paths() -> bool:
	var eps: Array = JSON.parse_string(FileAccess.get_file_as_string(Way.BOOK)).episodes
	for mask in 1024:
		var s := {"leg":0,"step":0,"seed":81,"choices":"----------","scraps":"----------"}
		for n in 10:
			var ep: Dictionary = eps[n]
			s.leg = n
			var last := int(ep.at)
			for j in ep.steps.size():
				s.step = j
				if GameState.clean_way(s)!=s:
					return false
				var step: Dictionary = ep.steps[j]
				if step.has("other"):
					var digit: String = s.choices[int(step.condition)]
					if digit=="-":
						return false
					if digit=="1":
						step = step.other
				if step.has("options"):
					s.choices[n] = str((mask>>n)&1)
				if int(step.place)==last:
					return false
				last = int(step.place)
			if s.choices[n]=="-":
				return false
	return true


func start(n: int, answer: int) -> Way:
	if n==4:
		var host := Home.new()
		host.memories = ["way_board","path_height"]
		add_child(host)
		host.set_process(false)
		host.journey = Mark.fresh(81)
		host.journey.merge({"leg":1,"step":6,"choices":"0000----"},true)
		host._start_walk(1,true)
		return host.walk_scene
	var h := Way.new()
	h.road = n>=2
	h.approach = n==3
	var size := 9 if h.approach else (8 if h.road else 10)
	var prefix := str(answer).repeat(3 if n==0 else LEGS[n])
	var s := {"leg":LEGS[n],"step":STOPS[n],"seed":81,"choices":prefix.rpad(size,"-"),"scraps":"-".repeat(size)}
	if n<2:
		GameState.way = s
	elif n==2:
		GameState.road = s
	else:
		s.seen = "-------"
		s.recall = "---"
		GameState.approach = s
	add_child(h)
	return h


func listen(n: int, answer: int) -> void:
	var h := start(n,answer)
	h._activate(0)
	h.body.position = (h.at(h._resolved(5).place) if n==0 else h.goal())+Vector3(1.,.1,2.)
	var key := InputEventAction.new()
	key.action = "hold_breath"
	key.pressed = true
	h.wait_input = 0.
	h._input(key)
	check(h.mode=="listen" and h.ear.index==n and h.buttons().size()==3,"listen %d / %d"%[n,answer])
	if h.mode=="listen":
		h._activate(2)
		check(h.ear.available(h),"leaving before the choice does not use it")
		h.ear.enter(h)
		var old: String = h.state.choices
		h._activate(answer)
		h.ear.tick(h,4.)
		check(h.voice.stream.resource_path.ends_with("echo81_%d_%d.ogg"%[n,answer]) and h.ear.summary()!="","voiced response")
		var saved := Mark.read(h.memories) if n==4 else GameState.clean_way(h.state,h.road,h.approach)
		check(saved==h.state and saved.get("listened","")[LEGS[n]]==str(answer),"restored without changing story")
		h._activate(0)
		check(h.mode=="field" and not h.ear.available(h) and old==h.state.choices,"no replay in the same scene")
		if n==1:
			h.state.choices[8] = str(answer)
			h.ear.record(h.ep,h.state)
		if n==4:
			check("Митькин отец" in h.echo_line(),"origin of the height marks")
			var reports := {}
			h._set_mode("end")
			h.ep = h.book.episodes[0]
			h.state.leg = 0
			for a in 2:
				for b in 2:
					h.state.choices = str(a)+str(b)+"------"
					reports[h.card_text()] = true
			check(reports.size()==4,"blanket / sugar and walking / cart")
	if n==4:
		h.get_parent().queue_free()
	else:
		h.queue_free()
	await get_tree().process_frame


func _run() -> void:
	guard.begin("Continuity")
	var path := GameState.save_path
	GameState.save_path = "user://continuity_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	check(village_paths(),"all 1024 village routes")
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
	var facts := ["way_fedya","path_ticket","wood_children",GameState.RETURN_SEEN,GameState.BREAD_SHARED]
	var account := " ".join(Story.testimony(source,facts,[],[]))
	var previous := 0
	for detail in ["медведя",source.cellar,"полбилета",source.road_share,"Вериного Пашу"]:
		var place := account.find(detail)
		check(place>previous,"October account follows the journey")
		previous = place
	check(not ("после войны" in account or "через год" in account or "когда уже вырос" in account),"no knowledge of the future")
	var interrupted := {"leg":5,"step":2,"seed":1,"choices":"011001----","scraps":"----------"}
	check(GameState.clean_way(interrupted)==interrupted,"v80 cancelled tracks puzzle")
	var evening := {"leg":2,"step":7,"seed":64,"choices":"010------","scraps":"---------","recall":"1--","seen":"-------"}
	var shared := Way.Recall.QUESTIONS[0]
	check(Way.Recall.question(evening,0)==shared,"answered v80 page remains the same")
	evening.question_set = "+--"
	check(Way.Recall.question(GameState.clean_way(evening,true,true),0)!=shared,"answered v81 branch remains the same")
	for a in 2:
		for n in 5:
			await listen(n,a)
	var replay := start(1,1)
	check(replay.ear.tried(replay.current,0) and replay.ear.tried(replay.current,1) and replay.state.choices[8]=="-","both branches marked without choosing either")
	replay.queue_free()
	var skipped := {"leg":6,"step":0,"seed":81,"choices":"---001----","scraps":"----------"}
	check(GameState.clean_way(skipped)==skipped,"skip the prologue")
	GameState.way = skipped
	var summer := Way.new()
	add_child(summer)
	check(summer.patrols.is_empty(),"summer provisions do not spawn a permanent garrison")
	summer.queue_free()
	GameState.way = {"leg":10,"step":0,"seed":81,"choices":"0110011000","scraps":"-------1--"}
	var expected := GameState.way_tags(GameState.way)
	GameState.save_run(GameState.ACTS[0].scene,1,{"index":-1,"marker":""},{"beat":"ESCAPE"},{})
	var cp := GameState._clean_run(GameState.run,[])
	check(cp.get("village_days",[]).size()==expected.size(),"village facts travel with the escape save")
	GameState.run = cp
	GameState.way.clear()
	GameState.carry_forward(0,[],{})
	check(GameState.memories.size()==expected.size() and GameState.memories.all(func(tag): return tag in expected),"repeat escape carries its own facts")
	for suffix in ["",".tmp",".bak",".autumn",".readings"]:
		if FileAccess.file_exists(GameState.save_path+suffix):
			DirAccess.remove_absolute(GameState.save_path+suffix)
	GameState.save_path = path
	for i in 25:
		await get_tree().process_frame
		OS.delay_msec(10)
	guard.end("Continuity")
	guard.finish(passes,failures)
