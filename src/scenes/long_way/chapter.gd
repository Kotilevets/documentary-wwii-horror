extends Node3D
## Childhood and the occupied village use the same landmarks. A completed
## interaction, never a timer, advances the story. Only the field clock runs
## during a patrol; captions, evidence cards and handwork stop the patrol.
@export var road := false
@export var approach := false
const Sunlight := preload("res://src/rendering/bryansk_light.gd")
const ForwardGround := preload("res://src/rendering/approach79_ground.gd")
const ForwardHand := preload("res://src/ui/approach79_hand.gd")
const ForwardLife := preload("res://src/rendering/approach79_life.gd")
const Recall := preload("res://src/scenes/long_way/remember.gd")
const Ear := preload("res://src/scenes/long_way/echo81.gd")
var ear: Ear
var observation := Recall.new()
var incidents: Node3D
const RoadGround := preload("res://src/rendering/road78_ground.gd")
const RoadHand := preload("res://src/ui/road78_hand.gd")
const RoadLife := preload("res://src/rendering/road78_life.gd")
const ESCORT := {1:[3,6],2:[4,6],3:[1,4],4:[3,5],6:[3,5],7:[2,4]}
const Ground := preload("res://src/rendering/hamlet77.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
const Token := preload("res://src/rendering/tokens77.gd")
const Hand := preload("res://src/ui/handwork77.gd")
const Sheet := preload("res://src/scenes/long_way/panel.gd")
const BOOK := "res://assets/data/hamlet.json"
const AUDIO := "res://assets/audio/sfx/"
const WALK := 3.36
const RUN := 5.24
const LOW := 1.86
const CLOSE := 4.2
const LANES := [[0,1,2,6,5,4],[1,2,3,7,6,5],[4,5,6,10,9,8],[5,6,7,11,10,9]]
var book: Dictionary
var levels: Dictionary
var state: Dictionary
var ep: Dictionary
var current: Dictionary
var mode := ""
var previous := ""
var page_origin := ""
var pause_origin := "field"
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var layer := CanvasLayer.new()
var panel := Sheet.new()
var hand: Control
var landscape: Node3D
var soundscape: Node
var area: Node3D
var actor: Node3D
var actors: Dictionary = {}
var patrols: Array[Dictionary] = []
var scrap: Node3D
var env := Environment.new()
var sun := DirectionalLight3D.new()
var voice := AudioStreamPlayer.new()
var steps := AudioStreamPlayer.new()
var air := AudioStreamPlayer.new()
var effect := AudioStreamPlayer.new()
var near_boot := AudioStreamPlayer3D.new()
var clock := 0.
var walk := .0
var alert := .0
var quiet := 0.
var misses := 0
var held_low := false
var pitch := 0.
var show_target := true
var notice := ""
var notice_left := .0
var raid_time := .0
var next_sound := 0.
var voice_time := 0.
var wait_input := 0.
var clip: Array = []
var field_seconds := 0.
var _turns := 0
var _start := 0
var note_at := 0
var path: Array[Vector3] = []
var partner: Node3D
var partner_walk := .0
const TOGETHER := {2:[0,3],3:[3,5],5:[3,7],8:[3,6],9:[4,6]}


func _ready() -> void:
	get_tree().paused = false
	var data_path := BOOK
	var voice_path := "res://assets/data/way_voice.json"
	if approach:
		data_path = "res://assets/data/approach79.json"
		voice_path = "res://assets/data/approach79_voice.json"
	elif road:
		data_path = "res://assets/data/path78.json"
		voice_path = "res://assets/data/path78_voice.json"
	book = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	levels = JSON.parse_string(FileAccess.get_file_as_string(voice_path))
	state = (GameState.road if road else GameState.way).duplicate(true)
	if approach:
		state = GameState.approach.duplicate(true)
		if state.is_empty() or state.leg>=9:
			state = {"leg":0,"step":0,"seed":randi_range(1,2147483646),"choices":"---------",
				"scraps":"---------","seen":"-------","recall":"---"}
		GameState.approach = state.duplicate(true)
		GameState.act_started(GameState.ACTS[2].scene)
	elif road:
		if state.is_empty() or state.leg>=8:
			state = {"leg":0,"step":0,"seed":randi_range(1,2147483646),"choices":"--------","scraps":"--------"}
		GameState.road = state.duplicate(true)
		GameState.act_started(GameState.ACTS[1].scene)
	elif state.is_empty() or state.leg>=10:
		state = {"leg":0,"step":0,"seed":randi_range(1,2147483646),"choices":"----------","scraps":"----------"}
	GameState.log_scene(self)
	_setup()
	_chapter()


func _setup() -> void:
	add_child(body)
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_snap_length = .4
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .31
	shape.height = 1.5
	collider.shape = shape
	collider.position.y = .76
	body.add_child(collider)
	body.add_child(camera)
	camera.current = true
	camera.near = .06
	camera.far = 370.
	camera.environment = env
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.adjustment_enabled = true
	env.adjustment_brightness = GameState.brightness()
	add_child(sun)
	add_child(layer)
	panel.host = self
	layer.add_child(panel)
	for p in [voice,steps,air,effect,near_boot]:
		add_child(p)
	near_boot.max_distance = 21.
	near_boot.unit_size = 6.
	near_boot.volume_db = -6
	near_boot.stream = load(AUDIO+"step_boot_01.ogg")
	steps.stream = load(AUDIO+"step_player_01.ogg")
	air.finished.connect(air.play)
	air.stream = load(AUDIO+"wind_01.ogg")
	air.play()


func _chapter() -> void:
	if is_instance_valid(hand):
		hand.hide()
		hand.queue_free()
		hand = null
	if area!=null:
		remove_child(area)
		area.queue_free()
	actors.clear()
	patrols.clear()
	actor = null
	scrap = null
	area = Node3D.new()
	add_child(area)
	ep = book.episodes[state.leg]
	_attach_ear(GameState.memories)
	var war: bool = road or state.leg>=3
	var days := Sunlight.WOODS if approach else (Sunlight.ROAD if road else Sunlight.VILLAGE)
	Sunlight.outdoors(env,sun,days,state.leg,GameState.graphics_quality())
	if approach:
		observation.clear()
		incidents = preload("res://src/scenes/long_way/approach_sound.gd").new()
		area.add_child(incidents)
		var place := ForwardGround.new()
		area.add_child(place)
		place.build(ep.zone,state.leg,state.seed)
		soundscape = ForwardLife.new()
		area.add_child(soundscape)
		soundscape.build(ep.zone,state.leg,state.seed)
	elif road:
		var ground := RoadGround.new()
		area.add_child(ground)
		ground.build(ep.zone,state.leg,state.seed)
		soundscape = RoadLife.new()
		area.add_child(soundscape)
		soundscape.build(ep.zone,state.leg,state.seed)
	else:
		var terrain := Ground.new()
		area.add_child(terrain)
		terrain.build(ep.zone,war,int(state.seed)%8000+int(state.leg)*17)
		landscape = preload("res://src/rendering/atmosphere77.gd").new()
		area.add_child(landscape)
		landscape.build(state.leg,state.seed)
		soundscape = preload("res://src/audio/soundscape77.gd").new()
		area.add_child(soundscape)
		soundscape.build(state.leg,ep.zone,state.seed)
	clock = 0.
	raid_time = 0.
	next_sound = 4.
	misses = 0
	held_low = false
	alert = 0.
	notice_left = 0.
	_spawn_cast()
	_spawn_watch()
	_place_scrap()
	_pick_step()
	_rewind()
	_set_mode("intro")
	if state.get("done",false):
		_set_mode("end")
	_start = Time.get_ticks_msec()
	GameState.log_line("%s chapter %d start at %d" % ["approach" if approach else ("road" if road else "way"),state.leg,state.step])


func _attach_ear(facts: Array) -> void:
	ear = Ear.new()
	area.add_child(ear)
	ear.configure(ep,state,facts)


func header() -> String:
	if approach:
		return "АКТ III    /    ОТРЯД    /    %02d"%[state.leg+1]
	if road:
		return "АКТ II    /    ДОРОГА    /    %02d"%[state.leg+1]
	return "ДО ВОЙНЫ    /    %02d"%[state.leg+1] if state.leg<3 else "АКТ I    /    ДЕРЕВНЯ    /    %02d"%[state.leg-2]


static func at(i: int) -> Vector3:
	return Vector3(-78.+52.*(i%4),0.,-60.+60.*floorf(float(i)/4.))


func _resolved(index: int) -> Dictionary:
	var s: Dictionary = ep.steps[index]
	if s.has("other") and state.choices[int(s.condition)]=="1":
		return s.other
	return s


func goal() -> Vector3:
	return at(int(current.place))


func site() -> String:
	return book.sites[ep.zone][int(current.place)]


func dist() -> float:
	var p := body.position
	p.y = .0
	return p.distance_to(goal())


func near_scrap() -> bool:
	return is_instance_valid(scrap) and body.position.distance_to(scrap.position)<3.8


func _spawn_actor(role: String, p: Vector3, id: int) -> Node3D:
	var a: Node3D
	if book.cast.has(role) or role=="guard":
		a = Actor.new()
		var identity := str(ep.speaker) if role=="visitor" and ep.has("speaker") else str(book.cast.get(role,role))
		a.set_meta("costume",[str(ep.period),identity])
		if role=="guard":
			# A change of route or direction must not replace the man on watch.
			var route := "approach" if approach else ("road" if road else "way")
			a.set_meta("watch_post95","lane_guard/%s/%d/%d" % [route,state.leg,id])
	else:
		a = Token.new()
	area.add_child(a)
	a.position = p
	var actual := "mother" if role=="visitor" else ("girl" if role=="little" else role)
	if road and role=="visitor" and ep.has("speaker"):
		actual = "teacher"
		id = 2
	a.call("build",actual,id)
	if role=="little":
		a.scale *= .78
	return a


func _spawn_cast() -> void:
	# Leave future destinations inhabited. A character moving in the story
	# appears only at their first outstanding stop.
	var covered := {}
	for i in range(state.step,ep.steps.size()):
		var s := _resolved(i)
		if covered.has(s.place) or (book.cast.has(s.role) and covered.has(s.role)):
			continue
		if s.has("other") and state.choices[int(s.condition)]=="-":
			continue
		covered[s.place] = true
		covered[s.role] = true
		var p := _spawn_actor(s.role,at(s.place),1 if s.role in ["visitor","little"] else 0)
		p.rotation.y = PI if p.position.z<0 else 0.
		actors[i] = p


func _place_scrap() -> void:
	if state.scraps[state.leg]=="1":
		return
	var sites: Array = range(12)
	sites.erase(int(ep.at))
	for s in ep.steps:
		sites.erase(int(s.place))
		if s.has("other"):
			sites.erase(int(s.other.place))
	var k: int = sites[(int(state.seed)/31+state.leg*11)%sites.size()]
	scrap = _spawn_actor("paper",at(k),2)


func _pick_step() -> void:
	current = _resolved(state.step)
	for old in actors.keys():
		if old < state.step:
			var past := _resolved(old)
			if past.place==current.place or (past.role==current.role and book.cast.has(current.role)):
				actors[old].queue_free()
				actors.erase(old)
	if not actors.has(state.step):
		actors[state.step] = _spawn_actor(current.role,goal(),1 if current.role in ["little","visitor"] else 0)
	actor = actors[state.step]
	if approach and state.leg==4 and state.step==5 and state.choices[4]=="1":
		_note("На бегу гремит жестянка. Переходите на шаг возле поста.",6.)
	if not approach and road and state.leg==4 and state.step==4 and state.choices[4]=="1":
		_note("На бегу посуда звенит. Идите шагом или пригнитесь.",6.)
	_set_partner()
	if _starts_raid():
		raid_time = 20.
		next_sound = 6.
		_cue("shell_fall_01",-6.)
		_note("Над рекой самолёты. Пригнитесь и доберитесь до Вари.",5.)


func _starts_raid() -> bool:
	return not road and state.leg==3 and state.step==2


func _escort() -> Array:
	if approach:
		return Recall.escort(state)
	var escorts := ESCORT if road else TOGETHER
	return escorts.get(state.leg,[])


func _set_partner() -> void:
	partner = null
	partner_walk = 0.
	path.clear()
	var pair := _escort()
	if pair.is_empty():
		return
	if state.step<=pair[0] or state.step>pair[1]:
		return
	var entry := _resolved(pair[0])
	if not book.cast.has(entry.role) or entry.role==current.role:
		return
	# The next speaking stop may have been populated on resume. Only
	# one instance of each companion can follow or wait at a stop.
	for i in actors.keys():
		if i!=pair[0] and _resolved(i).role==entry.role:
			actors[i].queue_free()
			actors.erase(i)
	if not actors.has(pair[0]):
		var last := at(_resolved(state.step-1).place)
		actors[pair[0]] = _spawn_actor(entry.role,last,0)
	partner = actors[pair[0]]
	path.append(body.position)


func _follow(delta: float) -> void:
	if not is_instance_valid(partner):
		return
	var point := body.position
	point.y = .0
	if path.is_empty() or point.distance_to(path.back())>.34:
		path.append(point)
	if partner.position.distance_to(point)>17.:
		partner.position = point+body.basis.z*.9
		path.clear()
	var speed := .0
	if path.size()>5:
		var v: Vector3 = path.front()-partner.position
		if v.length()<.17:
			path.pop_front()
		else:
			speed = minf(5.67,1.54+path.size()*.19)
			partner.rotation.y = lerp_angle(partner.rotation.y,atan2(-v.x,-v.z),minf(delta*9.,1.))
			partner.position = partner.position.move_toward(path.front(),speed*delta)
	partner_walk = move_toward(partner_walk,minf(1.,speed*.48),delta*5.)


func _spawn_watch() -> void:
	if approach and state.leg not in [2,4,5,6,7]:
		return
	if not approach and ((road and state.leg not in [2,4,5,6]) or (not road and (state.leg<4 or state.leg==6))):
		return
	var seed_id: int = (int(state.seed)%701+state.leg*3)
	var count := 2 if state.leg>=7 or road and state.leg==5 else 1
	if approach:
		count = 2 if state.leg in [6,7] else 1
		if state.leg==7 and state.choices[2]=="1":
			seed_id += 1
	elif road and state.leg==6 and state.choices[5]=="1":
		# The station keeper warned the group of the waterside patrol.
		seed_id = 4*(seed_id/4)+2
	for i in count:
		var lane: Array = LANES[(seed_id+i*2)%4].duplicate()
		if (seed_id/4+i)%2==1:
			lane.reverse()
		var start: int = (seed_id/7+i*2)%lane.size()
		var shift := Vector3(1.37,0.,1.24)*(1 if i==0 else -1)
		var g := _spawn_actor("guard",at(lane[start])+shift,i)
		if road and (state.leg==5 or approach and state.leg in [2,6]):
			var lamp := SpotLight3D.new()
			lamp.position = Vector3(.16,1.33,-.44)
			lamp.light_color = Color("ffddac")
			lamp.light_energy = 4.7
			lamp.spot_range = 27.
			lamp.spot_angle = 23.
			lamp.rotation.x = -.17
			lamp.shadow_enabled = GameState.graphics_quality()>0
			g.add_child(lamp)
		patrols.append({"actor":g,"shift":shift,"lane":lane,"index":start,"dir":Vector3.FORWARD,
				"rest":.1,"foot":.2,"speed":1.48+i*.22})
	# Stagger solid screens along the lanes. The central 3 m stay passable.
	for i in 12:
		if i%4==3:
			continue
		var loc := at(i)+Vector3(26.,0.,2.52 if (seed_id+i)%2 else -2.52)
		var shield := _spawn_actor("cover",loc,i%3)
		var solid := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		box.shape.size = Vector3(2.8,1.55,1.2)
		box.position.y = .775
		solid.add_child(box)
		shield.add_child(solid)


func _face(where: Vector3, distance := .0) -> void:
	var v := where-body.position
	if v.length_squared()<.0001:
		return
	body.rotation.y = atan2(-v.x,-v.z)
	pitch = atan2(distance,maxf(.7,v.length()))
	camera.rotation.x = pitch


func _rewind() -> void:
	var here := int(ep.at) if state.step==0 else int(_resolved(state.step-1).place)
	body.position = at(here)+Vector3(1.05,.08,1.0)
	body.velocity = Vector3.ZERO
	camera.position = Vector3.UP*1.37
	camera.fov = GameState.fov()
	_face(goal())
	alert = .0
	quiet = 7.+minf(misses*4.,14.)
	held_low = false
	body.reset_physics_interpolation()


func _note(copy: String, seconds := 3.0) -> void:
	notice = copy
	notice_left = seconds


func _cue(key: String, volume: float) -> void:
	effect.stream = load(AUDIO+key+".ogg")
	effect.volume_db = volume+linear_to_db(GameState.world_volume())
	effect.play()


func _set_mode(to: String) -> void:
	if to == "pause" and mode in ["field", "intro", "end"]:
		pause_origin = mode
	if mode=="listen" and to!="listen":
		ear.release_focus(self)
	mode = to
	wait_input = .14
	panel.cursor = 0
	panel.hit.clear()
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if to=="field" else Input.MOUSE_MODE_VISIBLE
	air.volume_db = (-16. if to=="field" else -23.)+linear_to_db(GameState.world_volume())
	if to!="field":
		steps.stop()
		near_boot.stop()
	if to!="talk":
		voice.stop()
	if to!="field" and to!="talk":
		effect.stop()
	panel.queue_redraw()


func _remember() -> void:
	if approach:
		GameState.approach = state.duplicate(true)
		GameState.remember_approach()
	elif road:
		GameState.road = state.duplicate(true)
		GameState.remember_road()
	else:
		GameState.way = state.duplicate(true)
	GameState.save()
	if not GameState.save_warning().is_empty():
		_note(GameState.save_warning(),6.)


func _talk() -> void:
	held_low = false
	camera.position = Vector3.UP*1.37
	_face(goal(),(-.62 if not book.cast.has(current.role) else (-.48 if current.role=="little" else (-.22 if current.role in ["girl","boy"] else .01))))
	_set_mode("talk")
	for g in patrols:
		if body.position.distance_to(g.actor.position)<6.:
			g.actor.visible = false
	clip = levels[current.clip]
	voice_time = 0.
	voice.stream = load(AUDIO+current.clip+".ogg")
	voice.volume_linear = GameState.world_volume()
	voice.play()


func _finish_step(answer: int) -> void:
	var n: int = state.leg
	if current.has("options"):
		state.choices[n] = str(answer)
	if not current.game.is_empty():
		_set_mode("hand")
		if approach:
			hand = ForwardHand.new()
		else:
			hand = RoadHand.new() if road else Hand.new()
		panel.add_child(hand)
		var roll: int = state.seed%1000000+state.leg*71+state.step
		if current.game=="wagons":
			roll = 4*roll+2*int(state.leg==7)+int(Recall.has_column(state))
		if current.game=="print":
			roll = 2*roll+int(state.choices[6]=="1")
		if current.game=="grain":
			roll = 2*roll+int(state.leg==5)
		if current.game=="bundle":
			roll = 2*roll+int(state.choices[4]=="1")
		if current.game=="light":
			roll = 2*roll+int(state.leg==7)
		hand.build(current.game,roll)
		hand.solved.connect(_crafted.bind(true,hand),CONNECT_ONE_SHOT)
		hand.cancelled.connect(_crafted.bind(false,hand),CONNECT_ONE_SHOT)
		return
	_advance()


func _crafted(done: bool, owner_panel: Control) -> void:
	if owner_panel!=hand or not is_instance_valid(hand):
		return
	hand.hide()
	hand.queue_free()
	hand = null
	if done:
		_advance()
	else:
		_set_mode("field")
		quiet = 5.


func _advance() -> void:
	if state.step==ep.steps.size()-1:
		state.done = true
		ear.record(ep,state)
		_remember()
		_set_mode("end")
		GameState.log_line("%s finished after %.1f s" % [header(),(Time.get_ticks_msec()-_start)*.001])
		return
	state.step += 1
	_pick_step()
	_remember()
	_set_mode("field")
	alert = 0.
	quiet = 5.


func _change(to: int) -> void:
	state.erase("done")
	state.leg = to
	state.step = 0
	_remember()
	if to==book.episodes.size():
		_set_mode("loading")
		if get_tree().change_scene_to_file(GameState.ACTS[2 if approach else (1 if road else 0)].scene)!=OK:
			get_tree().change_scene_to_file(GameState.MENU_SCENE)
	else:
		_chapter()


func _collect() -> void:
	previous = "end" if state.get("done",false) else "field"
	state.scraps[state.leg] = "1"
	scrap.hide()
	scrap.queue_free()
	scrap = null
	_remember()
	_set_mode("scrap")


func raid() -> bool:
	return not road and state.leg==3 and raid_time>0.


func _use() -> void:
	if near_scrap():
		_collect()
		return
	if state.get("done",false):
		_set_mode("end")
		return
	if dist()>=CLOSE:
		_note("Сверьтесь с планом местности. Клавиша M.")
		return
	if raid() and not held_low:
		_note("Пригнитесь, пока слышны самолёты.")
		return
	_talk()


func _caught() -> void:
	misses += 1
	_set_mode("caught")


# The train masks footsteps, never line of sight. Carrying the cookware
# makes a sprint riskier. A low walk is always silent.
func noise_radius() -> float:
	if held_low or Vector2(body.velocity.x,body.velocity.z).length()<4.2:
		return 0.
	if approach:
		if ep.zone=="market" and soundscape.rolling():
			return 0.
		if state.leg in [4,5] and state.choices[4]=="1" and (state.leg==4 and state.step>4 or state.leg==5 and state.step<=1):
			return 18.
		return 12.
	if road and ep.zone=="rail" and soundscape.rolling():
		return 0.
	if road and state.leg==6 and state.step in [5,6]:
		# Soft bank under the willows vs splashing over open shallows.
		return 8. if state.choices[6]=="0" else 16.
	if road and state.leg==4 and state.choices[4]=="1":
		return 19.
	return 12.


func _watch(delta: float) -> void:
	var spotted := .0
	var near := 100.
	for g in patrols:
		var a: Node3D = g.actor
		a.visible = true
		var dest: Vector3 = at(int(g.lane[(g.index+1)%g.lane.size()]))+g.shift
		var to := dest-a.position
		var walking := false
		if g.rest>0.:
			g.rest -= delta
		elif to.length()<.1:
			g.index = (g.index+1)%g.lane.size()
			g.rest = 2.4
		else:
			g.dir = to.normalized()
			a.position = a.position.move_toward(dest,delta*g.speed)
			walking = true
		var offset := body.position-a.position
		var d := offset.length()
		var gaze: Vector3 = g.dir
		g.foot -= delta
		if d<near and g.foot<=0. and walking:
			near = d
			g.foot = .52
			if d<20. and not near_boot.playing:
				near_boot.position = a.position
				near_boot.play()
		if d<29. and quiet<=0.:
			var loud := d<noise_radius()
			if loud or d<3. or gaze.dot(offset.normalized())>.63 and d<(12. if held_low else 27.):
				var ray := PhysicsRayQueryParameters3D.create(a.position+Vector3.UP*1.57,camera.global_position,1)
				if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					spotted = maxf(spotted,clampf(1.4-d*.038,.32,1.)*(.60 if held_low else 1.))
					gaze = gaze.lerp(offset.normalized(),.7)
		a.rotation.y = lerp_angle(a.rotation.y,atan2(-gaze.x,-gaze.z),delta*8.)
		if d<70.:
			a.call("pose",clock,float(walking),0.,alert,camera.global_position)
	var past := alert
	alert = clampf(alert+delta*(spotted*.46 if spotted>0. else -.54),0.,1.)
	if past<.14 and alert>=.14:
		_cue("patrol_ask1",-4.)
	if alert>=1.:
		_caught()


func _ambience(delta: float) -> void:
	next_sound -= delta
	if raid_time>0.:
		raid_time -= delta
		if raid_time<=0.:
			_note("Снова слышно реку.")
	if next_sound>0.:
		return
	_turns += 1
	next_sound = 15.+float((state.seed+_turns*13)%17)
	if raid():
		_cue("shell_fall_01",-8.)
		next_sound = 6.
	elif approach and ep.zone=="school":
		_cue("dog_bark_0%d"%[1+_turns%2],-13.)
	elif approach and ep.zone in ["camp","mill"]:
		_cue("home_forest",-16.)
	elif road and ep.zone=="haven":
		_cue("home_forest",-13.)
	elif road and ep.zone=="rail":
		_cue("engine_far_01",-14.)
	elif state.leg>=8 and _turns%2:
		_cue("engine_far_01",-8.)
	elif state.leg>=4:
		_cue("dog_bark_0%d"%[1+_turns%2],-15.)
	else:
		_cue("home_forest",-9.)


func _walk(delta: float) -> void:
	var move := Input.get_vector("move_left","move_right","move_forward","move_back")
	if not GameState.flag("crouch_toggle"):
		held_low = Input.is_action_pressed("crouch")
	var speed := LOW if held_low else (RUN if Input.is_action_pressed("sprint") else WALK)
	var v := body.basis*Vector3(move.x,0.,move.y)*speed
	var target := goal()
	if body.position.distance_to(target)<1.36:
		var away := body.position-target
		away.y = .0
		if away.dot(v)<0.:
			v = v.slide(away.normalized())
	body.velocity = Vector3(v.x,-1.,v.z)
	body.move_and_slide()
	var dist_walked := body.get_position_delta().length()
	walk += dist_walked
	if walk>1.47:
		walk = fmod(walk,1.47)
		steps.volume_db = (-19. if held_low else (-7. if speed>4. else -11.))+linear_to_db(GameState.world_volume())
		steps.pitch_scale = 1.+.04*sin(clock*7.)
		steps.play()
	var height := .91 if held_low else 1.37
	camera.position.y = move_toward(camera.position.y,height,delta*2.7)
	if dist_walked>.01 and not GameState.flag("reduce_motion"):
		camera.position.y += .021*sin(walk*TAU/1.47)
	if not Input.get_connected_joypads().is_empty():
		var id := Input.get_connected_joypads()[0]
		var stick := Vector2(Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y))
		if stick.length()>.19:
			_look(stick*delta*2.48)


