extends RefCounted
## Coordinates in the garrison yard. The clock moves over arc length so
## a corner, or a longer road segment, never changes the stride frequency.
var _path := Curve3D.new()
var length: float
var yaw := 0.0


func _init(points: Array[Vector2]) -> void:
	_path.bake_interval = 0.045
	for i in points.size():
		var p := Vector3(points[i].x,0,points[i].y)
		if i == 0 or i == points.size()-1:
			_path.add_point(p)
			continue
		var incoming := points[i]-points[i-1]
		var outgoing := points[i+1]-points[i]
		var radius := minf(0.58,0.38*minf(incoming.length(),outgoing.length()))
		var a := Vector3(incoming.x,0,incoming.y).normalized()*radius
		var b := Vector3(outgoing.x,0,outgoing.y).normalized()*radius
		_path.add_point(p-a,Vector3.ZERO,a*0.67)
		_path.add_point(p+b,-b*0.67)
	length = _path.get_baked_length()


func sample(d: float) -> Vector3:
	var t := clampf(d,0,length)
	var p := _path.sample_baked(t)
	var tangent := _path.sample_baked(minf(length,t+0.29))-_path.sample_baked(maxf(0.0,t-0.09))
	yaw = atan2(-tangent.x,-tangent.z)
	p.y = 0.021*(1.0-smoothstep(1.43,1.58,absf(p.x)))
	if p.x < -5.73:
		p.y = 0.066*(1.0-smoothstep(-6.31,-5.81,p.x))
	return p


# Passing the hut on the road side also leaves the patrol's turning
# point at (1.5,-50) and the centre of the checkpoint clear.
static func from_room(side: int) -> Array[Vector2]:
	var route: Array[Vector2] = [Vector2(-7.18,-51.95),Vector2(-5.09,-51.95),
			Vector2(-3.13,-49.13),Vector2(-2.01,-48.12)]
	if side == 0:
		route.append_array([Vector2(-1.61,-47.38),Vector2(-1.53,-45.37)])
	else:
		route.append_array([Vector2(1.48,-48.04),Vector2(1.53,-45.37)])
	return route


static func to_kitchen(side: int) -> Array[Vector2]:
	var route: Array[Vector2] = []
	if side == 0:
		route.append_array([Vector2(-2.8,-45.2),Vector2(-2.65,-46.71),
				Vector2(-1.69,-47.39),Vector2(2.44,-47.39)])
	else:
		route.append_array([Vector2(3.43,-44.86),Vector2(2.82,-46.99)])
	route.append_array([Vector2(2.85,-48.38),Vector2(2.85,-55.15),Vector2(4.01,-56.84),
		Vector2(7.81,-60.44),Vector2(9.03,-63.54),Vector2(9.13,-70.98),
		Vector2(10.47,-72.07),Vector2(11.98,-72.07),Vector2(12.05,-74.35)])
	route.append(Vector2(12.44 if side == 0 else 11.51,-77.21))
	return route
