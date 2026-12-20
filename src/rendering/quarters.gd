extends Node3D
## An occupied house, on the outside of an existing solid sound wall.
## +Z faces the street. The light is confined to the opening and step.
const Wear := preload("res://src/rendering/road_wear.gd")
const SHADE := preload("res://src/rendering/shaders/quarters.gdshader")
static var _curtain: ShaderMaterial
var pane: MeshInstance3D
var hall: MeshInstance3D
var hinge: Node3D
var pool: MeshInstance3D
var elapsed := 0.0
var aperture := 0.0
var glow := 1.0
var _alerting := false
var _short := false
var _period := 33.0
var _sound: AudioStreamPlayer3D


func _init(short_visit := false) -> void:
	_short = short_visit
	if _short:
		_period = 27.4


func _ready() -> void:
	if not _curtain:
		_curtain = ShaderMaterial.new()
		_curtain.shader = SHADE
		_curtain.set_shader_parameter(&"flecks", Wear.noise_tile())
	pane = _shade("Curtain", Vector2(0.81, 0.611), Vector3(-1.46, 1.51, 0.036))
	hall = _shade("Hall", Vector2(0.889, 1.99), Vector3(0, 1.044, 0.023))
	hall.set_instance_shader_parameter(&"hall", true)
	var wood := Joiner.new()
	wood._place(self, "Siding", Vector3.ZERO, 36, wood.siding)
	wood._place(self, "DoorFrame", Vector3.ZERO, 36, wood.frame)
	hinge = Node3D.new()
	hinge.name = "Hinge"
	hinge.position = Vector3(0.432, 0.073, 0.111)
	add_child(hinge)
	wood._place(hinge, "OakDoor", Vector3.ZERO, 36, wood.leaf)
	pool = MeshInstance3D.new()
	var shape := PlaneMesh.new()
	shape.size = Vector2(0.71, 0.238)
	pool.mesh = shape
	pool.name = "ThresholdLight"
	pool.position = Vector3(-0.06, 0.068, 0.153)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color(0.176, 0.176, 0.176)
	pool.material_override = light
	add_child(pool)
	reset()


func _shade(label: String, size: Vector2, at: Vector3) -> MeshInstance3D:
	var frame := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = size
	plane.material = _curtain
	frame.mesh = plane
	frame.position = at
	frame.name = label
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.visibility_range_end = 36.0
	frame.visibility_range_end_margin = 2.0
	add_child(frame)
	return frame


func reset() -> void:
	_alerting = false
	_lamp(1.0, 0.0)
	elapsed = 0.0
	_sample(0.0)
	silence()


func silence() -> void:
	if is_instance_valid(_sound):
		_sound.stop()
		_sound.queue_free()
	_sound = null


func advance(dt: float, ear: Vector3) -> void:
	if _alerting:
		reset()
	var range_sq := global_position.distance_squared_to(ear)
	if range_sq > 13.0 * 13.0 or range_sq < 1.48 * 1.48:
		if elapsed > 0.0:
			reset()
		return
	var before := aperture
	elapsed = fposmod(elapsed + dt, _period)
	_sample(elapsed)
	_hinge_sound(before)


# The barracks door normally opens only a crack for a passer-by.
# Keep the entire threshold free until the trailing rifle has cleared it.
func depart(t: float) -> void:
	var before := aperture
	elapsed = 0.0
	_alerting = false
	aperture = smoothstep(2.42,3.54,t)*(1.0-smoothstep(6.48,7.44,t))
	hinge.rotation.y = 1.65*aperture
	pool.visible = aperture>0.035
	pool.scale.x = maxf(0.001,aperture*1.10)
	pool.position.x = -0.404+0.355*pool.scale.x
	hall.set_instance_shader_parameter(&"figure",Vector4(-1.5,0,0,0))
	pane.set_instance_shader_parameter(&"figure",_window(t))
	_hinge_sound(before)