func _look(delta: Vector2) -> void:
	body.rotation.y -= delta.x
	pitch = clampf(pitch+delta.y*(1. if GameState.flag("invert_y") else -1.),-1.26,1.18)
	camera.rotation.x = pitch


## Reduce Motion also applies to the automatic conversation lens.
## Use the configured field of view, not a close-up target, in this mode.
static func conversation_fov(configured: float, distance: float, closeup: float, reduced: bool) -> float:
	return configured if reduced else clampf(closeup / maxf(1., distance), 27., configured)


func _pose(delta: float) -> void:
	var speaking := mode=="talk"
	var strength := .0
	var cue_time := -1.
	if speaking:
		voice_time += delta
		if voice.playing:
			var moment := preload("res://src/rendering/performance84.gd").playback(voice,voice_time)
			var sample := moment*20.
			cue_time = moment
			var item := int(sample)
			if item+1<clip.size():
				strength = lerpf(clip[item],clip[item+1],sample-item)*.01
		var target_fov := conversation_fov(GameState.fov(), dist(), 91. if book.cast.has(current.role) else 112., GameState.flag("reduce_motion"))
		camera.fov = target_fov if GameState.flag("reduce_motion") else move_toward(camera.fov, target_fov, delta*58.)
	else:
		camera.fov = GameState.fov() if GameState.flag("reduce_motion") else move_toward(camera.fov,GameState.fov(),delta*85.)
	for k in actors:
		var obj: Node3D = actors[k]
		var d := body.position.distance_to(obj.position)
		if obj is Actor:
			# Walking companions can pass behind the player's shoulder.
			# Keep the lens clear of nearby faces during a close-up.
			obj.visible = d>.82 and (not speaking or obj==actor or d>2.1)
		if d>57.:
			continue
		if d<11. and d>.25 and (obj!=partner or partner_walk<.2):
			var look := obj.position - body.position
			obj.rotation.y = lerp_angle(obj.rotation.y,atan2(look.x,look.z),minf(1.,delta*5.5))
		if obj is Actor:
			var line_id := str(current.clip) if obj==actor and cue_time>=0. else ""
			var jaw: float = obj.pronounce(line_id,cue_time,strength if obj==actor else .0)
			obj.pose(clock,partner_walk if obj==partner and not speaking else 0.,jaw,maxf(alert,.49 if road or state.leg>=3 else .01),camera.global_position)


