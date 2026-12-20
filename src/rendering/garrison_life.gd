extends Node3D
## Optional scenery in act III. No physics bodies, AI, light sources or
## scouting groups. All motion and audible loops belong to this level.
const Room := preload("res://src/rendering/quarters.gd")
const Wagon := preload("res://src/rendering/field_kitchen.gd")
const Mess := preload("res://src/rendering/mess_queue.gd")
const Relief := preload("res://src/rendering/guard_relief.gd")
const Truck := preload("res://src/rendering/field_lorry.gd")
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const Studies := preload("res://src/rendering/study_props.gd")
const Yard := preload("res://src/rendering/yard.gd")
const Supplies := preload("res://src/rendering/gate_supplies.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const North := preload("res://src/rendering/north_gate.gd")
const LANE := -18.85
const START := -126.0
const DISTANCE := 88.0
const SPEED := 7.1
var rooms: Array[Room] = []
var plumes: Array[Vapour] = []
var rear: Supplies
var north: North
var runners: Array[Runner] = []
var _responding := false
var kitchen: Wagon
var mess: Mess
var relief: Relief
var lorry: Truck
var trail: Vapour
var motor: AudioStreamPlayer3D
var bubbling: AudioStreamPlayer3D
var travel := 0.0
var passing := false
var passed := false
var seconds := 0.0
var moving := true
var _level: LevelBase
var _built := false
var _street: Node


func _ready() -> void:
	_level = get_parent() as LevelBase
	_street = _level.get_node("GarrisonStreet")
	GameState.settings_changed.connect(refresh)
	Perception.suppression_changed.connect(refresh)
	refresh()


func _build() -> void:
	_built = true
	# Match Hamlet._street's windows, piers and flues in world space.
	for z: float in [-52, -72]:
		var house := Room.new(z < -60)
		house.name = "SouthQuarters" if rooms.is_empty() else "NorthQuarters"
		house.position = Vector3(-6.5, 0, z)
		house.rotation.y = PI * 0.5
		add_child(house)
		rooms.append(house)
		_column(self, Vapour.Kind.HEARTH, Vector3(-10.12, 4.86, z + 1.27))
	_column(self, Vapour.Kind.HEARTH, Vector3(7.62, 4.86, -50.73))
	relief = Relief.new()
	relief.name = "Relief"
	add_child(relief)
	relief.build(_level, rooms[0])
	kitchen = Wagon.new()
	kitchen.name = "FieldKitchen"
	kitchen.position = Vector3(12.61, 0, -81.01)
	add_child(kitchen)
	var lamp := Node3D.new()
	lamp.name = "WorkLamp"
	lamp.position = Vector3(11.62,2.26,-79.24)
	add_child(lamp)
	kitchen.work_lamp(lamp)
	var shelf_lamp := Node3D.new()
	shelf_lamp.name = "LoadingLamp"
	shelf_lamp.position = Vector3(15,1.98,-75.65)
	shelf_lamp.rotation.y = PI/2
	add_child(shelf_lamp)
	kitchen.work_lamp(shelf_lamp)
	_column(kitchen, Vapour.Kind.PIPE, Wagon.FLUE)
	_column(kitchen, Vapour.Kind.STEAM, Wagon.STEAM)
	_table()
	mess = Mess.new()
	mess.name = "MessQueue"
	add_child(mess)
	mess.build(kitchen.to_global(Wagon.STEAM))
	Studies.contact(kitchen, "HearthShadow", Vector3.ZERO, Vector2(2.36, 1.67), 0.0)
	_lane()
	rear = Supplies.new()
	rear.name = "BeyondGate"
	rear.hide()
	add_child(rear)
	for i in 2:
		var man := Runner.new(i)
		man.name = "Orderly%d" % (i+1)
		rear.add_child(man)
		runners.append(man)
	north = North.new()
	north.name = "NorthGate"
	rear.add_child(north)
	north.build(_level,runners[0])
	lorry = Truck.new()
	lorry.name = "PassingLorry"
	lorry.position = Vector3(LANE, 0.015, START)
	lorry.rotation.y = PI
	lorry.hide()
	add_child(lorry)
	trail = Vapour.new(Vapour.Kind.EXHAUST)
	trail.position = Vector3(-0.55, 0.44, 2.73)
	lorry.add_child(trail)
	Studies.contact(lorry, "Underbody", Vector3.ZERO, Vector2(2.52, 6.42), 0.0)


func _table() -> void:
	# Use the same tabletop as the dugout without adding its solid or
	# any cover to the restricted yard.
	var table := Vector3(1.97, 0, -0.02)
	if not Yard.place(kitchen, "table", table, 0.0, false):
		var tray := Tray.new()
		tray._place(kitchen, "Trestle", table, 29, tray.table_mesh)
	var top := table + Vector3.UP * 0.78
	Studies.rest(kitchen, "bowl", top + Vector3(-0.34, 0, 0.17), 0.32)
	Studies.rest(kitchen, "messkit", top + Vector3(0.19, 0, -0.12), 0.24)
	Studies.rest(kitchen, "mug", top + Vector3(-0.075, 0, 0.15), 0.86)
	Studies.rest(kitchen, "bottle", top + Vector3(-0.46, 0, -0.19), -0.09)
	Studies.rest(kitchen, "can", table + Vector3(0.095, 0, 0.36), 0.42)


class Tray extends "res://src/rendering/hamlet.gd":
	func table_mesh() -> void:
		for i in 5:
			_board(Vector3(0, 0.754, (i-2)*0.16), Vector3(1.4,0.052,0.153), 0.14-0.01*i)
		for s: float in [-1, 1]:
			for z: float in [-0.29, 0.29]:
				_board(Vector3(s*0.52, 0.368, z), Vector3(0.061, 0.738, 0.062), TIMBER)
		_board(Vector3(-0.26, 0.86, -0.04), Vector3(0.35, 0.16, 0.28), 0.092)
		_enamel_cup(Vector3(0.09, 0.78, 0.16), Basis.IDENTITY, 1.0)


func _lane() -> void:
	for part in _level.get_node("Layout").get_children():
		if not (part is CSGBox3D and part.has_meta(&"lane")):
			continue
		var road := MeshInstance3D.new()
		var track := PlaneMesh.new()
		track.size = Vector2(3.43, 98)
		track.material = Wear.make(part.material, LANE, 1.715, 815.0)
		road.mesh = track
		road.name = "ServiceRoad"
		road.position = Vector3(LANE, 0.015, -84)
		road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(road)
		break


func _column(parent: Node3D, kind: Vapour.Kind, at: Vector3) -> void:
	var plume := Vapour.new(kind, 3.17 * plumes.size())
	plume.position = at
	plume.name = "Plume%d" % plumes.size()
	parent.add_child(plume)
	plumes.append(plume)


func refresh() -> void:
	visible = GameState.flag("scenery")
	if visible and not _built:
		_build()
	moving = visible and not GameState.flag("reduce_motion")
	if not moving or Perception.is_suppressed():
		silence()
	if _built:
		for plume in plumes:
			plume.visible = moving and (GameState.graphics_quality() > 0 or plume.source == Vapour.Kind.STEAM)
		trail.visible = moving and GameState.graphics_quality() > 0
		if not moving:
			for room in rooms:
				room.reset()
			_responding = false
			for man in runners:
				man.reset()
			mess.reset()
			relief.reset()
			north.reset()
			kitchen.pose(0.0)
			lorry.hide()
	set_process(visible)


static func _release(player: AudioStreamPlayer3D) -> void:
	if is_instance_valid(player):
		player.stop()
		player.queue_free()


func silence() -> void:
	if _built:
		mess.silence()
		relief.silence()
		north.silence()
	_release(motor)
	_release(bubbling)
	motor = null
	bubbling = null
	for room in rooms:
		room.silence()
	for man in runners:
		man.gait.silence()


func _stand_down() -> void:
	if not _responding:
		return
	_responding = false
	for man in runners:
		man.reset()
	for room in rooms:
		room.reset()


func _process(dt: float) -> void:
	var stage: String = _level.guide_stage()
	# They are gone by the time the boy can go through the north gate.
	# Hold the last visible pose during the fade to the office.
	if stage == "INTERROGATION":
		if passing:
			_finish_drive()
		if _level.player.global_position.x > 40.0 or _level.get_node("Overlay/Fade").modulate.a > 0.99:
			rear.hide()
			_stand_down()
	else:
		rear.visible = stage == "GARRISON"
		if not rear.visible:
			_stand_down()
	if not rear.visible:
		if north.visible:
			north.reset()
		if mess.visible:
			mess.reset()
		if relief.started:
			relief.reset()
	var boy := _level.player
	if stage not in ["GARRISON", "RELEASED"] or Perception.is_suppressed() or not _level.echo_allowed() \
			or not boy.is_physics_processing() or boy.is_input_locked():
		silence()
		return
	var ear := boy.global_position
	if stage == "GARRISON" and not passing and not passed and ear.z < -51.0 and ear.z > -83.5:
		passing = true
	advance(dt, ear)


func advance(dt: float, ear: Vector3) -> void:
	if not visible or Perception.is_suppressed():
		return
	var near := ear.distance_squared_to(kitchen.global_position) < 12.5 * 12.5
	if near and not is_instance_valid(bubbling):
		bubbling = Sfx.play_at("stew_pot", kitchen.to_global(Wagon.STEAM), 0.82, kitchen)
	elif not near and is_instance_valid(bubbling):
		_release(bubbling)
		bubbling = null
	if moving:
		seconds += dt
		for plume in plumes:
			if plume.visible and ear.distance_squared_to(plume.global_position) < 50.0*50.0:
				plume.pose(seconds)
		var age: float = _street.alert_time()
		relief.advance(dt,ear,age)
		if age >= 0.0:
			if north.started:
				north.advance(dt,ear,age,false)
			_responding = true
			for room in rooms:
				room.alert(age,room == rooms[0] and relief.owns_door() and relief.clock >= 3.5)
			for man in runners:
				man.follow(age, dt)
		else:
			_stand_down()
			if rear.visible:
				var busy := north.advance(dt,ear,age,_street.finished or GunfireAmbience.muted)
				for man in runners:
					if busy and man == runners[0]:
						continue
					if man.position.distance_squared_to(ear) < 32.0 * 32.0:
						man.on_duty(dt)
			for room in rooms:
				if room != rooms[0] or not relief.owns_door():
					room.advance(dt, ear)
		if ear.distance_squared_to(kitchen.global_position) < 32.0*32.0:
			kitchen.pose(seconds)
			if _level.guide_stage() == "GARRISON" and not _level._ending:
				mess.advance(dt,age)
		elif mess.visible:
			mess.reset()
	if passing:
		_drive(dt, ear)


func _finish_drive() -> void:
	passing = false
	passed = true
	lorry.hide()
	_release(motor)
	motor = null


func _drive(dt: float, ear: Vector3) -> void:
	travel = minf(DISTANCE, travel + dt * SPEED)
	lorry.position.z = START + travel
	if travel >= DISTANCE:
		_finish_drive()
		return
	lorry.visible = moving
	if moving:
		lorry.pose(travel, SPEED)
		if trail.visible:
			trail.pose(seconds, SPEED)
	var hood := lorry.to_global(Vector3(0, 0.94, -1.87))
	if not is_instance_valid(motor) and ear.distance_squared_to(hood) < 39.0 * 39.0:
		motor = Sfx.play_at("lorry_roll", hood, 0.77, lorry)
	if is_instance_valid(motor):
		var fade := smoothstep(0.0, 4.0, travel) * (1.0 - smoothstep(DISTANCE-12.0, DISTANCE, travel))
		motor.volume_db = -5.3 + linear_to_db(maxf(0.0001, fade))
		motor.pitch_scale = 1.0 + 0.032 * sin(travel * 0.31) + 0.022 * hood.direction_to(ear).z
