extends Node3D
const Crowd := preload("res://src/rendering/village_people.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passes += int(ok)
	failures += int(not ok)


const Drape := preload("res://src/rendering/garment86.gd")


func _pinch() -> void:
	var g := Drape.new()
	g.tailor(Vector4(-.46,.245,.2,1.),1)
	check(g.nodes.size()==176 and g._length.size()>800,"two connected cloth panels")
	var linked := false
	for k in g._from.size():
		if g._from[k]==111 and g._to[k]==96:
			linked = true
	check(linked,"closed seam")
	g.nodes[100] = g.nodes[95]
	check(g.separate()>0 and g.nodes[100].distance_to(g.nodes[95])>.031,"coincident non-neighbouring folds separate")
	var q := Drape._clear(Vector3(.0,-.31,.0),Vector3.ZERO,Vector3.DOWN,.112,Vector3.FORWARD)
	check(q.is_equal_approx(Vector3(.0,-.31,-.112)),"contact on capsule axis")


func _stable(g: Drape) -> bool:
	for j in g.nodes.size():
		if not g.nodes[j].is_finite() or not g.result[j].is_finite():
			return false
		if g.weight[j]==.0 and g.nodes[j]!=g.rest[j]:
			return false
		if j<Drape.HEM and g._ground.distance_to(g.nodes[j])<-.0001:
			return false
	return true


func _walk(role: String) -> void:
	var p := Actor.new()
	add_child(p)
	p.set_meta("costume",["Октябрь 1942",""])
	p.build(role,1)
	var rig := p._actor
	var g := rig.garment
	var valid := true
	var distance := .0
	var start := Time.get_ticks_usec()
	for i in 50:
		var t := i/30.
		p.position.z = -.041*mini(i,30)
		p.rotation.y = 1.2*smoothstep(.86,1.23,t)
		p.pose(t,.86 if i<30 else .0,.12,.1,Vector3(.1,1.34,-1.7))
		valid = valid and _stable(g)
		distance = maxf(distance,g.result[96].distance_to(g.result[104]))
	print(role," us/pose ",(Time.get_ticks_usec()-start)/50.," nodes ",g.nodes.size()," differential ",distance)
	check(valid and g.nodes.size()>=112 and distance>.002,role+" directional folds, grounded, stitched waist and shoulder")
	var uploaded: PackedVector3Array = rig.fabric.get_shader_parameter("field86")
	check(uploaded==g.result and uploaded.size()==176,role+" per-instance field upload")
	var snapshot := g.nodes.duplicate()
	g.dress(rig,rig.fabric,49./30.,false)
	check(snapshot==g.nodes,role+" paused")
	g.dress(rig,rig.fabric,.1,false)
	check(g.nodes==g.previous,role+" seek clears velocity")
	g.dress(rig,rig.fabric,.2,true)
	check(g.nodes==g.previous,role+" reduced motion maintains contact without inertia")
	p.free()


func _gap(g: Drape) -> float:
	var gap := INF
	for i in range(g.WIDTH,g.HEM):
		for side in 2:
			var p := g.nodes[i]
			var q := Geometry3D.get_closest_point_to_segment(p,g._hip[side],g._knee[side])
			var ankle := Geometry3D.get_closest_point_to_segment(p,g._knee[side],g._foot[side])
			gap = minf(gap,minf(p.distance_to(q),p.distance_to(ankle)))
	return gap


func _road() -> void:
	var p := Road.Prisoner.new()
	add_child(p)
	var fabric := Shader.new()
	fabric.code = Road.CLOTH
	p.fit(Road.PLACES[0][0],fabric,1,Road.Tailor.new().cut(0,1))
	p.extend_rig()
	p.reveal(1.)
	var g := p.garment
	var valid := true
	var lift := .0
	var gap := INF
	for i in 150:
		var t := i/30.
		p.reach(t,t,Vector3(-.08,.14,-.45),Vector3(.63,.41,-.23),.05,false)
		g.dress(p,p.fabric,t,false)
		valid = valid and _stable(g)
		gap = minf(gap,_gap(g))
		lift = maxf(lift,g.result[96].y)
	check(gap>.07,"minimum clearance to thigh and shin centre lines %.4f m"%gap)
	check(valid and lift>.15,"kneeling, rising and kneeling again")
	check(p.fabric.get_shader_parameter("ankle_l86")==p.get_bone_pose_position(9) and p.fabric.get_shader_parameter("hip_r86")==p.get_bone_pose_position(10),"ankle and thigh collision volumes")
	p.free()


func _street(quality: int) -> void:
	var p := Crowd.Walker.new()
	add_child(p)
	var fabric := Shader.new()
	fabric.code = Crowd.Cloth
	p.fit(Crowd.Role.MOTHER,fabric,quality,Crowd.Pattern.new().make(Crowd.Role.MOTHER,quality))
	p.reveal(1.)
	for i in 16:
		p.gait(i*.041,.0,false,i/30.)
	var g := p.garment
	check(g.nodes.size()==176 and _stable(g) and g.result[96].length()>.001 and g.result[162].length()>.001,"walking column, skirt and shawl tier %d"%quality)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0.,1.,22.)
	camera.make_current()
	p.gait(.65,.0,false,.54)
	check(not g._close and p.fabric.get_shader_parameter("rings86")==.0,"far fallback %d"%quality)
	camera.position.z = 2.
	p.gait(.69,.0,false,.57)
	check(g._close and g.nodes==g.previous,"no impulse when approaching %d"%quality)
	camera.free()
	p.free()


func _run() -> void:
	guard.begin("Drape86")
	var quiet := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_pinch()
	for role: String in Actor.STATURE:
		_walk(role)
	for quality in 2:
		_street(quality)
	_road()
	GameState.settings["reduce_motion"] = quiet
	for i in 3:
		await get_tree().process_frame
	guard.end("Drape86")
	guard.finish(passes,failures)
