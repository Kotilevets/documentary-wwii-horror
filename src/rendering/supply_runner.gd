extends Node3D
## A pair of unarmed supply men beyond the exit. They share the human
## fitting and stride but never enter the AI, navigation or perception tree.
const Uniform := preload("res://src/ai/enemy.tscn")
const Tailor := preload("res://src/rendering/figure_mesh.gd")
const Gear := preload("res://src/ai/patrol_kit.gd")
const Studies := preload("res://src/rendering/study_props.gd")
const RADIUS := 0.66
const STATIONS := [Vector3(1.77,0,-105.55), Vector3(8.30,0,-107.12)]
const COVER := [Vector3(-5.14,0,-108.27), Vector3(2.93,0,-109.91)]
# Begin dash, reach cover, leave cover, back on duty.
const TIMES := [Vector4(1.06,4.07,10.77,16.04), Vector4(2.71,4.98,9.42,14.02)]
var gait: March
var gear: Gear
var progress := 0.0
var _index: int
var _leg: float
var _length: float
var _home_yaw: float
var _head: MeshInstance3D
var _blink := 0.0


func _init(index: int) -> void:
	_index = index
	position = STATIONS[index]
	_leg = position.x - COVER[index].x - RADIUS
	_length = _leg + position.z - COVER[index].z - RADIUS + RADIUS * PI/2.0
	_home_yaw = 2.67 if index == 0 else 1.94
	rotation.y = _home_yaw


func _ready() -> void:
	_fit(Enemy.Kind.SOLDIER, March.new())
	var skin := _head.material_override.duplicate() as ShaderMaterial
	skin.set_shader_parameter(&"physique", Vector4(5,-3,1,1) if _index == 0 else Vector4(-4,5,0,3))
	skin.set_shader_parameter(&"grooming", Vector4(34,0.72,1,-1) if _index == 0 else Vector4(24,0.17,0,2))
	preload("res://src/rendering/patrol_roster.gd").finish94(skin, "supply/"+str(_index))
	_head.material_override = skin
	reset()


func _fit(role: Enemy.Kind, stride: March) -> void:
	# Strip the uninitialised template off-tree. No enemy registration,
	# collision, perception connection or weapon on the template.
	var body := Uniform.instantiate()
	var model := body.get_node("Visual") as Node3D
	body.remove_child(model)
	body.free()
	add_child(model)
	for part in ["Armband", "Cap", "PlasterMask"]:
		model.get_node(part).hide()
	model.get_node("Gorget").visible = role == Enemy.Kind.FELDGENDARM
	Tailor.fit(model, role, true)
	_head = model.get_node("Head") as MeshInstance3D
	_blink = 1.05 + _index
	gait = stride
	add_child(gait)
	gait.set_physics_process(false)
	gait.setup(self, model, Gait.Body.HUMAN, 1.36, 3.48)
	gear = Gear.new()
	add_child(gear)
	gear.bind(model, role)
	# Only hostile figures take the fear form. Without an explicit opt-out,
	# the shared uniforms would stretch from the world origin during panic.
	for part in model.find_children("*","GeometryInstance3D",true,false):
		part.set_instance_shader_parameter(&"grotesque", 0.0)
	gear.distortion(position, 0.0, 0.0)
	Studies.contact(self, "BootShadow", Vector3.ZERO, Vector2(0.61,0.5), 0.0)


func reset() -> void:
	progress = 0.0
	position = STATIONS[_index]
	rotation.y = _home_yaw
	gait.silence()
	gait.rest()
	_head.set_instance_shader_parameter(&"eyes",Vector4.ZERO)
	_head.set_instance_shader_parameter(&"effort",Vector4.ZERO)
	gear.advance(0.0, 0.0, 0.0, 0.0, true)


# Integrate a trapezoidal speed profile. The middle of each run has
# constant ground speed, even when rounding the corner of the load.
static func _distance(time: float, start: float, end: float) -> float:
	var t := clampf((time-start)/(end-start), 0.0, 1.0)
	const RAMP := 0.12
	var tail := maxf(0.0, t-1.0+RAMP)
	var lead := maxf(0.0, RAMP-t)
	return (t - RAMP*0.5 + (lead*lead - tail*tail)/(2.0*RAMP))/(1.0-RAMP)


func _route(d: float) -> float:
	var arc := clampf((d - _leg)/RADIUS, 0, PI/2.0)
	var offset := Vector3(-minf(d, _leg) - RADIUS*sin(arc), 0, RADIUS*(cos(arc)-1.0))
	offset.z -= maxf(0.0, d - _leg - RADIUS*PI/2.0)
	position = STATIONS[_index] + offset
	# The road is two centimetres above the shoulders.
	position.y = 0.021 * (1.0 - smoothstep(1.44, 1.62, absf(position.x)))
	return PI/2.0 - arc


