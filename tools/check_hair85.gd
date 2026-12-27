extends Node
## Explicit scene time drives the simulation, including cuts and repeated poses.
const Hair := preload("res://src/rendering/hair84.gd")
const Sim := Hair.Dynamics
const Actor := preload("res://src/rendering/neighbours77.gd")
const Road := preload("res://src/rendering/road_refuge.gd")
const Summer := preload("res://src/rendering/fishing_father.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _test_rate(rate: int) -> Vector3:
	var spring := Sim.new()
	spring.braided = true
	var bounds := true
	var separate := .0
	for i in rate+1:
		var t := float(i)/rate
		var head := Transform3D(Basis(Vector3.UP,.83*smoothstep(.15,.43,t)),Vector3(.0,.018*sin(9.*t),-.13*t))
		spring.advance(t,head,false,1.)
		separate = maxf(separate,spring.tip[0].distance_to(spring.tip[1]))
		for side in 2:
			bounds = bounds and spring.mid[side].length()<=.01401 and spring.tip[side].length()<=.02301
		bounds = bounds and spring.locks.length()<=.00451
	check(bounds,"tethers and strand limits at %d FPS"%rate)
	check(separate>.004,"opposite plait movement at %d FPS"%rate)
	var value := spring.tip[0]
	check(spring.mid[0].distance_to(value)>.0001,"non-rigid arc")
	var frame: Transform3D = spring._head
	for i in 2*rate:
		spring.advance(1.+float(i+1)/rate,frame,false,.0)
	check(spring.tip[0].length()<.0001 and spring.mid[0].length()<.0001,"settles")
	return value


func _mechanics() -> void:
	var a := _test_rate(30)
	var b := _test_rate(60)
	check(a.distance_to(b)<.003,"same movement at both rates")
	var centre := Vector3(.0,-.209,.0)
	var contact := Sim.separate(centre+Vector3(.1,.04,.0),centre,Vector3.RIGHT,.09)
	check(is_equal_approx(contact.y,centre.y+.09),"shoulder contact clearance")
	var spring := Sim.new()
	spring.braided = true
	var head := Transform3D(Basis(Vector3.BACK,.36),Vector3.ZERO)
	for i in 40:
		spring.advance(i/40.,head,false,.0)
	check(spring.tip[1].x<-.005,"gravity in tilted head frame")
	spring.advance(2.,Transform3D.IDENTITY,false,.0)
	check(spring.tip[1].is_zero_approx(),"no impulse after skip")
	for i in 40:
		spring.advance(2.+i/40.,Transform3D.IDENTITY,false,1.)
	check(spring.locks.length()>.0004,"outdoor gust")
	spring.advance(3.,Transform3D.IDENTITY,true,1.)
	check(spring.locks.is_zero_approx() and spring.tip[1].is_zero_approx(),"motion disabled")
	for style in [Hair.Style.CAP,Hair.Style.SCARF,Hair.Style.STRAW,Hair.Style.BONNET,Hair.Style.BOY]:
		var data := Hair.new().bake(style,Color.WHITE,true).surface_get_arrays(0)
		var anchors := 0
		var free := 0
		var high := 0
		for i in data[Mesh.ARRAY_VERTEX].size():
			if data[Mesh.ARRAY_COLOR][i].a<=.888:
				anchors+=1
			else:
				free+=1
				if data[Mesh.ARRAY_VERTEX][i].y>.067:
					high+=1
		check(anchors>100 and free>30 and (style==Hair.Style.BOY or high==0),"secured roots and loose ends, style %d"%style)


func _live() -> void:
	var actor := Actor.new()
	add_child(actor)
	actor.build("girl",1)
	var fabric: ShaderMaterial = actor._actor.fabric
	var target := Vector3(.0,1.3,-1.7)
	for i in 24:
		actor.rotation.y = .48*smoothstep(.04,.52,i/60.)
		actor.pose(i/60.,.42,.0,.0,target)
	var left: Vector3 = fabric.get_shader_parameter("braid_tip84")
	var right: Vector3 = fabric.get_shader_parameter("right_tip85")
	check(left.distance_to(right)>.0002,"walker turns with two plaits")
	actor.pose(23./60.,.42,.0,.0,target)
	check(left==fabric.get_shader_parameter("braid_tip84"),"paused")
	actor.pose(.01,.0,.0,.0,target)
	check(fabric.get_shader_parameter("braid_tip84")==Vector3.ZERO,"seek reset")
	actor.free()
	var r := Road.new()
	var stage := Node3D.new()
	add_child(stage)
	r.attach(stage)
	for i in 13:
		r.pose(i/30.,.0,i/30.)
	var driver: Sim = r._pair._locks.get_meta(&"dynamics85")
	for i in 2:
		check(driver.tip[i].length()>.0004 and r._pair._bows[i].position==driver.tip[i],"road knot %d follows tip"%i)
	GameState.settings["reduce_motion"] = true
	r.pose(.58,.0,.58)
	check(driver.tip[0].is_zero_approx() and driver.tip[1].is_zero_approx(),"road reduced motion")
	GameState.settings["reduce_motion"] = false
	stage.free()
	var father := Summer.new()
	add_child(father)
	father.build(1)
	for i in 11:
		father.sample(2.+i/30.,.1,.6,.33,.31,false)
	var locks: Sim = father._head.get_node("Locks").get_meta("dynamics85")
	check(locks.locks.length()>.0001,"breeze under fishing hat")
	father.sample(2.4,.1,.6,.33,.31,true)
	check(locks.locks.is_zero_approx(),"still photograph")
	father.free()


func _run() -> void:
	guard.begin("Hair85")
	var reduced := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_mechanics()
	_live()
	GameState.settings["reduce_motion"] = reduced
	for i in 4:
		await get_tree().process_frame
	guard.end("Hair85")
	guard.finish(passed,failed)
