extends Node
## Two complete journeys with real puzzles, saved midway, plus a route
## and dialogue audit of every mix of choices. No real player profile.
const Home := preload("res://src/scenes/epilogue/homecoming.gd")
const Mark := preload("res://src/scenes/epilogue/bookmark80.gd")
const Walk := Home.Walk
@onready var guard = $RunGuard
var passes := 0
var failures := 0
var seconds := .0
var distance := .0
var covered := {}


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func branches(scene: Walk) -> bool:
	var seen := {}
	for mask in 256:
		var s := Mark.fresh()
		for n in 4:
			var ep: Dictionary = scene.book.episodes[n]
			s.leg = n
			var prev := int(ep.at)
			for i in 7:
				s.step = i
				if Mark.clean(s)!=s:
					return false
				var node: Dictionary = ep.steps[i]
				if node.has("other"):
					var value: String = s.choices[int(node.condition)]
					if value=="-":
						return false
					if value=="1":
						node = node.other
				if int(node.place) not in range(12) or int(node.place)==prev:
					return false
				if node.has("options"):
					if node.options.size()!=2 or node.game!="":
						return false
					s.choices[int(node.choice)] = str((mask >> int(node.choice))&1)
				prev = int(node.place)
				seen[node.clip] = true
				if not scene.levels.has(node.clip):
					return false
	return seen.size()==37


func walk(scene: Walk, dest: Vector3) -> void:
	for i in 520:
		var offset := dest-scene.body.position
		offset.y = 0
		if offset.length()<.012:
			return
		var motion := offset.limit_length(.336)
		var block := scene.body.move_and_collide(motion)
		distance += motion.length()
		if block!=null:
			check(false,"blocked at "+str(scene.body.position))
			scene.body.position = dest
			return
	check(false,"unreachable "+str(dest))


func reach(scene: Walk, first_x: bool) -> void:
	var p := scene.body.position
	var q := scene.goal()+Vector3(.83,p.y,.77)
	walk(scene,Vector3(q.x,p.y,p.z) if first_x else Vector3(p.x,p.y,q.z))
	walk(scene,q)


func forward(h: Home, alternate: bool) -> void:
	for i in 100:
		if h._forward.visible:
			break
		h.advance(.25)
		seconds += .25
	check(h._forward.visible,"advance "+str(h.part))
	h.choose(alternate)


func start(reading: Array) -> Home:
	var h := Home.new()
	h.memories = reading
	add_child(h)
	h.set_process(false)
	return h