func follow(t: float, dt: float) -> void:
	var times: Vector4 = TIMES[_index]
	var out := _distance(t,times.x,times.y)
	var back := _distance(t,times.z,times.w)
	progress = clampf(out - back, 0, 1)
	var tangent := _route(_length * progress)
	var turned := smoothstep(times.x - 0.38, times.x + 0.09, t)
	var watch := smoothstep(times.y - 0.13, times.y + 0.67, t)
	var returning := smoothstep(times.z - 0.61, times.z + 0.08, t)
	var home := smoothstep(times.w - 0.07, times.w + 0.62, t)
	var yaw := lerp_angle(_home_yaw, tangent, turned)
	yaw = lerp_angle(yaw, -1.96, watch)
	yaw = lerp_angle(yaw, tangent - PI, returning)
	rotation.y = lerp_angle(yaw, _home_yaw, home)
	var flinch := smoothstep(0.71,0.89,t)*(1.0-smoothstep(0.98,1.49,t))
	var shelter := smoothstep(times.y-0.31,times.y+0.11,t)*(1.0-returning)
	var dash := turned*(1.0-watch)
	var shield := smoothstep(5.23,5.43,t)*(1.0-smoothstep(5.92,6.51,t))
	var glance := smoothstep(7.43,8.35,t)*(1.0-smoothstep(times.z-0.96,times.z-0.41,t))
	var duck := maxf(0.48*flinch,0.36*dash)
	duck = maxf(duck,shelter*(0.78+0.22*shield-0.39*glance))
	gait.brace = Vector4(duck, shield, -0.19*glance, 0.0)
	var check := smoothstep(times.w+0.12,times.w+0.51,t) * (1.0-smoothstep(16.55,16.98,t))
	var yaw_goal := -0.49*flinch + 0.61*glance + check*(0.78 if _index == 0 else -0.64)
	gait.look_towards(yaw_goal, 0.09*dash-0.18*shield-0.05*check)
	gait._physics_process(dt)
	_expression(dt, maxf(shield,flinch), duck, yaw_goal)
	gear.advance(dt, gait.cycle_fraction(), minf(1, gait.speed/1.36), gait.speed, false)


func on_duty(dt: float) -> void:
	gait.look_towards(0.0,0.0)
	gait._physics_process(dt)
	_expression(dt, 0.0, 0.0, 0.0)
	gear.advance(dt, gait.cycle_fraction(), 0.0, 0.0, false)


# Keep the existing portrait and breath channels in sync. The eyes
# lead the turn toward the other man and close during the impact.
func _expression(dt: float, recoil: float, strain: float, aim: float) -> void:
	_blink = fposmod(_blink+dt, 3.71+0.86*_index)
	var lid := smoothstep(0.0,0.063,_blink)*(1.0-smoothstep(0.082,0.19,_blink))
	var eyes := clampf(14.0*(gait.look_angles().x-aim)-2.5*aim,-5.1,5.1)
	var shift := preload("res://src/rendering/performance84.gd").micro88(_blink,float(_index),strain,GameState.flag("reduce_motion"))
	var open := 1.-maxf(lid,recoil)
	_head.set_instance_shader_parameter(&"eyes",Vector4(eyes+open*shift.x,open*shift.y,1.-open,0))
	_head.set_instance_shader_parameter(&"effort",Vector4(0.62*strain,0.39*strain,sin(gait._patrol._breath),1.0))


# Keep the boot sounds local to these two men. Do not query floorboards
# or route footsteps into the player's hearing/evidence system.
class March extends Gait:
	func _footfall(at: Vector3, run: float) -> void:
		steps += 1
		stepped.emit(at, false)
		if Stealth.player and Stealth.player.global_position.distance_squared_to(at) <= HEAR_RADIUS*HEAR_RADIUS:
			Sfx.play_at("step_boot", at, 0.35 + run*0.31, _host)

	func silence() -> void:
		for audio in _host.get_children():
			if audio is AudioStreamPlayer3D:
				audio.stop()
				audio.queue_free()

	func rest() -> void:
		speed = 0.0
		swing = 0.0
		_phase = 0.0
		_last = _host.global_position
		_has_last = true
		_look_goal = Vector2.ZERO
		_look = Vector2.ZERO
		brace = Vector4.ZERO
		_rested = false
		_pose(HUMAN)
		_turn_head(0, true)
