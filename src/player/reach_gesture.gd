extends Node3D
## Cosmetic rig in camera space. Only listens to accepted actions. It never
## changes the viewpoint, interaction ray, inventory, clocks or gameplay.
## All meshes are made on demand. No processing between gestures.

enum Action { PICKUP, OPEN_LATCH, CLOSE_LATCH, EAT, BIND, CRAWL, OFFER }

const SECONDS := 0.62

var _boy: Player
var _right: HandRig
var _left: HandRig
var _mirror: Node3D
var _gauze: MeshInstance3D
var _gap: WireGap
var _from_side := 1.0
var _props := {}
var _carried: Node3D
var _age := 0.0
var _action := Action.PICKUP


func attach(boy: Player) -> void:
	_boy = boy
	name = "ReachGesture"
	visible = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	boy.camera.add_child(self)
	set_process(false)
	var level := boy.get_parent()
	for target in level.find_children("*", "Interactable", true, false):
		_watch(target)
	get_tree().node_added.connect(_watch)
	boy.binding_started.connect(_bind_arm)
	if boy.hunger != null:
		boy.hunger.ate.connect(_eat)
	boy.archive_ui.opened.connect(_stop)
	GameState.settings_changed.connect(_refresh)


func _watch(node: Node) -> void:
	if not node is Interactable or node is HideSpot:
		return
	if not is_inside_tree() or not _boy.get_parent().is_ancestor_of(node):
		return
	var target := node as Interactable
	if target is WireGap:
		# WireGap emits before setting the crawling flag. Wait until it has
		# accepted the player and placed the movement tween.
		var crossing := _under_wire.bind(target)
		if not target.interacted.is_connected(crossing):
			target.interacted.connect(crossing, CONNECT_DEFERRED)
		return
	if not target is Pickup and target.visual_id != "door_latch":
		return
	var callback := _reach.bind(target)
	if not target.interacted.is_connected(callback):
		target.interacted.connect(callback)


func _refresh() -> void:
	if is_processing() and GameState.flag("reduce_motion"):
		_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_processing():
		hide()
	elif what == NOTIFICATION_UNPAUSED and is_processing():
		if _blocked(_action):
			_stop()
		else:
			show()


func _blocked(action: Action) -> bool:
	if GameState.flag("reduce_motion") or _boy.is_hidden or _boy.is_seated or _boy.seized \
			or _boy.archive_ui.is_open:
		return true
	if action == Action.CRAWL:
		return not _boy.crawling or _boy.satchel.is_open
	if _boy.crawling:
		return true
	if action == Action.BIND:
		return _boy.satchel.is_open or _boy.wound == null or not _boy.wound.is_binding()
	return _boy.busy() or (_boy.satchel.is_open and action != Action.EAT)


func _reach(actor: Node, target: Interactable) -> void:
	if actor != _boy or visible:
		return
	var pickup := target as Pickup
	var action := Action.PICKUP
	var item_id := ""
	if pickup != null:
		# Documents go straight to the reader. Never hold up the archive.
		if pickup.item == null or not pickup.item.document_id.is_empty():
			return
		item_id = pickup.item.id
	else:
		var door := target.get_parent() as IzbaDoor
		if door == null or door.latch != target:
			return
		# The door's listener runs first and has already toggled is_open.
		action = Action.OPEN_LATCH if door.is_open else Action.CLOSE_LATCH
	var ray := _boy.interact_ray
	if ray.get_collider() == target:
		_begin(action, -_boy.camera.to_local(ray.get_collision_point()).z, item_id)


func offer_bread() -> void:
	_begin(Action.OFFER, .54, "bread")


func _eat() -> void:
	if _boy.satchel.is_open and not _blocked(Action.EAT):
		_begin(Action.EAT, 0.36, "bread")


func _bind_arm() -> void:
	_begin(Action.BIND, 0.46)


func _under_wire(actor: Node, gap: WireGap) -> void:
	if actor != _boy or not is_instance_valid(gap) or not gap.busy or _blocked(Action.CRAWL):
		return
	_gap = gap
	_from_side = gap.side_of(_boy.global_position)
	_begin(Action.CRAWL, 0.54)


