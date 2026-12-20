extends Node3D
## Once per visit to the checkpoint. The two real sentries keep ownership
## of perception, suspicion, collisions, the gate and the story throughout.
const Man := preload("res://src/rendering/relief_man.gd")
const Road := preload("res://src/rendering/relief_route.gd")
const Voice := preload("res://src/rendering/relief_voice.gd")
const Room := preload("res://src/rendering/quarters.gd")
const Street := preload("res://src/rendering/garrison_street.gd")
const EXIT := [4.94,3.55]
const INSPECT := [11.18,12.31]
const LINES := [14.86,15.77,17.74,19.04]
const LEAVE := [16.92,20.87]
const WALK := 1.64
const END := 44.12
var men: Array[Man] = []
var posts: Array[Enemy] = []
var clock := 0.0
var started := false
var handed: Array[bool] = [false,false]
var _layers := [{},{}]
var _walk_in: Array[Road] = []
var _walk_out: Array[Road] = []
var _level: LevelBase
var _street: Street
var _room: Room
var _before := 0.0
var _interrupted := false


func build(level: LevelBase, room: Room) -> void:
	_level = level
	_street = level.get_node("GarrisonStreet")
	_room = room
	for j in 2:
		posts.append(level.get_node("SentryLeft" if j == 0 else "SentryRight"))
		_walk_in.append(Road.new(Road.from_room(j)))
		_walk_out.append(Road.new(Road.to_kitchen(j)))
	for i in 4:
		var man := Man.new(i%2,i<2)
		man.name = ["NewSoldier","NewGendarme","OldSoldier","OldGendarme"][i]
		add_child(man)
		men.append(man)
	reset()


func silence() -> void:
	for man in men:
		man.silence()


func reset() -> void:
	if started and clock < 7.6:
		_room.reset()
	started = false
	clock = 0.0
	_before = 0.0
	_interrupted = false
	_street.posts.relieving = false
	for j in 2:
		_restore(j)
		if handed[j]:
			Man.dress_post(posts[j],j,false)
			handed[j] = false
		men[j].position = _walk_in[j].sample(0)
		men[j].reset_pose(-PI/2)
		men[j+2].position = _walk_out[j].sample(0)
		men[j+2].reset_pose(PI)
	for man in men:
		man.hide()
	hide()


# Do not hide, move, reparent or stop Enemy. Its mesh visibility also
# supplies the sampled sight points. Only switch the camera layers while
# the matching outgoing uniform takes the first step away from the post.
func _substitute(j: int) -> void:
	if not _layers[j].is_empty():
		return
	var guard := posts[j]
	var parts: Array[Node] = [guard.visual,guard.gait.rifle,guard.gait.kit]
	if guard.has_node("Chthonic"):
		parts.append(guard.get_node("Chthonic"))
	for node in parts:
		for mesh: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false):
			_layers[j][mesh] = mesh.layers
			mesh.layers = 0


func _restore(j: int) -> void:
	for mesh: GeometryInstance3D in _layers[j]:
		if is_instance_valid(mesh):
			mesh.layers = _layers[j][mesh]
	_layers[j].clear()


func _can_relieve() -> bool:
	if Stealth.staring or not _level.get_node("Overlay/Subtitle").text.is_empty():
		return false
	for j in 2:
		var man := posts[j]
		if handed[j]:
			continue
		if not man.gait.at_rest(true) or man.gait.idle.action != &"" or not man.hold_position \
				or man.global_position.distance_squared_to(man._post.origin) > 0.01:
			return false
	return true


# Give way before reaching the boy. If he steps into the column he can
# walk out in either direction without being pushed or raising suspicion.
func _blocked(ear: Vector3) -> bool:
	for j in 2:
		var arriving: bool = clock < LEAVE[j]
		var road := _walk_in[j] if arriving else _walk_out[j]
		var t: float = clock-(EXIT[j] if arriving else LEAVE[j])
		if t < -0.18 or t > road.length/WALK+0.32:
			continue
		var distance := _distance(t,road.length)
		var ahead := ear.distance_squared_to(road.sample(distance+0.50))
		if ahead < 0.74*0.74 and ahead < ear.distance_squared_to(road.sample(distance)):
			return true
	return false


func owns_door() -> bool:
	return started and clock < 7.6


func advance(dt: float, ear: Vector3, alert: float) -> void:
	if _level.guide_stage() != "GARRISON" or _level._ending:
		if started:
			reset()
		return
	if not started:
		if absf(ear.x) > 10 or ear.z > -45.8 or ear.z < -58.6 or alert >= 0:
			return
		# Let a window or doorway already in use finish its short visit.
		if _room.elapsed > 0.0 and _room.elapsed < 9.06:
			return
		started = true
		show()
	# Existing chatter and rain gestures finish first. A document, genuine
	# suspicion, an alert or gunfire always has priority.
	var exchange: bool = clock >= 10.1 and not handed[1]
	_street.posts.relieving = exchange
	var waiting := exchange and not _can_relieve()
	var paused := alert >= 0 or waiting
	if paused and not _interrupted:
		silence()
	_interrupted = paused
	_before = clock
	if not paused and not (_level.player.is_physics_processing() and _blocked(ear)):
		clock = minf(END,clock+minf(0.10,dt))
	if clock < 7.6 and alert < 0:
		_room.depart(clock)
	for j in 2:
		var since: float = clock-LEAVE[j]
		if not handed[j] and since >= 1.89:
			Man.dress_post(posts[j],j,true)
			handed[j] = true
			men[j].silence()
			men[j].hide()
		var replacing: bool = clock >= INSPECT[j]-0.29 and not handed[j] and not paused
		# While the boy sees a creature it keeps the post and speaks from
		# there. Only the outgoing soldier stepping away becomes human.
		var feared := replacing and since < 0 and not posts[j]._covered.is_empty()
		if replacing and not feared:
			_substitute(j)
		else:
			_restore(j)
		if not handed[j]:
			_arrive(j,dt,since,alert)
		if feared:
			men[j+2].hide()
			_say(2*j,men[j+2])
		elif replacing or handed[j]:
			_depart(j,dt,since,alert)
		else:
			men[j+2].hide()
	if handed[1]:
		_street.posts.relieving = false