func _run() -> void:
	guard.begin("Autumn")
	var tree := get_tree()
	var save := GameState.save_path
	GameState.save_path = "user://autumn_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var campaign := GameState.last_epilogue.duplicate(true)
	var facts: Array = ["way_doll","path_ribbon","wood_home",GameState.RETURN_SEEN]
	for bad in [null,{},{"leg":4},[4],42]:
		check(Mark.clean(bad).is_empty(),"reject broken data")
	for key in ["leg","step","seed","scraps","choices","bird","done"]:
		var invalid := Mark.fresh()
		invalid[key] = {"leg":5,"step":2.25,"seed":0,"scraps":"---1","choices":"1-------","bird":true,"done":true}[key]
		check(Mark.clean(invalid).is_empty(),"reject bad "+key)
	var layout := Mark.fresh()
	layout.choices = "11111111"
	check(Home.ending_line(layout)=="nyura_tie","thread ending")
	layout.bird = true
	check(Home.ending_line(layout)=="nyura_bird","birdhouse ending")
	for answer in 2:
		var h := start(facts)
		seconds = 0.
		distance = 0.
		var cost := .0
		for n in 4:
			for i in 12:
				if h.walk_scene:
					break
				forward(h,answer==1)
			await tree.physics_frame
			await tree.physics_frame
			var w := h.walk_scene
			if not w:
				check(false,"no chapter "+str(n))
				break
			check(w.mode=="intro" and w.state.leg==n and w.stage.get_camera_3d()==w.camera,"active "+w.header())
			if n==0 and answer==0:
				check(branches(w),"256 combinations, 7168 resumable steps")
			w._activate(1)
			check(w.mode=="history" and w.book.sources.has(w.ep.source),"source "+w.ep.source)
			w._back()
			w._activate(0)
			w._set_mode("map")
			w._back()
			check(w.mode=="field" and not w.raid(),"peaceful route")
			if answer==1:
				w.body.position = w.scrap.position+Vector3.UP*.06
				w._use()
				check(w.mode=="scrap" and not w.scrap,"optional discovery")
				w._back()
				w._rewind()
				w.body.position.y = .005
			var before := distance
			var listen := .0
			var moves := 0
			for step in 7:
				if n==1 and step==3:
					var frozen := w.state.duplicate(true)
					w._back()
					w._activate(5)
					check(h.ended,"leave at pause")
					h.queue_free()
					await tree.process_frame
					check(Mark.read(["other"]).is_empty(),"no transfer from another ending")
					h = start(facts)
					h.advance(2.)
					h._continue.pressed.emit()
					await tree.physics_frame
					await tree.physics_frame
					w = h.walk_scene
					if w==null:
						check(false,"resume failed")
						break
					check(w.state==frozen and w.state.bird==(answer==1),"exact bookmark and inscription")
					w._activate(0)
				reach(w,(step+answer)%2==0)
				w._use()
				check(w.mode=="talk" and w.state.step==step and w.voice.stream!=null and w.clip.size()>20,"speech "+w.current.clip)
				covered[w.current.clip] = true
				listen += w.voice.stream.get_length()
				w._pose(.1)
				w._activate(answer if w.current.has("choice") else 0)
				if w.hand:
					var roll: int = w.hand._seed
					w.hand.cancelled.emit()
					check(w.mode=="field" and w.state.step==step,"puzzle backs out")
					w._use()
					w._activate(0)
					check(w.hand._seed==roll,"repeatable arrangement")
					while not w.hand.task.done and moves<64:
						w.hand.press(w.hand.task.hint())
						moves += 1
					check(w.hand.task.done,"solved "+w.hand.task.kind)
					w.hand._process(1.)
				check(w.saved and Mark.read(facts)==w.state,"bookmark "+str(step))
			if w==null:
				break
			check(w.mode=="end" and w.state.done and moves==[16,16,18,16][n],"controls and handwork "+str(n))
			print("LEG80 ",answer," ",n," ",snappedf(distance-before,.1)," ",snappedf(listen,.1)," ",moves)
			cost += listen
			w._activate(0)
			await tree.process_frame
		check(h.second_name and h.part==Home.Part.WRITING,"Nyura writes after Kolya")
		h.advance(2.35)
		seconds += 2.35
		check(h.spoken==("nyura_gate" if answer==0 else "nyura_pocket"),"reply follows the note")
		forward(h,false)
		print("MEASURE80 ",answer," ",snappedf(distance,.1)," ",snappedf(distance/Walk.WALK,.1)," ",snappedf(cost,.1)," ",seconds)
		check(h.part==Home.Part.LIVES and Mark.read(facts).is_empty(),"reached records with no stale bookmark")
		check(h.journey.choices==str(answer).repeat(8) and h.journey.scraps.count("1")==answer*4,"all choices recorded")
		for i in h.words.cards.size():
			forward(h,false)
		check(h.ended,"closed via last page")
		h.queue_free()
		await tree.process_frame
	check(covered.size()==37,"every voice heard")
	check(GameState.last_epilogue==campaign and not FileAccess.file_exists(GameState.save_path),"sealed story remains intact")
	for suffix in ["",".tmp"]:
		if FileAccess.file_exists(Mark.path()+suffix):
			DirAccess.remove_absolute(Mark.path()+suffix)
	GameState.save_path = save
	for i in 45:
		await tree.process_frame
		OS.delay_msec(10)
	guard.end("Autumn")
	guard.finish(passes,failures)