func _begin(action: Action, depth: float, item_id := "") -> void:
	if _blocked(action) or depth < 0.16:
		return
	_stop()
	if _right == null:
		_right = HandRig.new()
		_right.mount(self)
	_action = action
	_age = 0.0
	scale = Vector3.ONE * minf(1.0, depth / 0.54)
	if action == Action.BIND or action == Action.CRAWL:
		if _mirror == null:
			_build_left()
		_mirror.show()
		_gauze.hide()
	elif item_id in ["bread", "bandage"]:
		_carried = _prop(item_id)
		if _carried != null:
			var width := 0.076 if item_id == "bandage" else 0.114
			if action == Action.EAT:
				width = 0.052
			_carried.scale = Vector3.ONE * width
			_carried.position = Vector3(-0.005, -0.035, -0.073)
	_pose(0.0)
	visible = not get_tree().paused
	set_process(true)


func _stop() -> void:
	hide()
	set_process(false)
	if _mirror != null:
		_mirror.hide()
	if _carried != null:
		_carried.hide()
		_carried = null


func _process(delta: float) -> void:
	if _blocked(_action):
		_stop()
		return
	if _action == Action.BIND:
		# A pause or an interrupted binding cannot desynchronise the hands.
		_pose(clampf(1.0 - _boy.wound.binding / Wound.BIND_TIME, 0.0, 1.0))
		return
	if _action == Action.CRAWL:
		if not is_instance_valid(_gap) or not _gap.busy:
			_stop()
			return
		var along := _from_side * _gap.to_local(_boy.global_position).z
		_pose(clampf((1.0 - along / WireGap.REACH) * 0.5, 0.0, 1.0))
		return
	_age += delta
	if _age >= SECONDS:
		_stop()
		return
	_pose(_age / SECONDS)


## Momentary deceleration after braking the wrist or shedding the
## carried mass. A soft onset joins the unperturbed motion at rest.
static func _release108(seconds: float) -> float:
	if seconds<=.0 or seconds>=.3: return .0
	return exp(-15.*seconds)*sin(44.*seconds)*smoothstep(.0,.015,seconds) \
			*(1.-smoothstep(.215,.30,seconds))


