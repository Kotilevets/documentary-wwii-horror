extends "res://src/rendering/supply_runner.gd"
## Only the uniform travels. At the handover the existing Enemy keeps its
## sight, suspicion, patrol state and collision throughout the exchange.
const Roster := preload("res://src/rendering/patrol_roster.gd")
const Carry := preload("res://src/ai/patrol_carry.gd")
const POSTS := [&"sentry_left", &"sentry_right"]
# Replace the young soldier with an older man and the moustached
# gendarme with a narrow-faced, clean-shaven one.
const RELIEF := [
	[Vector4(7,4,3,2), Vector4(-2,-3,4,-2), Vector4(48,0.82,2,-4),
			Vector4(1.34,1.14,0.89,0.78), Vector4(63,12,39,-17)],
	[Vector4(-5,-1,-2,1), Vector4(2,3,-2,1), Vector4(25,0.11,0,2),
			Vector4(-0.88,0.73,1.16,1.21), Vector4.ZERO]
]
var rifle: Carry
var _fresh: bool
var _nod := 0.0
var _inspection := -1.0
var _mouth_clock := .0


func _init(side: int, fresh: bool) -> void:
	super(side)
	_fresh = fresh
	position = Vector3.ZERO
	rotation.y = 0.0


func _ready() -> void:
	_fit(Enemy.Kind.SOLDIER if _index == 0 else Enemy.Kind.FELDGENDARM, Watch.new())
	gear.name = "Webbing"
	rifle = Carry.new()
	rifle.name = "FieldGear"
	add_child(rifle)
	rifle.distortion(global_position,0,0)
	gait._patrol.equipped = true
	gait.kit = gear
	gait.rifle = rifle
	gait._patrol.manner = _identity(_head,_index,_fresh)
	_blink += 1.17 if _fresh else 0.0
	reset_pose(rotation.y)


static func _identity(head: MeshInstance3D, side: int, fresh: bool) -> Vector4:
	if not fresh:
		return Roster.dress(head, POSTS[side])
	var profile: Array = RELIEF[side]
	var skin := head.material_override.duplicate() as ShaderMaterial
	skin.set_shader_parameter(&"physique",profile[Roster.PHYSIQUE])
	skin.set_shader_parameter(&"features",profile[Roster.FEATURES])
	skin.set_shader_parameter(&"grooming",profile[Roster.GROOMING])
	skin.set_shader_parameter(&"scar",profile[Roster.SCAR])
	Roster.finish94(skin, "relief/"+str(side))
	head.material_override = skin
	return profile[Roster.MANNER]


static func dress_post(guard: Enemy, side: int, fresh: bool) -> void:
	var stride := guard.gait
	var manner := _identity(guard.visual.get_node("Head"),side,fresh)
	stride._patrol.manner = manner
	if stride.expression:
		stride.expression._glance = manner.w


func silence() -> void:
	gait.silence()
	gear._wait = -1.0


func reset_pose(yaw: float) -> void:
	silence()
	rotation.y = yaw
	_inspection = -1.0
	_nod = 0.0
	gait.idle.stop()
	gait.rest()
	_mouth_clock = .0
	preload("res://src/rendering/performance84.gd").guard_mouth(_head,-.1,.0)
	_expression(0.0,0.0,0.0,0.0)


func pose(dt: float, yaw: float, gaze: Vector2, speech: float, check_age: float, crouch: float) -> void:
	rotation.y = rotate_toward(rotation.y,yaw,dt*5.35)
	var voice := clampf(speech,0.0,1.0)
	_nod = lerpf(_nod,voice,1.0-exp(-dt*(9.0 if voice > _nod else 4.8)))
	var bend := clampf(crouch,0.0,1.0)
	gait.brace = Vector4(bend,0,0,0)
	gait.look_towards(gaze.x,gaze.y-0.21*_nod)
	var moving := global_position.distance_squared_to(gait._last) > 0.000001
	if check_age >= 0.0 and check_age < gait.idle.LENGTH[&"check"] and not moving \
			and bend <= 0.0 and not GameState.flag("reduce_motion"):
		gait.idle.inspect_rifle(check_age)
		# Use the scene's event clock so a held pose cannot repeat a cue.
		if is_visible_in_tree() and not Perception.is_suppressed():
			if (_inspection < 0.32 and check_age >= 0.32) or (_inspection < 2.62 and check_age >= 2.62):
				Sfx.play_at("kit_rustle", _head.global_position - Vector3.UP*0.32, 0.51, self)
			if _inspection < 1.53 and check_age >= 1.53:
				Sfx.play_at("kit_clasp", rifle.global_position, 0.62, self)
		_inspection = check_age
	elif _inspection >= 0.0:
		gait.idle.stop()
		_inspection = -1.0
	gait._physics_process(dt)
	_expression(dt,0.44*bend,bend,gaze.x)
	_mouth_clock += dt
	preload("res://src/rendering/performance84.gd").guard_mouth(_head,_mouth_clock,voice)


# Only the hand placement is shared with the stationary guard. No Enemy
# state or readiness is needed for either the march or the inspection.
class Watch extends March:
	func _hold(delta: float, reset := false) -> void:
		var motion := clampf(swing / HUMAN.swing[0],0.0,1.0)
		var frame := rifle.advance(delta,0.0,cycle_fraction(),motion,0.0,_patrol._carry,reset,idle.check)
		rifle.transform = _visual.transform * frame
		_patrol.grasp(frame,0.0)
		kit.advance(delta,cycle_fraction(),motion,speed,reset)

	func _footfall(at: Vector3, run: float) -> void:
		super(at,run)
		if Stealth.player and Stealth.player.global_position.distance_squared_to(at) < 100.0:
			kit.contact(steps,0.45+0.29*run,false)
