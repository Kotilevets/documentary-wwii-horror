extends Node
## Test menu paths and the real change of scene at both endings.
const Viewer := preload("res://src/ui/before_war.gd")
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


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	guard.begin("Prologue")
	var saved := GameState.save_path
	var profile := "user://prologue76_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	GameState.save_path = profile
	GameState.load_progress()
	for skip in [false,true]:
		tree.change_scene_to_packed(Menu)
		await tree.scene_changed
		var menu = tree.current_scene
		var before := GameState.run.duplicate(true)
		var collected := GameState.archive.duplicate()
		var btn := menu.find_child("BeforeButton",true,false) as Button
		btn.pressed.emit()
		var archive := menu.get_node("BeforeWar") as Viewer
		check(not archive.prologue and archive._tabs.size()==3, "separate reader with tabs")
		archive.close()
		await tree.process_frame
		menu._new_game.pressed.emit()
		if menu._confirm.visible:
			menu._accept.pressed.emit()
		var v: Viewer = menu._prologue
		check(tree.paused and v!=null and not menu._main.visible and v.prologue, "new game opens memories")
		check(v.page==0 and v._tabs.is_empty() and v._chapter.text.contains("01"),"begin at the family table")
		menu._new_game.pressed.emit()
		check(menu._prologue==v, "no overlapping prologues")
		await tree.process_frame
		v.toggle_pause()
		v.sources()
		v._process(1.)
		check(v.clock==0. and v._facts.visible,"freeze inside testimony")
		v.sources()
		check(v.still,"reading preserves the original hold")
		v.close()
		await tree.process_frame
		check(not tree.paused and menu._new_game.has_focus() and menu._main.visible, "cancel restores menu and focus")
		check(GameState.run==before and GameState.archive==collected, "no changes to progress before entering")
		menu._new_game.pressed.emit()
		if menu._confirm.visible:
			menu._accept.pressed.emit()
		v = menu._prologue
		if skip:
			v._fade_controls(5.)
			check(v._controls.modulate.a==0. and v._text.is_visible_in_tree(),"hide buttons independently from captions")
			var click := InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=true
			v._input(click)
			check(v._controls.modulate.a==1. and not v._departing,"first click reveals controls")
			v._fade_controls(5.)
			v.toggle_pause()
			check(v._controls.modulate.a==1. and v.still, "pause restores controls")
			v._skip.pressed.emit()
			v._skip.pressed.emit()
		else:
			for i in 3:
				for t in 4:
					await tree.process_frame
				check(v.page==i and v.voice.stream.resource_path.ends_with("before_"+v.stories[i].key+".ogg"),"ordered stories and clips "+str(i))
				check(absf(v.voice.stream.get_length()-float(v.stories[i].duration))<.01,"sound and scene end together "+str(i))
				v.clock = float(v.stories[i].duration)-.01
				v._process(.03)
		check(v._departing and not v._strip.visible,"fade before the search")
		var deadline := Time.get_ticks_msec()+60000
		while Time.get_ticks_msec()<deadline:
			await tree.process_frame
			if tree.current_scene!=null and tree.current_scene!=menu and tree.root.get_node_or_null("WayLoading")==null:
				break
		check(not tree.paused and tree.current_scene.scene_file_path==GameState.LONG_WAY and GameState.way.leg==(3 if skip else 0), "entry into the playable prologue or act I")
		check(GameState.archive==collected and GameState.memories.is_empty(), "viewing never fabricates evidence")
		tree.unload_current_scene()
		await tree.process_frame
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(profile + suffix):
			DirAccess.remove_absolute(profile + suffix)
	GameState.save_path = saved
	guard.end("Prologue")
	guard.finish(passes, failures)