func _pose(t: float) -> void:
	if _action == Action.CRAWL:
		_crawl(t)
		return
	var wrist := _right.wrist
	# Leave the horizon clear under the narrow panic FOV as well.
	var fit := minf(1.0, tan(deg_to_rad(_boy.camera.fov) * 0.5) / tan(deg_to_rad(30.0)))
	if _action == Action.BIND:
		_wrap(t, fit)
		return
	var reach := smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(0.48, 1.0, t))
	var grip := smoothstep(0.31, 0.56, t) * (1.0 - smoothstep(0.73, 1.0, t))
	# Sample the gesture clock directly, including seeks and paused
	# frames. The index leads extension, the little finger leads flexion.
	var fingers := Vector4.ZERO
	for d in 4:
		var delay := .016*d
		var extend := smoothstep(.02+delay,.37+delay,t)*(1.-smoothstep(.53,1.,t))
		var close := smoothstep(.35-delay,.59-delay,t)*(1.-smoothstep(.72+delay,.985,t))
		fingers[d]=(.22+.026*d)*(1.-extend)+(.51+.055*d)*close
	var thumb := .18+.61*smoothstep(.36,.58,t)*(1.-smoothstep(.738,.992,t))
	var end := Vector3(0.072, -0.075 * fit, -0.33)
	var turn := 0.0
	if _action == Action.OPEN_LATCH or _action == Action.CLOSE_LATCH:
		# Index finger catches, wrist rotates, then opens before retreating.
		var sign_turn := 1.0 if _action == Action.OPEN_LATCH else -1.0
		turn = sign_turn * grip
		end += Vector3(0.036 * turn, 0.025 * grip, -0.016 * turn)
		var hook := smoothstep(0.25, 0.42, t) * (1.0 - smoothstep(0.55, 0.82, t))
		fingers = Vector4(0.05 + 0.73 * hook, 0.34 + 0.14 * grip, 0.45, 0.53)
		thumb = 0.29 + 0.31 * grip
	elif _action == Action.OFFER:
		# Release at the top of the underarm sweep.
		reach = smoothstep(.03, .44, t) * (1. - smoothstep(.51, .99, t))
		end = Vector3(.105, -.054 * fit, -.353)
		fingers=Vector4(.79,.84,.88,.91)
		for d in 4:
			fingers[d]*=1.-smoothstep(.268+.014*d,.434+.015*d,t)
		thumb = .84 - .76 * smoothstep(.29, .49, t)
		turn = -2.37
	elif _action == Action.EAT:
		# A small piece, carried up from the bag to just below the mouth.
		end = Vector3(0.048, -0.109 * fit, -0.156)
		fingers = Vector4(0.66, 0.73, 0.79, 0.84) * (1.0 - 0.58 * smoothstep(0.42, 0.72, t))
		thumb = 0.86 - 0.5 * smoothstep(0.41, 0.67, t)
	# Positional drag is smaller than angular drag. Items are children
	# of the wrist, so the load and all five digits move as one unit.
	# Contact times, camera and the player's interaction ray stay fixed.
	var offering := _action==Action.OFFER
	var loaded := _carried!=null
	var begin := .03 if offering else .0
	var brake := .44 if offering else .38
	var back := .51 if offering else .48
	var finish := .99 if offering else 1.
	var weight := .013 if loaded else .008
	var trailing := HandRig.lag108(t*SECONDS,begin*SECONDS,brake*SECONDS,weight)
	trailing*=1.-HandRig.lag108(t*SECONDS,back*SECONDS,finish*SECONDS,weight*.83)
	var lag := reach-trailing
	var stopping := _release108((t-brake)*SECONDS)
	var unloading := _release108((t-.42)*SECONDS) if loaded and _action in [Action.EAT,Action.OFFER] else .0
	var latch := _action in [Action.OPEN_LATCH,Action.CLOSE_LATCH]
	var free := 1.-grip if latch else 1.
	var arc := sin(PI * reach)
	wrist.position = Vector3(0.18, -0.39, -0.11).lerp(end, reach-.21*lag*free)
	wrist.position += Vector3(0.024 * arc, 0.026 * arc, 0.023 * grip)
	wrist.position+=free*(Vector3(-.001,.002,-.004)*stopping+Vector3(.0,.005,.001)*unloading)
	wrist.rotation_degrees = Vector3(-12.0 + 40.0 * reach - 7.0 * grip,
			13.0 + 10.0 * reach, 24.0 - 20.0 * reach + 9.0 * grip + 33.0 * turn)
	if _action == Action.EAT:
		wrist.rotation_degrees += Vector3(37.0, 0.0, -31.0) * reach
	var settle := sin(TAU*reach)*arc
	wrist.rotate_object_local(Vector3.RIGHT,.045*settle)
	wrist.rotate_object_local(Vector3.FORWARD,-.061*arc+.054*settle)
	wrist.rotate_object_local(Vector3.RIGHT,free*(-.395*lag+.061*stopping+.087*unloading))
	wrist.rotate_object_local(Vector3.FORWARD,free*(.204*lag-.03*stopping+.028*unloading))
	var bite := .0
	if _action==Action.EAT:
		# The bread must leave the visible frame at the lips. Follow the
		# camera-space lower face under the same cosmetic scale as the rig.
		bite=smoothstep(.198,.417,t)*(1.-smoothstep(.464,.73,t))
		var bow := Basis.from_euler(Vector3(103.,20.,-25.)*(PI/180.))
		wrist.basis=wrist.basis.slerp(bow,bite)
		wrist.position=wrist.position.lerp(Vector3(.025,-.186,-.082),bite)
	_right.aim_sleeve(Vector3(0.245+.017*arc, -0.405+.021*grip, -0.058))
	_right.pose(fingers, thumb, 0.64)
	if _action in [Action.OPEN_LATCH,Action.CLOSE_LATCH]:
		var hook := wrist.get_bone_global_pose(3)*Vector3(.0,-.013,-.009)
		_right.touch_axis(hook,wrist.get_bone_global_pose(3).basis.x,.006,grip)
	if _carried != null:
		var outgoing := _action in [Action.EAT,Action.OFFER]
		_carried.visible = t < 0.42 if outgoing else t >= 0.32
		if _carried.visible:
			var amount := 1.-smoothstep(.325,.451,t) if outgoing else smoothstep(.23,.481,t)
			_cup_item(_carried,amount)
	if bite>.0:
		var mouth := wrist.transform.affine_inverse()
		_right.touch_body109(mouth*Vector3(.0,-.091,.006),Vector3(.057,.044,.066),
				bite,false,mouth.basis)


func _cup_item(item: Node3D, amount: float) -> void:
	var roll := item.name==&"Held_bandage"
	var width := item.scale.x
	var reach := .5*width
	# Imported bread is a low oval, rolled gauze a cylinder along X.
	var section := Vector2.ONE*(.375*width) if roll else Vector2(.22222,.33333)*width
	var bite := width<.064
	var center := Vector3(-.004,-.0168-section.x,-.075 if not bite else -.082)
	item.position = center+Vector3(.0,-.013,-.009)*(1.-amount)
	# Solve against the moving centre, including transfer and release.
	_right.clasp(item.position,section,amount,.0 if roll else reach*1.14)
	_right.touch_oval(item.position,Vector3(-reach if roll else reach*1.14,section.x,section.y),
			amount,Basis.IDENTITY,.0 if roll else width)