func _physics_process(delta: float) -> void:
	wait_input = maxf(.0,wait_input-delta)
	ear.tick(self,delta)
	if approach:
		incidents.tick(self,delta)
	if road:
		soundscape.pose(clock,camera.global_position,mode=="field")
	elif is_instance_valid(soundscape):
		soundscape.pose(clock,camera.global_position,raid_time,mode=="field")
	if mode not in ["field","talk"]:
		return
	clock += delta
	if not road:
		landscape.pose(clock,camera.global_position,raid_time)
	if mode=="field":
		field_seconds += delta
		quiet = maxf(.0,quiet-delta)
		notice_left = maxf(.0,notice_left-delta)
		_walk(delta)
		if approach:
			observation.observe(self,delta)
		_follow(delta)
		_ambience(delta)
		_watch(delta)
	_pose(delta)
	panel.queue_redraw()


func echo_line() -> String:
	if approach:
		return Recall.echo(state,GameState.memories)
	if road:
		if state.leg==2 and state.step==3:
			if "way_beats" in GameState.memories:
				return "Два коротких. Дядя Федя так мне из-за дерева ответил."
			if "way_board" in GameState.memories:
				return "Я вспомнил, как по воде шёл наш стук. Долгий, а за ним короткий."
		if state.leg==5 and state.step==3 and state.scraps[2]=="1":
			return "Полбилета до сих пор у меня. А состав уже другой."
		if state.leg==7 and state.step==0:
			return "Надо было сильнее выжать рукава." if state.choices[6]=="0" else "Я вытряс из ботинка белый песок с косы."
		return ""
	if state.leg==9 and state.step==2 and state.choices[1]!="-":
		return "Я узнал на крыше сучок с Фединой дощечки." if state.choices[1]=="0" else "На крыше всё ещё полбуквы от ящика."
	if state.leg==6 and state.step==3 and state.choices[0]!="-":
		return "Я вспомнил тот день, когда мы с Варей таскали воду." if state.choices[0]=="1" else "Такую бумагу я раньше по дворам разносил."
	if state.leg==8 and state.step==3 and state.scraps[1]=="1":
		return "Я всё собирался написать Варе что-нибудь на той чистой странице."
	return ""


