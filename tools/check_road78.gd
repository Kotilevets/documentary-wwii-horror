extends Node
## Test menu paths and the real change of scene at both endings.
const Way := preload("res://src/scenes/long_way/chapter.gd")
const Ending := preload("res://src/scenes/epilogue/epilogue.gd")
const Menu := preload("res://src/ui/main_menu.tscn")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if ok:
		passes += 1
	else:
		failures += 1


# Resolve all mixed choices, including the middle of every chapter where
# one decision has not been made yet. Rendering is tested on two full runs.
func _all_branches(h: Way) -> bool:
	var progress := h.state.duplicate(true)
	var seen := {}
	for mask in 256:
		var choices := "--------"
		for n in 8:
			var entry: Dictionary = h.book.episodes[n]
			var last := int(entry.at)
			var voted := false
			for i in 8:
				var stop := {"step":i,"leg":n,"seed":1,"choices":choices,"scraps":"--------"}
				if GameState.clean_way(stop,true).is_empty():
					return false
				var row: Dictionary = entry.steps[i]
				if row.has("other"):
					if choices[int(row.condition)]=="-":
						return false
					if choices[int(row.condition)]=="1":
						row = row.other
				if row.has("options"):
					if voted or row.options.size()!=2:
						return false
					voted = true
					choices[n] = str((mask>>n)&1)
				if int(row.place)==last or int(row.place) not in range(12) or not h.levels.has(row.clip):
					return false
				last = int(row.place)
				seen[row.clip] = true
			if not voted:
				return false
	return seen.size()==79 and h.state==progress


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	guard.begin("Forest road")
	var saved := GameState.save_path
	var profile := "user://road78_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	GameState.save_path = profile
	GameState.load_progress()
	var covered := {}
	var branches := []
	for answer in 2:
		GameState.start_fresh(1)
		GameState.road = {"leg":0,"step":0,"seed":457+answer,"choices":"--------","scraps":"--------"}
		GameState.act_started(GameState.ACTS[1].scene)
		tree.change_scene_to_file(GameState.FOREST_ROAD)
		await tree.scene_changed
		var h := tree.current_scene as Way
		if answer==0:
			check(_all_branches(h),"256 combinations, 16384 valid saves and reachable steps")
		for n in 8:
			await tree.physics_frame
			check(h.mode=="intro" and h.state.leg==n,"ready "+str(n))
			h._activate(1)
			check(h.mode=="history" and h.book.sources.has(h.ep.source),"evidence "+str(n))
			h._back()
			h._activate(0)
			check(h.mode=="field" and h.dist()>4.2,"start in world "+str(n))
			h._set_mode("map")
			h._activate(1)
			h._back()
			check(h.mode=="map","return to map")
			h._back()
			if n==2:
				h.body.velocity = Vector3(5.,0.,0.)
				h.soundscape.pose(0.,h.body.position,false)
				check(h.noise_radius()>0.,"footsteps carry in the open")
				h.soundscape.pose(22.,h.body.position,false)
				check(h.noise_radius()==0.,"train masks footsteps")
				h.body.velocity = Vector3.ZERO
			if answer==1:
				h.body.position=h.scrap.position+Vector3.UP*.1
				h._use()
				check(h.mode=="scrap" and h.scrap==null,"found "+str(n))
				h._back()
				h._set_mode("map")
				h._activate(2)
				h._activate(1)
				check(h.mode=="notes" and not h.card_text().is_empty(),"reread notes")
				h._back()
				h._back()
			if n==4:
				var g: Dictionary = h.patrols[0]
				h.body.position=g.actor.position+Vector3.RIGHT
				h.quiet=0.
				h.alert=.997
				h._watch(.05)
				check(h.mode=="caught","patrol detects")
				h._activate(0)
				check(h.mode=="field" and h.state.step==0 and h.alert==0.,"safe retry")
			var shortest := .0
			var streets := .0
			var narration := .0
			var actions := 0
			var from := Way.at(int(h.ep.at))
			for j in h.ep.steps.size():
				check(h.state.step==j and h.mode=="field","active %s / %s"%[n,j])
				var p := h.goal()
				var delta := (from-p).abs()
				shortest += maxf(.0,delta.length()-4.2)
				streets += delta.x+delta.z
				from=p
				h.body.position = p+Vector3(.0,.02,2.4)
				h.held_low=true
				h._use()
				if h.mode!="talk":
					check(false,"failed to open "+str(h.current))
					guard.finish(passes,failures)
					return
				narration+=h.voice.stream.get_length()
				covered[h.current.clip] = true
				check(h.clip.size()>3 and absf(h.clip.size()*.05-h.voice.stream.get_length())<.06,"sync "+h.current.clip)
				h._activate(answer if h.current.has("options") else 0)
				if h.mode=="hand":
					if not answer:
						h.hand.cancelled.emit()
						check(h.mode=="field" and h.state.step==j,"handwork cancellation")
						h.held_low=true
						h._use()
						h._activate(answer if h.current.has("options") else 0)
					var count:=0
					while h.hand!=null and not h.hand.task.done and count<120:
						h.hand.press(h.hand.task.hint())
						count+=1
					check(count>0 and count<120 and h.hand.task.done,"solved "+h.current.game)
					actions += count
					if h.hand!=null:
						h.hand._process(1.0)
				if n==4 and j==3:
					h.body.velocity=Vector3(5.,0.,0.)
					h.held_low=false
					check(h.noise_radius()==(12. if answer==0 else 19.),"cookware changes detection range")
					h.body.velocity=Vector3.ZERO
				if n==4 and j==2:
					var was := h.state.duplicate(true)
					h._leave()
					await tree.scene_changed
					GameState.load_progress()
					check(GameState.road==was,"save and load")
					tree.current_scene._continue_game()
					await tree.scene_changed
					h=tree.current_scene as Way
					check(h.state==was and h.state.step==3,"resume chapter")
					h._activate(0)
			print("TIME78 ",answer," ",n," ",roundi(shortest)," ",roundi(streets)," ",snappedf(narration,.1)," ",actions)
			check(h.mode=="end" and GameState.clean_way(h.state,true).get("done",false),"chapter ending "+str(n))
			h._activate(0)
		await tree.scene_changed
		check(tree.current_scene.scene_file_path==GameState.ACTS[1].scene,"night road handoff")
		check(GameState.memories.has("path_ribbon" if answer==0 else "path_height"),"choice visible on night road")
		check(GameState.road.leg==8 and GameState.road.choices==str(answer).repeat(8),"eight decisions")
		var expected := GameState.memories.duplicate()
		tree.current_scene.save_checkpoint(1)
		GameState.load_progress()
		check(GameState.has_checkpoint(1) and GameState.memories==expected,"field checkpoint remembers the route")
		GameState.carry_forward(1,[],{})
		var lines := Ending.testimony(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json")),GameState.memories,[],[])
		var final := GameState._clean_epilogue({"memories":GameState.memories,"album":[],"scouted":[],"interview":""},[])
		check(final.get("memories",[])==expected,"replay stores the choices")
		branches.append(lines)
		check(GameState.memories.size()==2+answer and GameState.road.is_empty(),"transfer to next acts")
		tree.unload_current_scene()
		await tree.process_frame
	check(covered.size()==79,"all spoken takes")
	check(branches[0]!=branches[1],"different endings")
	check(GameState.clean_way({"step":7,"leg":1,"seed":1,"choices":"--------","scraps":"--------"},true).is_empty(),"invalid page rejected")
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(profile+suffix):
			DirAccess.remove_absolute(profile+suffix)
	GameState.save_path=saved
	for settle in 60:
		await tree.process_frame
		OS.delay_msec(10)
	guard.end("Forest road")
	guard.finish(passes,failures)
