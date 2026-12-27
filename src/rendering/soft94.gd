extends RefCounted
## Unposed tissue support, independent of geometry LOD and costume.
## x = cheek descent (mm), y = jowl projection (mm), z = fold depth 0..1,
## w = signed fullness. A positive value fills the local +X cheek.
static func profile(age: float, key: float) -> Vector4:
	var u := clampf(age,0.,1.)
	var descent := .09+.51*u+3.01*smoothstep(.22,.96,u)
	var projection := .07+.32*u+2.42*smoothstep(.33,1.,u)
	var crease := .042+.142*u+.697*smoothstep(.15,.89,u)
	return Vector4(descent*(1.+.129*sin(key*2.174)),
			projection*(1.+.17*cos(key*3.79+.15)),
			crease*(1.+.11*cos(key*1.27)),sin(key*1.773+.357))