## Follow the actual distance through the wire in either direction. A palm
## stays planted for the first half of each stroke: its retreat relative
## to the camera exactly cancels the boy's advance. No second clock.
func _crawl(t: float) -> void:
	var amount := 1.0 - smoothstep(WireGap.CRAWL_EYE, WireGap.CRAWL_EYE + 0.28, _boy.head.position.y)
	var snag := smoothstep(WireGap.CUT_AT, WireGap.CUT_AT + 0.022, t) \
			* (1.0 - smoothstep(WireGap.CUT_AT + 0.022, WireGap.CUT_AT + 0.10, t))
	var ground := _boy.global_position
	ground.y = _gap.global_position.y + 0.021 # top of the scraped earth
	var facing := _gap.global_basis * Basis.from_scale(Vector3(_from_side, 1, _from_side))
	var floor_view := _boy.camera.global_transform.affine_inverse() * Transform3D(facing, ground)
	_plant(_right, floor_view, fposmod(t * 3.0, 1.0), amount, 0.0)
	# Work inside the left arm's mirrored space, without mirroring its bones.
	var flip := _mirror.transform
	_plant(_left, flip * floor_view * flip, fposmod(t * 3.0 + 0.5, 1.0), amount, snag)
	HandRig.pair109(_right,_left,amount)


func _plant(hand: HandRig, floor_view: Transform3D, phase: float, amount: float, snag: float) -> void:
	var swing := smoothstep(0.5, 1.0, phase)
	var lift := sin(PI * swing)
	# Only the free stroke can trail. The planted half keeps its exact
	# world-space constraint for both crawl directions and after seeks.
	var lag := (swing-HandRig.lag108(phase,.5,1.,.026))*lift
	var advance := 0.291 + (swing - phase) * (2.0 * WireGap.REACH / 3.0)
	var at := Vector3(0.110 + 0.014 * lift, 0.025 + 0.056 * lift + 0.024 * snag,
			-advance + 0.035 * snag)
	var pitch := deg_to_rad(-2.2 + 11.0 * lift + 10.0 * snag)-lag*.33
	at.z+=.028*lag
	var pose := Basis.from_euler(Vector3(pitch, 0.20 + 0.08 * lift, -0.04 - 0.19 * lift))
	hand.wrist.position = Vector3(0.21, -0.47, -0.07).lerp(floor_view * at, amount)
	hand.wrist.basis = Basis.IDENTITY.slerp(floor_view.basis * pose, amount)
	hand.aim_sleeve(floor_view * Vector3(0.24, 0.085 + 0.053 * lift, 0.20))
	var curl := 0.012 + 0.32 * lift + 0.33 * snag
	hand.pose(Vector4(curl * 0.75, curl, curl * 1.08, curl * 1.21),
			0.04 + 0.23 * lift + 0.31 * snag, 1.25 - 0.8 * lift)
	var ground := hand.wrist.transform.affine_inverse()*floor_view
	hand.touch_surface(ground.origin,ground.basis.y,amount*(1.-lift)*(1.-snag))