func card_title() -> String:
	match mode:
		"recall": return "Если закрыть глаза"
		"confirm": return "Перейти дальше?"
		"notes": return book.episodes[note_at].note[0]
		"caught": return "Слишком близко"
		"scrap": return ep.note[0]
		"end": return "В тетради Коли"
	return ep.title


func card_text() -> String:
	match mode:
		"recall": return Recall.prompt(state)
		"scrap": return ep.note[1]
		"notes": return str(book.episodes[note_at].period)+"\n\n"+str(book.episodes[note_at].note[1])
		"confirm":
			if approach:
				return "Перейти к заданию в гарнизоне 14 октября? Сохранится всё, что Коля уже успел сделать. Вернуться к пропущенным главам можно при новом прохождении."
			if road:
				return "Сразу выйти к ночной дороге и минному полю? Коля запомнит уже сделанный выбор. Вернуться к этим главам можно при новом прохождении."
			return ("Перейти к лету 1941 года? Уже сделанные выборы сохранятся." if state.leg<3
				else "Перейти к обыску в избе? Пройденные главы останутся в памяти Коли. К пропущенным можно будет вернуться при новом прохождении.")
		"caught": return "Я услышал, как он окликнул второго.\n\nВернитесь к предыдущему месту. Рядом с обходом идите пригнувшись. Переждите за забором или за ящиками. На карте видны часовые."
		"end":
			var next: String = book.episodes[state.leg+1].title if state.leg+1<book.episodes.size() else ("Задание в гарнизоне" if approach else ("Ночная дорога" if road else "Обыск в избе"))
			var remembered: String = ep.after[int(state.choices[state.leg])]
			if ear.answer>=0:
				remembered += "\n\n"+ear.summary()
			return remembered+"\n\nДальше  ·  "+next
	var msg := "Сохранено у последнего действия.   Находки  %d / %d"%[state.scraps.count("1"),book.episodes.size()]
	if not GameState.save_warning().is_empty():
		msg = GameState.save_warning()
	return msg+"\n\nЗадача     "+str(current.prompt)+"\nМесто       "+site()


