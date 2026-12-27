extends Node3D
## Tin lighter, rolled paper and ash. Reach the flame with the left
## hand and follow the actual moving lips with the other.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const DRAWS := [8.83,15.58,23.88]
const RELEASE := [9.83,16.63,25.18]
var paper := Node3D.new()
var lighter := Node3D.new()
var flame: MeshInstance3D
var ember: MeshInstance3D
var plume: Vapour
var lit := false
var inhale := 0.0


func _ready() -> void:
	paper.name = "Cigarette"
	add_child(paper)
	_part(paper,"Paper",Vector3(0,0.041,0),0.012,0.082,0.83)
	_part(paper,"Ash",Vector3(0,0.089,0),0.013,0.014,0.22)
	ember = _part(paper,"Ember",Vector3(0,0.092,0),0.014,0.009,0.16,true)
	lighter.name = "Lighter"
	add_child(lighter)
	_part(lighter,"Reservoir",Vector3.ZERO,0.036,0.055,0.17)
	_part(lighter,"Collar",Vector3(0,0.028,0),0.037,0.007,0.41)
	_part(lighter,"Striker",Vector3(-0.013,0.036,0),0.014,0.012,0.089).rotation.z = PI/2
	_part(lighter,"Wick",Vector3(0,0.035,0),0.009,0.012,0.062)
	flame = _part(lighter,"Flame",Vector3(0,0.057,0),0.019,0.04,0.88,true)
	flame.mesh.top_radius = 0.001
	plume = Vapour.new(Vapour.Kind.STEAM)
	plume.name = "Smoke"
	add_child(plume)


static func _part(root: Node3D, label: String, at: Vector3, width: float, height: float,
		tone: float, glow := false) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = width/2.0
	tube.bottom_radius = width/2.0
	tube.height = height
	tube.radial_segments = 10
	tube.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone,tone,tone)
	mat.roughness = 0.55
	if glow:
		mat.emission_enabled = true
		mat.emission = Color(1.0,0.78,0.47)
	var shape := MeshInstance3D.new()
	shape.mesh = tube
	shape.material_override = mat
	shape.position = at
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.name = label
	root.add_child(shape)
	return shape


static func breath(t: float) -> float:
	var a := 0.0
	for i in DRAWS.size():
		a += smoothstep(DRAWS[i]-0.45,DRAWS[i]+0.12,t)*(1.0-smoothstep(RELEASE[i]-0.22,RELEASE[i]+0.14,t))
	return a


func pose(man: Runner, t: float, duck: float) -> void:
	var lift := 0.0
	var exhale := 0.0
	for i in DRAWS.size():
		lift += smoothstep(DRAWS[i]-1.24,DRAWS[i]-0.45,t)*(1.0-smoothstep(RELEASE[i],RELEASE[i]+0.89,t))
		var e: float = t-RELEASE[i]
		exhale += smoothstep(0.13,0.51,e)*(1.0-smoothstep(1.28,1.94,e))
	lift *= 1.0-duck
	inhale = breath(t)*(1.0-duck)
	preload("res://src/rendering/performance84.gd").guard_mouth(man._head,t,0.21*(inhale+exhale))
	var lips := man.to_local(man._head.to_global(Vector3(0.012,-0.044,-0.115)))
	var pocket := Vector3(0.141,1.18,-0.218)
	var rest := Vector3(0.298,1.023+0.013*sin(t*1.72)-duck*0.14,-0.341)
	var axis := Vector3(0.34,0.52,-0.78).slerp(Vector3(0.40,-0.12,-0.91),lift).normalized()
	var tip := pocket.lerp(rest,smoothstep(7.13,7.86,t)).lerp(lips,lift)
	tip.z -= 0.108*sin(PI*lift)
	paper.position = tip
	paper.basis = Basis(Quaternion(Vector3.UP,axis))
	paper.visible = t>=7.13
	Arms.reach(man,true,tip+axis*0.042,axis,smoothstep(6.46,7.10,t))
	# Hold the wick just below the end of the paper. Neither the spark
	# nor the ember is a new stealth light.
	var reach := smoothstep(7.72,8.48,t)*(1.0-smoothstep(9.42,10.36,t))*(1.0-duck)
	var end := paper.position+axis*0.092
	lighter.position = (pocket*Vector3(-1,1,1)).lerp(end-Vector3.UP*0.067,reach)
	lighter.position.z -= 0.129*sin(PI*reach)
	lighter.visible = t>=7.71 and t<10.36
	Arms.reach(man,false,lighter.position,Vector3.UP,
			smoothstep(7.03,7.68,t)*(1.0-smoothstep(10.36,10.96,t)))
	flame.visible = t>=8.53 and t<9.40 and duck<0.05
	flame.scale.y = 1.0+0.12*sin(47.0*t)
	lit = t>=8.81
	ember.visible = lit
	ember.material_override.emission_energy_multiplier = 0.40+2.55*inhale
	plume.visible = lit
	if lit:
		_smoke(t,end,lips,exhale*(1.0-duck))


func _smoke(t: float, end: Vector3, lips: Vector3, exhale: float) -> void:
	# Two scales of smoke. A thin helical thread from the tip and short
	# gusts of breath spreading horizontally before they turn upward.
	plume.cloth.set_shader_parameter(&"time",0.31*t)
	var batch := plume.multimesh
	for i in batch.instance_count:
		var wisp := i<12
		var u := fposmod(t*1.13+float(i)/(12.0 if wisp else 9.0),1.0)
		var birth := t-u/1.13
		var seed_value := TAU*fposmod(i*0.618,1.0)
		var radius := 0.011+0.042*u if wisp else 0.042+0.128*u
		var p := end+Vector3(-0.106*u*u,0.49*u,-0.052*u)
		if not wisp:
			p = lips+Vector3(-0.17*u*u,0.24*u*u,-0.46*u-0.042)
		p += radius*Vector3(sin(6.4*birth),0.1*cos(seed_value),cos(6.1*birth))*0.78
		var alpha := (0.32 if wisp else 0.28*exhale)*smoothstep(8.81,9.13,birth)
		alpha *= smoothstep(0.0,0.10,u)*(1.0-smoothstep(0.24,1.0,u))
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*radius),p))
		batch.set_instance_custom_data(i,Color(alpha,0.90,cos(seed_value),sin(seed_value)))