func _wrap(t: float, fit: float) -> void:
	# Left forearm across the lower view. The right hand draws the cloth
	# taut twice and tucks in the end before both arms are lowered.
	var lift := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.83, 1.0, t))
	var wind := smoothstep(0.21, 0.76, t)
	var tuck := smoothstep(0.72, 0.84, t) * (1.0 - smoothstep(0.84, 0.92, t))
	var pull := sin(TAU * 2.0 * wind)
	var roll := 0.5 - 0.5 * cos(TAU * 2.0 * wind)
	var high := -0.119 * fit
	_left.wrist.position = Vector3(0.19, -0.43, -0.13).lerp(
			Vector3(0.031, high + 0.007 * pull, -0.341), lift)
	_left.wrist.rotation_degrees = Vector3(14.0, 61.0, 24.0 + 17.0 * pull)
	_left.aim_sleeve(Vector3(0.368, -0.31, -0.177))
	_left.pose(Vector4(0.20, 0.26, 0.34, 0.4) + Vector4.ONE * (0.18 * tuck), 0.24, 0.6)
	_gauze.visible = wind > 0.0
	_gauze.scale.z = 0.08 + 0.92 * wind
	_gauze.position.z = 0.013 * (1.0 - _gauze.scale.z)
	var press := smoothstep(0.08, 0.26, t) * (1.0 - smoothstep(0.80, 0.96, t))
	var target := Vector3(0.050 + 0.025 * pull - 0.012 * tuck,
			high + 0.041 - 0.044 * roll, -0.255 + 0.026 * roll - 0.012 * tuck)
	_right.wrist.position = Vector3(0.24, -0.42, -0.115).lerp(target, press)
	_right.wrist.rotation_degrees = Vector3(-12.0 + 18.0 * roll, 56.0 + 7.0 * pull, 12.0 + 30.0 * roll)
	# Sample the delayed cloth sweep before the opposite-sleeve and
	# fingertip constraints. No drag while pinning the loose end.
	var late := HandRig.lag108(t*Wound.BIND_TIME,.21*Wound.BIND_TIME,.76*Wound.BIND_TIME,.018)
	var drag := (sin(TAU*2.*late)-pull)*press*(1.-tuck)
	_right.wrist.rotate_object_local(Vector3.RIGHT,.064*drag)
	_right.wrist.rotate_object_local(Vector3.FORWARD,-.084*drag)
	# Release the other fingers as the index finds the end. Keeping
	# the middle finger flexed here would send it through the sleeve.
	var open := Vector4(.29,.36,.46,.50)*tuck
	_right.pose(Vector4(.36,.38,.50,.54)-open+Vector4.ONE*(.20*roll),
			0.64 + 0.21 * tuck, 0.25)
	var wrap := _mirror.transform*_left.sleeve.transform
	if tuck>.0:
		# Meet the moving gauze, including the left arm's mirror. Contact
		# is computed in camera space after the fingers finish flexing.
		var point := wrap*Vector3(.0,.038,.033)
		var finger := _right.wrist.get_bone_global_pose(3)*Vector3(.0,-.0067,-.013)
		var correction := point-_right.wrist.transform*finger
		_right.wrist.position += correction*smoothstep(.0,1.,tuck)
	if press>.0 and tuck<1.:
		_right.clear_wrap107(wrap,press,wind,tuck,roll)
	_right.aim_sleeve(Vector3(.39,-.32,-.071))
	if tuck>.0:
		var axis := _right.wrist.transform.affine_inverse()*wrap
		_right.touch_axis(axis.origin,axis.basis.z,.038,tuck)
	_right.guard_wrap107(wrap,press,wind)
	HandRig.pair109(_right,_left,press)
	if _gauze.visible:
		# Receiver and fingertips use exactly the same posed chains,
		# including the last index override when the loose end is tucked.
		_right._sample_pads()
		var cloth := _gauze.material_override as ShaderMaterial
		cloth.set_shader_parameter(&"intoHand109",_right.wrist.transform.affine_inverse()*wrap*_gauze.transform)
		cloth.set_shader_parameter(&"pads88",_right._pads)
		cloth.set_shader_parameter(&"pull109",press)


func _build_left() -> void:
	_mirror = Node3D.new()
	_mirror.name = "LeftArm"
	_mirror.basis = Basis.from_scale(Vector3(-1, 1, 1))
	add_child(_mirror)
	_left = HandRig.new()
	_left.mount(_mirror, _right)
	_gauze = _left.bandage()


## Reuse the authored mesh of the object, without its game node or any
## collision. Fit imported meshes in hand space, regardless of source units.
func _prop(id: String) -> Node3D:
	if _props.has(id):
		return _props[id] as Node3D
	var model := PropVisual.create(id, 1)
	if model == null:
		return null
	var hold := Node3D.new()
	hold.name = "Held_" + id
	_right.wrist.add_child(hold)
	hold.add_child(model)
	var nodes: Array[Node] = [model]
	nodes.append_array(model.find_children("*", "MeshInstance3D", true, false))
	var box := AABB()
	var inverse := hold.global_transform.affine_inverse()
	for node in nodes:
		var part := node as MeshInstance3D
		if part == null:
			continue
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var b := (inverse * part.global_transform) * part.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	if box.get_longest_axis_size() < 0.0001:
		hold.queue_free()
		return null
	model.position -= box.get_center()
	var ratio := 1.0 / box.get_longest_axis_size()
	model.scale *= ratio
	model.position *= ratio
	if id == "bandage":
		hold.rotation_degrees.z = 90.0
	elif id == "bread":
		_right.fit_bread107(hold,nodes)
	_props[id] = hold
	_right.shade_prop(hold)
	return hold