func map_legend() -> String:
	if patrols.is_empty():
		return "Линии    ·    тропинки"
	return "Красный сектор    ·    взгляд" if road else "Красная точка    ·    обход"


func buttons() -> Array:
	match mode:
		"listen": return ear.buttons()
		"map": return ["Вернуться","Историческая справка","Мои записи"]
		"notes": return ["Вернуться к карте","Следующая запись"]
		"history": return ["Вернуться","Открыть публикацию  ↗"]
		"intro": return ["Начать" if state.step==0 else "Продолжить","На чём основана глава"]
		"pause": return ["Продолжить","План местности","Историческая справка",
			"Скрыть указатель" if show_target else "Показывать указатель",
			"К заданию 14 октября" if approach else ("К ночной дороге" if road else ("Пропустить пролог" if state.leg<3 else "Сразу к обыску")),"В главное меню"]
		"confirm": return ["Остаться","Пропустить"]
		"caught": return ["Попробовать снова","В главное меню"]
		"recall": return Recall.answers(state)
		"end":
			var choices := ["К командиру" if approach and state.leg==8 else "Следующая глава",
				"Остаться и поискать" if scrap!=null else "Перечитать запись","Историческая справка"]
			if approach and state.leg in [2,5,8]:
				choices.append("Вспомнить подробность" if state.recall[state.leg/3]=="-" else "Что запомнил Коля")
			return choices
		"talk": return current.get("options",["Дальше"])
		"scrap": return ["Закрыть тетрадь"]
	return []


