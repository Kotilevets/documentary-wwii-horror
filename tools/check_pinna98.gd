extends Node3D
## Inspect the actual shells in local millimetres. Fold heights use the
## anatomical chart. Packed-depth checks use the shader's fixed chart.
const Portrait := preload("res://src/rendering/portrait.gd")
const Pinna := preload("res://src/rendering/pinna92.gd")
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


func _height(shell: PackedVector3Array, x: float, y: float) -> float:
	var distance := INF
	var depth := .0
	for v in shell:
		var here := Vector2(v.x-x,v.y-y).length_squared()
		if here<distance:
			distance=here
			depth=v.z
	return depth


func _check_shell(style: int, side: float, street: bool) -> void:
	var c := Portrait.Carving.new()
	c._role=style
	Pinna.build(c,side,street)
	var shape: Vector4 = Pinna.FORM[style]
	shape.x+=side*.29
	shape.y-=side*.009
	var limit := (Pinna.FAR.find(1.)+1)*24 if street else (Pinna.NEAR.find(1.)+1)*48
	var front := PackedVector3Array()
	var rear := PackedVector3Array()
	var root := INF
	var drift := .0
	var mismatch := .0
	for i in c._points.size():
		var p := c._points[i]*1000.
		var local := Vector2(p.x*side-94.2,p.z+4.)
		var h := (p.y-3.3)/shape.x
		var u := local.dot(Vector2(.56,.8285))
		var x := (u-5.7*h)/(shape.y*(15.8+3.5*h))
		var d := local.dot(Vector2(.8285,-.56))+.194*u
		if i<limit:
			front.append(Vector3(x,h,d))
		elif i<c._points.size()-2:
			rear.append(Vector3(x,h,d))
			if p.y< -8. and p.y> -18.:
				root=minf(root,p.x*side)
		# Street portraits quantize the depth in blue. A change of eye
		# or head pose must not move this sample to the opposite shell.
		var code := floorf((.875+p.z*.0029)*255.)/255.
		var delta := (code-.875)*(1000./2.9)-p.z
		drift=maxf(drift,absf(delta*(.194*.8285-.56)))
		mismatch=maxf(mismatch,absf(delta*.8285/(15.8+3.5*(p.y-3.3)/32.5)))
	var label := "%s %d side %d"%["far" if street else "near",style,int(side)]
	var bridge := _height(front,-.12,.08)-_height(front,-.12,.21)
	var fossa := _height(front,.48,.06)-_height(front,.02,.43)
	check(bridge>1.45 and fossa>3.9,label+" crus and upper bowl %.3f, triangular fossa %.3f mm"%[bridge,fossa])
	var lips := minf(_height(front,-.55,-.14),_height(front,.055,-.39))
	var cleft := lips-_height(front,-.26,-.35)
	check(cleft>4.8 and cleft<9.,label+" intertragic notch %.3f mm"%cleft)
	var roll := _height(front,.82,.345)-_height(front,.69,.265)
	check(roll>4.9 and roll<8. and root<84.,label+" roll %.3f mm and lower root x %.3f mm"%[roll,root])
	var canal := _height(front,-.24,-.16)
	var back := _height(rear,-.24,-.16)
	check(canal-drift>4.35 and back+drift<.35 and drift<.55 and mismatch<.1,
			label+" separate canal and back after packing, depth error %.3f mm"%drift)


func _run() -> void:
	guard.begin("Pinna98")
	for style in 5:
		for street in [true,false]:
			for side: float in [-1.,1.]:
				_check_shell(style,side,street)
			await get_tree().process_frame
	guard.end("Pinna98")
	guard.finish(passed,failed)