func _hinge_sound(before: float) -> void:
	if before <= 0.001 and aperture > 0.001:
		_sound = Sfx.play_at("door_creak", global_position + Vector3.UP, 0.32, self)
	elif before > 0.001 and aperture <= 0.001:
		_sound = Sfx.play_at("quarters_latch", global_position + Vector3.UP, 0.84, self)


func _sample(t: float) -> void:
	var a := t * (1.39 if _short else 1.0)
	pane.set_instance_shader_parameter(&"figure", _window(a))
	_door(a)


func _window(a: float) -> Vector4:
	var pass_by := smoothstep(0.5, 2.16, a)
	var leave := smoothstep(4.09, 5.76, a)
	var at := -0.91 + 0.83*pass_by + 1.11*leave
	var lift := smoothstep(2.13, 2.92, a) * (1.0 - smoothstep(3.43, 4.18, a))
	var glance := 0.2 * sin(4.0*a) - 0.48 * lift + 0.6 * leave
	if _short:
		at = lerpf(-0.89, 0.99, smoothstep(1.47, 5.2, a))
		lift = 0.0
		at += 0.025 * sin(6.08*a)
	return Vector4(at, glance, lift, 1.0 if _short else 2.0)


func _door(a: float, shut := 0.0) -> void:
	# The figure leaves the light before the door shuts against its stop.
	var cross := lerpf(smoothstep(6.32, 8.53, a), 1.0, shut)
	hall.set_instance_shader_parameter(&"figure", Vector4(-0.88+1.79*cross, 0.5, 0.0, 1.0 if _short else 2.0))
	aperture = smoothstep(6.0, 6.99, a) * (1.0 - smoothstep(8.27, 9.05, a)) * (1.0 - shut)
	hinge.rotation.y = aperture * (0.97 + 0.033*sin((a-6.88)*6.1))
	pool.visible = aperture > 0.035
	pool.scale.x = maxf(0.001, aperture * aperture * 0.65)
	pool.position.x = -0.404 + 0.355 * pool.scale.x


func _lamp(level: float, drop: float) -> void:
	glow = level
	pane.set_instance_shader_parameter(&"lamp_and_drop", Vector2(glow, drop))
	hall.set_instance_shader_parameter(&"lamp_and_drop", Vector2(glow, 0.0))


## Street time in seconds. Keep elapsed at its pre-shot value so an
## occupied doorway or a raised cup can finish its motion from that pose.
func alert(age: float, hold_open := false) -> void:
	_alerting = true
	var speed := 1.39 if _short else 1.0
	var start := elapsed * speed
	var shot := 0.76 if _short else 0.93
	var before := aperture
	if not hold_open:
		_door(start + minf(age, shot) * speed, smoothstep(shot, shot + 0.54, age))
		_hinge_sound(before)

	# The closer occupant ducks at the first shot. In the south house
	# he lowers his cup and listens until the burst sends him down.
	var warning := shot if _short else 2.57
	var person := _window(start + minf(age, warning) * speed)
	if _short and (start < 4.0 or start >= 9.05):
		var x := _window(start).x
		person.x = lerpf(x, -0.04, smoothstep(0.0, shot, age))
		if x > 0.84:
			person.w = -1.0
	var duck := smoothstep(warning, warning + 0.47, age)
	var listen := smoothstep(shot, shot + 0.31, age)
	person.y = lerpf(lerpf(person.y, -0.42, listen), 1.22, duck)
	person.z *= 1.0 - listen
	person.x += 0.078 * duck * signf(person.w)
	var drop := 0.69 * duck
	var dark := smoothstep(1.48, 2.22, age) if _short else smoothstep(3.12, 3.91, age)
	var lit := smoothstep(12.6, 14.0, age) if _short else smoothstep(9.55, 11.10, age)
	if age > 8.0:
		# Rise just above the sill, look along the road and drop back
		# before handing the empty window back to the ordinary visit.
		var t := age - (13.95 if _short else 11.05)
		var end := 2.90 if _short else 3.70
		var peer := smoothstep(0.0, 0.92, t) * (1.0 - smoothstep(end - 0.72, end, t))
		var lean := smoothstep(1.04, end - 0.93, t)
		var side := -1.0 if _short else 1.0
		person = Vector4(side * (-0.19 + 0.16 * lean), 0.22 - 0.68 * lean, 0.0, -1.0 if _short else 2.0)
		drop = 0.69 - (0.50 - 0.055 * lean) * peer
	_lamp(1.0 - dark + lit, drop)
	pane.set_instance_shader_parameter(&"figure", person)


