extends RefCounted
## Each hand has a fast and a slow tendon response. The two sides of the
## palm sample them in opposite order on opening and closing.
const Palm := preload("res://src/rendering/palm87.gd")
const EMPTY := Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
static var hinges := PackedVector3Array()
var time := -INF
var fast := .0
var slow := .0
var flex := .0
var axis := Vector3.ZERO

static func bind(mat: ShaderMaterial) -> void:
	if hinges.is_empty():
		for form in [Palm.Form.LOOSE,Palm.Form.REACH]:
			for i in 5:
				hinges.append_array(Palm.path(i,1.,form).slice(0,3))
	mat.set_shader_parameter(&"hinges105",hinges)


func solve(t: float, goal: float, frame: Basis, quiet: bool) -> Vector3:
	var dt := t-time
	goal=clampf(goal,-.54,1.)
	if quiet or dt<.0 or dt>.24:
		fast=goal
		slow=goal
		flex=.0
	elif dt>.0:
		# Dorsal excursion trails the angular velocity of the forearm.
		var speed := clampf((frame.y-axis).dot(frame.z)/dt,-5.,5.)
		flex=lerpf(flex,-.021*speed,1.-exp(-14.*dt))
		fast=lerpf(fast,goal,1.-exp(-31.*dt))
		slow=lerpf(slow,goal,1.-exp(-13.*dt))
	else:
		return Vector3(fast*.018,slow*.014,flex*.08)
	axis=frame.y
	time=t
	# Keep the original material control in metres.
	return Vector3(fast*.018,slow*.014,flex*.08)