func _say(index: int, man: Man) -> float:
	var line: String = Voice.KEYS[index]
	var cue: float = LINES[index]
	if _interrupted:
		return 0.0
	if _before < cue and clock >= cue:
		Sfx.play_at(line,man._head.global_position,1.0,man)
	return 0.56*Voice.mouth(line,clock-cue)


# Constant speed over the long central part. Only the first and last
# 0.32 s accelerate or brake, independently of the length of the route.
static func _distance(t: float, length: float) -> float:
	var age := clampf(t,0.0,length/WALK+0.32)
	var tail := maxf(0.0,age-length/WALK)
	var lead := maxf(0.0,0.32-age)
	return clampf(WALK*(age-0.16+(lead*lead-tail*tail)/0.64),0,length)


static func _duck(alert: float) -> float:
	var bend := smoothstep(0.74,1.10,alert)*(1.0-smoothstep(9.74,11.52,alert))
	var blast := smoothstep(5.14,5.32,alert)*(1.0-smoothstep(5.97,6.55,alert))
	return 0.54*bend+0.46*blast


func _arrive(j: int, dt: float, since: float, alert: float) -> void:
	var man := men[j]
	if clock < EXIT[j]:
		return
	man.show()
	var road := _walk_in[j]
	var d := _distance(clock-EXIT[j],road.length)
	var mark := road.sample(d)
	var face := 1.68 if j == 0 else -1.68
	var yaw := lerp_angle(road.yaw,face,smoothstep(road.length-0.46,road.length,d))
	var age: float = clock-INSPECT[j]
	var inspecting := age >= 0 and age < 3.42
	var gaze := Vector2(0,-0.052)
	if not inspecting:
		var follow := smoothstep(-0.2,0.6,since)*(1.0-smoothstep(0.87,1.55,since))
		gaze.x = (-0.65 if j == 0 else 0.65)*follow
	# The outgoing man clears the corner before his replacement turns
	# down the lane. The final bearing matches the existing post exactly.
	var step := smoothstep(0.46,1.62,since)
	man.position = mark.lerp(posts[j]._post.origin,step)
	yaw = lerp_angle(yaw,PI,smoothstep(1.09,1.66,since))
	if _interrupted and since > 0.0:
		man.position = mark
	var voice := _say(2*j+1,man)
	man.pose(dt,yaw,gaze,voice,age if inspecting and not _interrupted else -1.0,_duck(alert))


func _depart(j: int, dt: float, since: float, alert: float) -> void:
	var man := men[j+2]
	var road := _walk_out[j]
	var d := _distance(since,road.length)
	man.position = road.sample(d)
	if not man.visible:
		man.reset_pose(PI)
		man.show()
	var face := -1.46 if j == 0 else 1.46
	var look := Vector2(0.0,-0.06)
	var toward := smoothstep(INSPECT[j]-0.24,INSPECT[j]+0.52,clock)
	var yaw := lerp_angle(PI,face,toward)
	yaw = lerp_angle(yaw,road.yaw,smoothstep(-0.39,0.18,since))
	look.y -= 0.24*smoothstep(0.0,0.74,clock-INSPECT[j])*(1.0-smoothstep(2.84,3.77,clock-INSPECT[j]))
	if since > 1.0:
		var stop := smoothstep(road.length-0.87,road.length,d)
		yaw = lerp_angle(yaw,0.44 if j==0 else -0.22,stop)
		look.x = stop*(0.2*sin(1.73*man._blink) + (0.32 if j==0 else -0.32))
		# Escape the diners' path before their dash up the same alley.
		if alert>=0 and man.position.z < -73.56:
			var cover := Vector3(14.86 if j==0 else 13.66,0,-76.47)
			var hurry := smoothstep(0.77,1.98,alert)*(1.0-smoothstep(11.98,14.61,alert))
			# Round the corner before moving sideways under the awning.
			var turn := Vector3(man.position.x,0,cover.z)
			var split := clampf(man.position.distance_to(turn)/man.position.distance_to(cover),0.18,0.64)
			var heading := atan2(0,man.position.z-cover.z) if hurry<split else -PI/2
			if alert > 11.6:
				heading += PI
			yaw = lerp_angle(yaw,heading,smoothstep(0,0.24,hurry)*(1.0-smoothstep(0.75,1.0,hurry)))
			man.position = man.position.lerp(turn,minf(1.0,hurry/split))
			man.position = man.position.lerp(cover,maxf(0.0,(hurry-split)/(1.0-split)))
	man.pose(dt,yaw,look,_say(2*j,man),-1.0,_duck(alert))
