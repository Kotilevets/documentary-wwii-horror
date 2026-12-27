extends Node3D
const Family := preload("res://src/rendering/village_people.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Wall := preload("res://src/rendering/garrison_leaf.gd")
const Palm := preload("res://src/rendering/palm87.gd")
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


func _surface(form: int, side: float, small: bool, fine: bool) -> void:
	var batch := Family.Pattern.new()
	batch.petite=small
	batch.fine=fine
	batch.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch._bind(13 if side<.0 else 14)
	Palm.build(batch,side,Family.SKIN,form)
	var mesh := batch.surface.commit().surface_get_arrays(0)
	var offset := Palm.frame(form,side).affine_inverse()
	var dynamic := form in [Palm.Form.PAPER,Palm.Form.BREAD]
	var bad := 0
	var compressed := 0
	var raised := 0
	var shaded := 0
	var minimum := INF
	var free := 0
	for i in mesh[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = offset*mesh[Mesh.ARRAY_VERTEX][i]
		var normal: Vector3 = mesh[Mesh.ARRAY_NORMAL][i]
		var c: Color = mesh[Mesh.ARRAY_COLOR][i]
		var uv: Vector2 = mesh[Mesh.ARRAY_TEX_UV][i]
		if not p.is_finite() or not normal.is_finite():
			bad+=1
		var d := Palm.gap(p,form,side,small)
		minimum=minf(minimum,d)
		if dynamic:
			if uv.y*side<8.999: bad+=1
			var mm := (c.b*255.-128.)/44.
			if absf(mm)>2.7: bad+=1
			compressed+=int(mm>.1)
			raised+=int(mm<-.1)
			shaded+=int(c.g>.24)
			free+=int(c.g<.01 and absf(mm)<.05)
	var key := "%d side %d child %s fine %s"%[form,side,small,fine]
	check(bad==0 and minimum>-.00005,"%s support %.4f mm"%[key,minimum*1000.])
	if dynamic:
		check(compressed>0 and raised>0 and shaded>0 and free>0,
				"%s squeezed %d bulged %d shaded %d free %d"%[key,compressed,raised,shaded,free])


func _handoff() -> void:
	var yard := Road.new()
	yard.attach(self)
	var crumb := yard._piece.material_override
	var data := yard._piece.mesh.surface_get_arrays(0)
	var peak := Vector3.ZERO
	var tagged := 0
	for tag: Vector2 in data[Mesh.ARRAY_TEX_UV2]:
		tagged+=int(tag!=Vector2.ZERO)
	check(tagged==0,"loaf does not inherit moving skirt or leg collisions")
	for c: Color in data[Mesh.ARRAY_COLOR]:
		if c.a<.88:
			peak=peak.max(Vector3(c.g,c.b,(c.a-.7)*4.))
	check(peak.x>.12 and peak.y>.12 and peak.z>.12,"three separate receiver masks "+str(peak))
	for item: Array in [[.1,Vector3.ZERO],[2.,Vector3.RIGHT],[5.,Vector3(.0,1.,1.)]]:
		yard.pose(item[0],item[0])
		check(crumb.get_shader_parameter("crust88")==item[1],"bread pressure "+str(item[0]))
	yard.pose(3.57,3.57)
	var both: Vector3 = crumb.get_shader_parameter("crust88")
	check(both.x>.9 and both.y>.9 and both.z>.0 and both.z<both.y,"three hands overlap")
	yard.pose(5.1,5.1)
	yard.pose(3.57,3.57)
	check(crumb.get_shader_parameter("crust88")==both,"bread pressure survives seek")
	yard.free()
	var wall := Wall.new()
	wall.attach(self)
	for item: Array in [[.2,.0,.0],[1.8,1.,1.],[2.65,1.,.0],[4.,.0,.0]]:
		wall.pose(item[0],item[0])
		var upper: Vector4 = wall._edge_shades[0].get_shader_parameter("fingers88")
		var lower: Vector4 = wall._edge_shades[1].get_shader_parameter("fingers88")
		check(is_equal_approx(upper.w,item[1]) and is_equal_approx(lower.w,item[2]),"paper pressure "+str(item[0]))
	wall.free()


func _run() -> void:
	guard.begin("Pads88")
	for fine in [true,false]:
		for side: float in [-1.,1.]:
			_surface(Palm.Form.BREAD,side,true,fine)
			_surface(Palm.Form.PAPER,side,true,fine)
		_surface(Palm.Form.BREAD,-1.,false,fine)
		for form: int in [Palm.Form.COVER,Palm.Form.STOCK,Palm.Form.BUNDLE,Palm.Form.CUP]:
			_surface(form,1.,false,fine)
	_handoff()
	for i in 8:
		await get_tree().process_frame
	guard.end("Pads88")
	guard.finish(passes,failures)
