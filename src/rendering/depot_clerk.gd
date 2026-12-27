extends "res://src/rendering/supply_runner.gd"
## The storekeeper holds the manifest with his other hand while putting
## down the lantern. Keep every grip in the runner's unscaled local frame.
const Tools := preload("res://src/rendering/clerk_tools.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const SHELF := Vector3(-0.55,0.704+Tools.FOOT,-0.285)
const SIGN_START := 16.83
const SIGN_END := 18.39
var lantern := Node3D.new()
var paper := Node3D.new()
var pencil := Node3D.new()
var ink := 0.0
var _mark := ImmediateMesh.new()
var _graphite := StandardMaterial3D.new()
var _points := PackedVector3Array()
var _last_time := INF
var _written := -1.0


func _ready() -> void:
	super()
	name = "Storekeeper"
	gear.bottle.hide()
	gait._visual.get_node("Helmet").hide()
	gait._visual.get_node("Cap").show()
	var face := _head.material_override as ShaderMaterial
	face.set_shader_parameter(&"physique",Vector4(7,3,4,0))
	face.set_shader_parameter(&"grooming",Vector4(57,0.46,4,2))
	preload("res://src/rendering/patrol_roster.gd").finish94(face, "depot_clerk")
	face.set_shader_parameter(&"features",Vector4(55,0.87,1,-2))
	gait._patrol.manner = Vector4(2.4,0.75,0.88,0.69)
	lantern.name = "HandLamp"
	paper.name = "Waybill"
	pencil.name = "Pencil"
	add_child(lantern)
	add_child(paper)
	add_child(pencil)
	Tools.new().fit(lantern,paper,pencil,_head)
	var line := MeshInstance3D.new()
	line.name = "Signature"
	line.mesh = _mark
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.add_child(line)
	_graphite.albedo_color = Color(0.021,0.018,0.014)
	_graphite.cull_mode = BaseMaterial3D.CULL_DISABLED
	_path()


static func _window(t: float, a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func pose(t: float, dt: float, alert: float, latch: Vector3) -> void:
	if t < _last_time or t-_last_time>0.3:
		gait.rest()
		Arms.clear(self)
	_last_time = t
	var rest := _window(t,6.1,6.90,20.64,21.28)
	var transfer := _window(t,6.50,7.52,19.86,20.63)
	var verify := _window(t,7.40,8.05,9.78,10.36)
	var look := _window(t,9.61,10.79,11.44,12.58)
	var check := _window(t,12.35,13.43,14.31,15.15)
	var sign := _window(t,15.17,16.28,18.79,19.6)
	var duck := maxf(_window(alert,0.69,0.91,1.05,1.43),_window(alert,5.08,5.32,5.91,6.49))
	var shift := 0.43*_window(t,6.21,6.77,7.02,7.55)+0.43*_window(t,20.05,20.56,20.77,21.21)
	var bend := maxf(shift,0.38*check+0.08*verify+0.18*look+0.12*sign)
	var open := _window(t,10.35,11.00,11.82,12.03)
	var scan := _window(t,8.68,9.04,9.45,9.79)
	var nod := _window(t,21.82,22.07,22.14,22.45)
	var watch := 0.20*scan + 0.14*check*sin(t*3.4) + 0.13*shift
	watch += 0.13*sin(1.63*t)*(1.0-transfer)
	var bow := 0.12+0.43*verify+0.43*sign+0.34*look+0.21*check+0.34*nod+shift*0.52
	bend = maxf(bend,duck*0.59*(1.0-open))
	gait.brace = Vector4(bend,0,0,0)
	gait.look_towards(watch,-bow)
	gait._physics_process(maxf(dt,0.0001))
	_expression(dt,duck,bend,watch)
	gear.advance(dt,gait.cycle_fraction(),minf(1.0,gait.speed/1.36),gait.speed,false)
	var walk := minf(1.0,gait.speed/1.36)
	var swing := sin(gait.cycle_fraction()*TAU)*walk
	_lamp(rest,swing)
	_note(transfer,verify,sign,swing)
	_sign(t)
	var bail := lantern.transform*Tools.GRIP
	var edge := paper.transform*Vector3(-Tools.EDGE_X,-0.018,0)
	var swap := _window(t,6.93,7.65,19.93,20.60)
	var palm := bail.lerp(edge,swap)
	palm.y += 0.128*sin(PI*swap)
	var dir := (lantern.basis.x).slerp(paper.basis.y,swap)
	Arms.reach(self,false,palm,dir,1.0)
	var grip := paper.transform*Vector3(Tools.EDGE_X,-0.018,0)
	var axis := paper.basis.y
	var hold := 1.0-_window(t,7.71,8.16,19.48,19.84)
	if open > 0.0:
		hold = open
		grip = to_local(latch)
		axis = Vector3.LEFT
	elif t>14.68 and t<19.48:
		hold = _window(t,14.68,15.53,19.32,19.48)
		grip = pencil.transform*(Vector3.UP*0.052)
		axis = -pencil.basis.y
	Arms.reach(self,true,grip,axis,hold)


func _lamp(rest: float, swing: float) -> void:
	var hand := Vector3(-0.326,0.899+0.022*absf(swing),-0.18+0.092*swing)
	lantern.position = hand.lerp(SHELF,rest)+0.087*Vector3.UP*sin(PI*rest)
	lantern.rotation = Vector3(-0.116*swing,0.16,0.035)*(1.0-rest)


func _note(transfer: float, verify: float, sign: float, swing: float) -> void:
	var pos := Vector3(0.227,1.14,-0.272-0.047*swing)
	var face := Vector3(-0.22,-0.18,-0.11)
	pos = pos.lerp(Vector3(-0.241,1.19,-0.277),transfer)
	pos.y += 0.104*sin(PI*transfer)
	pos.z -= 0.059*sin(PI*transfer)
	face = face.lerp(Vector3(-0.39,0.28,0.12),transfer)
	pos = pos.lerp(Vector3(-0.092,1.325,-0.354),verify)
	face = face.lerp(Vector3(-0.62,0.11,0.025),verify)
	pos = pos.lerp(Vector3(-0.125,1.366,-0.397),sign)
	face = face.lerp(Vector3(-0.87,0.04,0.046),sign)
	paper.position = pos
	paper.rotation = face


func _sign(t: float) -> void:
	ink = clampf((t-SIGN_START)/(SIGN_END-SIGN_START),0,1)
	var end := _stroke(ink)
	var head := global_transform.affine_inverse()*_head.global_transform
	var ear := head*Vector3(0.108,0.014,0.080)
	var take := _window(t,15.54,16.80,18.40,19.34)
	var lift := sin(PI*take)
	var tip := ear.lerp(paper.transform*end,take)
	tip += Vector3(0.108,0.019,-0.063)*lift
	var axis := head.basis*Vector3(0.024,0.213,-0.977).normalized()
	axis = axis.slerp(Vector3(0.677,0.640,0.364).normalized(),take)
	pencil.position = tip
	pencil.basis = Basis(Quaternion(Vector3.UP,axis))


# One line on the local paper surface. Both pencil and mark sample the
# same path, including the incomplete last segment at low frame rates.
func _path() -> void:
	var points := PackedVector2Array([
		Vector2(-61,-93),Vector2(-45,-76),Vector2(-54,-104),Vector2(-39,-80),
		Vector2(-40,-99),Vector2(-24,-75),Vector2(-31,-102),Vector2(-18,-87),
		Vector2(-13,-97),Vector2(-6,-86),Vector2(-12,-94),Vector2(-4,-95),
		Vector2(9,-75),Vector2(7,-79),Vector2(0,-96),Vector2(13,-86),
		Vector2(10,-95),Vector2(23,-85),Vector2(31,-94),Vector2(45,-85),
		Vector2(21,-102),Vector2(-33,-105),Vector2(32,-100),Vector2(65,-96)])
	for i in points.size()-1:
		for j in 6:
			var p := points[i].cubic_interpolate(points[i+1],points[maxi(i-1,0)],
					points[mini(i+2,points.size()-1)],j/6.0)
			_points.append(Vector3(p.x*0.001,p.y*0.001,Tools.INK_Z))
	_points.append(Vector3(0.065,-0.096,Tools.INK_Z))


func _stroke(progress_ink: float) -> Vector3:
	var t := progress_ink*(_points.size()-1)
	var n := mini(floori(t),_points.size()-2)
	var end := _points[n].lerp(_points[n+1],t-n)
	if _written == progress_ink:
		return end
	_written = progress_ink
	_mark.clear_surfaces()
	if progress_ink>0:
		_mark.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,_graphite)
		for j in n+2:
			var pos := _points[j] if j<=n else end
			var edge := _points[mini(j+1,_points.size()-1)]-_points[maxi(0,j-1)]
			var normal := Vector3(edge.y,-edge.x,0).normalized()*0.00113
			_mark.surface_set_normal(Vector3.BACK)
			_mark.surface_add_vertex(pos-normal)
			_mark.surface_set_normal(Vector3.BACK)
			_mark.surface_add_vertex(pos+normal)
		_mark.surface_end()
	return end
