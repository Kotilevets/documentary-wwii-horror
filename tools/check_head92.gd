extends Node3D
## Validate the continuous surface before the eyelids, ears and lips are attached.
## Coordinates here are in millimetres.
const Portrait := preload("res://src/rendering/portrait.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _loft(style: int, street: bool) -> void:
	var c := Portrait.Carving.new()
	var mesh := c.build(Figure.SECTIONS.Head,style,street)
	var count := 56 if street else 128
	var rings := c._profile.size()
	var pole := count*rings
	var label := "style %d %s"%[style,"street" if street else "near"]
	var points: PackedVector3Array = c._points
	var normals: PackedVector3Array = c._normals
	var ids: PackedInt32Array = c._ids
	var min_area := INF
	var valid := true
	var tip := 0.
	var laterals := Vector2.ZERO
	var hollow := Vector2.ZERO
	var crest := 0.
	var levels := 0
	var max_jump := 0.
	for j in rings:
		var y := 1000.*float(c._profile[j][0])
		levels+=int(y>=-21.1 and y<=-10.9)
		for i in count:
			var k := j*count+i
			var p := points[k]*1000.
			valid=valid and p.is_finite() and normals[k].is_normalized()
			if j>=1:
				valid=valid and p.y>points[k-count].y*1000.
			if j>0 and y>92.:
				max_jump=maxf(max_jump,normals[k].angle_to(normals[k-count]))
			# Test actual nasal geometry on both sides, independent of tint.
			var side := int(p.x>0.)
			if absf(p.x)<5. and absf(y+7.)<5.:
				tip=maxf(tip,-p.z)
			if absf(absf(p.x)-14.5)<3.8 and absf(y+11.5)<1.9:
				laterals[side]=maxf(laterals[side],-p.z)
			if p.z< -85. and absf(absf(p.x)-10.6)<2. and absf(y+16.)<1.4:
				hollow[side]=maxf(hollow[side],p.z+125.)
			if y>122.:
				crest=maxf(crest,p.y)
	for k in range(0,(rings-1)*count*6+count*3,3):
		var a := points[ids[k]]
		var b := points[ids[k+1]]
		var d := points[ids[k+2]]
		var area := (d-a).cross(b-a).length()*500000.
		min_area=minf(area,min_area)
	check(valid and min_area>.002,label+" monotone sections, min area %.4f mm²"%min_area)
	check(crest<125.95 and points[pole].is_equal_approx(Vector3(.0,.126,.012)) and
		normals[pole]==Vector3.UP and max_jump<.59,label+" shared crown, max turn %.3f"%max_jump)
	var depth := laterals+hollow-Vector2.ONE*125.
	check(tip>122. and tip<129. and levels>=(5 if street else 9) and
		depth.x>3. and depth.y>3. and depth.x<18. and depth.y<18.,label+" tip %.2f and alae %.2f / %.2f"%[tip,depth.x,depth.y])
	check(mesh.get_surface_count()==1 and points.size()<(6500 if street else 19500),
		label+" one surface, %d vertices, %d rings"%[points.size(),rings])


func _run() -> void:
	guard.begin("Head92")
	for style in 5:
		for street in [true,false]:
			_loft(style,street)
			await get_tree().process_frame
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=Father.FACE
	var shapes := {}
	for face in Portrait.Cast.size():
		Portrait.bind_skin(mat,face)
		var form: Vector4 = mat.get_shader_parameter("sculpt92")
		check(form==Portrait.SCULPT92[face] and not shapes.has(form),
			str(Portrait.Cast.keys()[face])+" distinct relief")
		shapes[form]=true
	var profile: Array = Figure.SECTIONS.Head.duplicate(true)
	var a := Portrait.make(profile,0)
	var same := Portrait.make(Figure.SECTIONS.Head,0)
	profile[0]=[-.13,.027,.039,.011]
	var other := Portrait.make(profile,0)
	check(a==same and a!=other and a.get_aabb()!=other.get_aabb(),"costume cut does not leak into the shared mesh")
	guard.end("Head92")
	guard.finish(passed,failed)