func _history() -> void:
	page_origin = mode
	_set_mode("history")


func _activate(id: int) -> void:
	if mode=="hand" or mode=="loading":
		return
	match mode:
		"listen": ear.choose(self,id)
		"intro":
			if id==1:
				_history()
			else:
				_set_mode("field")
				if _starts_raid():
					_cue("shell_fall_01",-7.)
				if approach and state.leg in [2,7] and state.step<=3:
					_note("Северная дорога. Задержите взгляд на каждой кабине, чтобы запомнить номера.",7.)
				elif not approach and road and state.leg==6 and state.choices[5]=="1":
					_note("Сторожиха предупредила об обходе на юге. Сверьтесь с картой.",7.)
				elif road and ep.zone=="rail":
					_note("Под грохот поезда часовой не слышит бега, но видит вас.",7.)
				elif state.leg==4 and state.step==0:
					_note("Если услышите окрик, за укрытие. Патруль виден на карте.",6.)
		"history":
			if id==0:
				_set_mode(page_origin)
			elif not Player.is_scripted_run():
				var url := str(book.sources[ep.source][1])
				if url.begins_with("https://"):
					OS.shell_open(url)
		"talk": _finish_step(id)
		"scrap": _set_mode(previous if previous=="end" else "field")
		"recall":
			if id==2 or state.recall[state.leg/3]!="-":
				_set_mode("end")
			else:
				state.recall[state.leg/3] = "1" if id==Recall.correct(state) else "0"
				if not state.has("question_set"):
					state.question_set = "---"
				state.question_set[state.leg/3] = "+"
				_remember()
				_set_mode("recall")
		"end":
			if id==0:
				_change(state.leg+1)
			elif id==3 and approach and state.leg in [2,5,8]:
				_set_mode("recall")
			elif id==2:
				_history()
			elif scrap==null:
				previous = "end"
				_set_mode("scrap")
			else:
				_set_mode("field")
		"map":
			if id==0:
				_set_mode("field")
			elif id==1:
				_history()
			elif state.scraps.contains("1"):
				note_at = state.scraps.find("1")
				_set_mode("notes")
			else:
				_set_mode("field")
				_note("Рукописные заметки отмечены на плане вопросительным знаком.",5.)
		"notes":
			if id==0:
				_set_mode("map")
			else:
				note_at = state.scraps.find("1",note_at+1)
				if note_at<0:
					note_at = state.scraps.find("1")
				panel.queue_redraw()
		"pause":
			match id:
				0: _set_mode(pause_origin)
				1: _set_mode("map")
				2: _history()
				3:
					show_target = not show_target
					_set_mode("field")
				4: _set_mode("confirm")
				5: _leave()
		"confirm":
			if id==0:
				_set_mode("pause")
			else:
				_change(book.episodes.size() if road else (3 if state.leg<3 else 10))
		"caught":
			if id==0:
				_rewind()
				_set_mode("field")
			else:
				_leave()