class Joiner extends "res://src/rendering/hamlet.gd":
	# Dress the load-bearing log wall, leaving its sight and sound hull intact.
	# Boards stop under the existing shutter hardware and the door jambs.
	func siding() -> void:
		for i in 16:
			var y := 0.095 + 0.187*i
			var tone := 0.066 + 0.009 * ((3*i) % 6)
			var span := 2.98
			var stop := 0.498 if i < 11 else 0.0
			for s: float in [-1, 1]:
				var w := span - stop
				var x := s*(stop+w*0.5)
				_board(Vector3(x,y,0.008),Vector3(w,0.18,0.013),tone)
				_board(Vector3(x,y-0.084,0.015),Vector3(w,0.009,0.009),tone*0.55)
				for k in 3:
					var f := sin(13.13*k+i*22.333+s)
					_board(Vector3(x + f*0.37, y+0.071*f, 0.0155),Vector3(1.42+0.64*f,0.004,0.002),tone*0.64)
				for edge: float in [0.59, 2.75]:
					_board(Vector3(edge*s, y+0.036, 0.017),Vector3(0.016,0.017,0.007),IRON)
		for s: float in [-1, 1]:
			_board(Vector3(s*2.88,1.495,0.031),Vector3(0.158,2.978,0.064),0.126)
			_board(Vector3(s*2.78,1.495,0.038),Vector3(0.023,2.978,0.061),0.089)


	func frame() -> void:
		_board(Vector3(0, 0.031, 0.142), Vector3(1.068, 0.064, 0.284), 0.112)
		for s: float in [-1, 1]:
			_board(Vector3(0.485*s, 1.036, 0.067), Vector3(0.098, 2.07, 0.147), 0.102)
			_board(Vector3(0.49*s, 1.034, 0.15), Vector3(0.027, 2.05, 0.022), 0.178)
		_board(Vector3(0, 2.072, 0.086), Vector3(1.09, 0.112, 0.158), 0.11)
		_board(Vector3(0, 2.142, 0.135), Vector3(1.166, 0.05, 0.32), 0.165)
		for y: float in [0.35, 1.74]:
			_board(Vector3(0.436, y, 0.152), Vector3(0.048, 0.132, 0.046), IRON)


	func leaf() -> void:
		_board(Vector3(-0.432, 0.979, -0.036), Vector3(0.864, 1.962, 0.02), 0.016)
		for i in 7:
			var x := -0.062 - 0.1234*i
			var tone := 0.077 + 0.011 * ((i * 3) % 5)
			_board(Vector3(x, 0.979, 0), Vector3(0.12, 1.953, 0.052), tone)
			for j in 4:
				var p := Vector3(x + sin(i*14+j)*0.041, 0.24+0.449*j, 0.027)
				_board(p, Vector3(0.003, 0.27+0.12*sin(2.43*i+j), 0.0015), tone * 0.68)
		for y: float in [0.28, 1.67]:
			_board(Vector3(-0.25, y, 0.036), Vector3(0.5, 0.064, 0.021), IRON)
			for x: float in [-0.066, -0.21, -0.45]:
				_board(Vector3(x, y, 0.049), Vector3(0.023, 0.024, 0.009), 0.183)
		_board(Vector3(-0.776, 0.88, 0.035), Vector3(0.075, 0.21, 0.022), 0.044)
		_board(Vector3(-0.772, 0.938, 0.079), Vector3(0.037, 0.036, 0.088), 0.22)
		_board(Vector3(-0.715, 0.938, 0.114), Vector3(0.146, 0.027, 0.033), 0.155)
		_board(Vector3(-0.78, 0.852, 0.047), Vector3(0.013, 0.036, 0.008), CHAR)
