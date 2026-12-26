extends Node3D
## An illustration of the five aircraft Afonchenko described. Deliberately
## generic single-engine silhouettes. The memoir doesn't identify a type.
const Builder := preload("res://src/rendering/camp_photographer.gd").Joinery
const PAINT := Color(.16,.19,.135,.69)
const LIGHT := Color(.43,.48,.485,.68)
const RED := Color(.78,.069,.043,.66)
var craft: Array[Node3D] = []


func build() -> void:
	var b := Builder.new()
	b.prepare(GameState.graphics_quality())
	var first := Node3D.new()
	b.begin()
	b.tube(Vector3(0,0,-3.95),Vector3(0,0,-.5),.48,PAINT,.701,16)
	b.tube(Vector3(0,0,-.5),Vector3(0,.15,4.87),.70,PAINT,.116,16)
	b.tube(Vector3(0,0,-4.59),Vector3(0,0,-3.94),.045,PAINT,.468,16)
	b.tube(Vector3(0,.59,-1.13),Vector3(0,.62,.48),.32,Color(.093,.134,.15,.41),.45,12)
	b.tube(Vector3(0,.62,.48),Vector3(0,.37,1.73),.45,PAINT,.133,12)
	b.face(Vector3(-.05,.12,3.),Vector3(-.05,1.66,4.15),Vector3(-.05,1.51,4.95),Vector3(-.05,.1,4.8),PAINT)
	for side: float in [-1.,1.]:
		b.face(Vector3(0,0,-1.98),Vector3(side*5.36,.18,-1.375),Vector3(side*5.28,.18,.148),Vector3(0,0,1.13),LIGHT)
		b.face(Vector3(0,.15,3.2),Vector3(side*2.15,.2,3.89),Vector3(side*2.06,.2,4.55),Vector3(0,.15,4.69),LIGHT)
		var center := Vector3(side*3.43,.04,-.479)
		for j in 10:
			var d := Vector3.FORWARD.rotated(Vector3.UP,j*PI/5.)
			var e := Vector3.FORWARD.rotated(Vector3.UP,(j+1)*PI/5.)
			var a := center+d*(.851 if j%2==0 else .355)
			var c := center+e*(.355 if j%2==0 else .851)
			b.face(center,a,a.lerp(c,.5),c,RED)
	b.end(first,"Airframe")
	var prop := Node3D.new()
	first.add_child(prop)
	prop.position.z = -4.23
	b.begin()
	for j in 3:
		var rot := Basis(Vector3.BACK, j*TAU/3.)
		b.box(rot*Vector3(0.,.785,0.),Vector3(.128,1.68,.04),PAINT,rot)
	b.end(prop,"Blades")
	add_child(first)
	craft.append(first)
	for i in 4:
		var next := first.duplicate() as Node3D
		add_child(next)
		craft.append(next)
	pose(0.)


func pose(t: float) -> void:
	for i in 5:
		var p := craft[i]
		var phase := t-2.95
		var bank := 0.
		var turn := 0.
		if i<4:
			p.position = Vector3(36.*phase-absf(i-1.6)*17.,43.+i*2.2,-57.-(i-1.5)*16.)
		else:
			var a := clampf((t-4.12)*.965,0.,TAU)
			turn = a
			bank = -.69*smoothstep(3.88,4.84,t)*(1.-smoothstep(9.58,10.69,t))
			if t>6.1 and t<8.9:
				bank += .50*sin((t-6.1)*TAU/2.8)
			p.position = Vector3(40.*sin(a)+minf(t-4.12,0.)*38.6+maxf(t-4.12-TAU/.965,0.)*38.6,49.,-102.+40.*(1.-cos(a)))
		p.basis = Basis(Vector3.UP,-PI/2.-turn)*Basis(Vector3.BACK,bank)
		(p.get_child(1) as Node3D).rotation.z = 54.*t+i