func _leave() -> void:
	_remember()
	_set_mode("loading")
	get_tree().change_scene_to_file(GameState.MENU_SCENE)


func _back() -> void:
	match mode:
		"listen": _set_mode("field")
		"map","notes","scrap","history","confirm","caught": _activate(0)
		"field","intro": _set_mode("pause")
		"talk": _set_mode("field")
		"pause": _set_mode(pause_origin)
		"end": _set_mode("pause")
		"recall": _set_mode("end")


func _input(e: InputEvent) -> void:
	if mode in ["hand","loading",""]:
		return
	if e is InputEventMouseMotion:
		if mode=="field":
			_look(e.relative*.0022*GameState.mouse_factor())
		else:
			var over := panel.button_at(panel.get_local_mouse_position())
			if over>=0 and panel.cursor!=over:
				panel.cursor = over
				panel.queue_redraw()
		return
	if e is InputEventKey and e.echo:
		return
	if not e.is_pressed() or wait_input>0.:
		return
	var pad := e is InputEventJoypadButton
	var map_button: bool = (e is InputEventKey and (e.physical_keycode==KEY_M or e.keycode==KEY_TAB)) or (pad and e.button_index==JOY_BUTTON_Y)
	if e.is_action_pressed("ui_cancel") or (pad and e.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]):
		_back()
	elif map_button and mode in ["field","map"]:
		_set_mode("map" if mode=="field" else "field")
	elif mode=="field":
		if (e.is_action_pressed("hold_breath") or (pad and e.button_index==JOY_BUTTON_X)) and ear.available(self):
			ear.enter(self)
		elif e.is_action_pressed("interact") or (pad and e.button_index==JOY_BUTTON_A):
			_use()
		elif e.is_action_pressed("crouch") and GameState.flag("crouch_toggle"):
			held_low = not held_low
		else:
			return
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		var id := panel.button_at(panel.get_local_mouse_position())
		if id>=0:
			_activate(id)
	elif e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down"):
		panel.cursor = wrapi(panel.cursor+(-1 if e.is_action_pressed("ui_up") else 1),0,buttons().size())
		panel.queue_redraw()
	elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact") or (pad and e.button_index==JOY_BUTTON_A):
		_activate(panel.cursor)
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode=="field" and not Player.is_scripted_run():
		_set_mode("pause")
