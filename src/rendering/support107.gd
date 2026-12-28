extends RefCounted
## Finite sleeve, rounded at the cuff. Used only when building static hands.
var end: Vector3
var axis: Vector3
var span: float
var radius: float


func _init(elbow: Vector3, wrist: Vector3, width: float) -> void:
	end=wrist
	axis=elbow.direction_to(wrist)
	span=elbow.distance_to(wrist)
	radius=width


func sample(p: Vector3) -> Vector4:
	var h := (p-end).dot(axis)
	var radial := p-end-axis*h
	var top := maxf(h,-span-h)
	var rim := Vector2(radial.length()-radius,top)+Vector2.ONE*.004
	var away := rim.max(Vector2.ZERO)
	var d := away.length()+minf(.0,maxf(rim.x,rim.y))-.004
	if away.is_zero_approx(): away=Vector2.RIGHT if rim.x>rim.y else Vector2.DOWN
	var n := radial.normalized()*away.x+axis*away.y*(1. if h>=-span*.5 else -1.)
	n=n.normalized() if not n.is_zero_approx() else axis
	return Vector4(n.x,n.y,n.z,d)


func seat(p: Vector3, margin: float) -> Vector3:
	# Fingers approaching the cuff from beyond the wrist glide along
	# the end plane together. Switching between shortest push directions
	# at the middle of a joint can flip two neighbouring sections.
	var h := (p-end).dot(axis)
	if h<margin and h>-.75*radius:
		var distance := (p-end-axis*h).length()
		var fade := 1.-smoothstep(radius+margin,radius+margin+.014,distance)
		p+=axis*(margin-h)*fade
	var hit := sample(p)
	return p+Vector3(hit.x,hit.y,hit.z)*maxf(.0,margin-hit.w)
