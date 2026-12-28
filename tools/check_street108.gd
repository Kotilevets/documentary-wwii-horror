extends Node3D
const Family := preload("res://src/rendering/village_people.gd")
const Digits := preload("res://src/rendering/digits105.gd")
const Palm := preload("res://src/rendering/palm87.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/street_sweep108.gdshaderinc"
void fragment(){
	bool left=UV.x>.5;
	float side=left?-1.:1.;
	float t=.51+UV.y*2.8;
	vec3 p=vec3(fract(2.*UV.x)*.016*side,.026*t,.0);
	vec3 n=vec3(side,.0,.0);
	vec4 chart=vec4(.0,.0,t,1.);
	vec3 rest=p;
	float shade=sweep108(p,n,chart,left);
	bool ok=p.x*side<=.00864 && abs(p.y-rest.y)<.00001 && abs(p.z)<.00001;
	if(rest.x*side>.00863)ok=ok && shade>.18;
	vec3 pinned=rest;
	float fixed=sweep108(pinned,n,vec4(.0,.0,-.2,1.),left);
	ok=ok && pinned==rest && fixed==.0;
	float other=sweep108(p,-n,chart,left);
	ok=ok && other<.00001;
	COLOR=vec4(shade,ok?1.:.0,1.,1.);
}
"""
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _join(fine: bool, side: float, form: int) -> void:
	var batch := Family.Pattern.new()
	batch.petite=side<.0
	batch.fine=fine
	batch.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch._bind(14)
	Palm.build(batch,side,Family.SKIN,form)
	var data := batch.surface.commit_to_arrays()
	var points: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var join := Palm.Join.new(fine,side)
	var width := join.count+1
	var height := 1+(Palm.Finger.PHASE.size() if fine else Palm.Finger.LOW.size())
	var first := points.size()-5*height*width
	var unmatched := 0
	var mismatch := 0
	for i in 5:
		for k in join.count:
			var id := first+i*height*width+k
			var shared := -1
			for other in first:
				if points[id].distance_squared_to(points[other])<.000000000001:
					shared=other
					break
			if shared<0:
				for other in 4:
					if i==other: continue
					for j in join.count:
						var index := first+other*height*width+j
						if points[id].distance_squared_to(points[index])<.000000000001: shared=index
			if shared<0: unmatched+=1
			elif normals[id].distance_squared_to(normals[shared])>.0001: mismatch+=1
	check(unmatched==0 and mismatch==0 and points.size()<=(4200 if fine else 1000),
			"%s fine %s side %s open %d normal seams %d"%[Palm.Form.keys()[form],fine,side,unmatched,mismatch])


func _lag() -> void:
	var a := Digits.new()
	var b := Digits.new()
	for i in 13:
		var frame := Transform3D(Basis.IDENTITY,Vector3(.32,.0,.56)*(i/120.))
		a.lag108(i/120.,frame,false,.0)
		if i%4==0: b.lag108(i/120.,frame,false,.0)
	check(a.swing108.length()>.009 and a.swing108.distance_to(b.swing108)<.00001,"30 and 120 fps, identical wrist response")
	check(a.lag108(.1,Transform3D.IDENTITY,false,.0)==a.swing108 and a.swing108.length()>.009,"same frame leaves spring alone")
	check(a.lag108(.01,Transform3D.IDENTITY,false,.0).is_zero_approx(),"rewind")
	check(b.lag108(.12,Transform3D.IDENTITY,false,1.).is_zero_approx(),"grip has priority")
	check(a.lag108(.02,Transform3D.IDENTITY,true,.0).is_zero_approx(),"reduced motion")
	for side: float in [-1.,1.]:
		var data := Digits.rays108(Palm.Form.LOOSE,side,false,Transform3D.IDENTITY,Vector3(.018,.014,.0),Vector3(.07,.01,-.025))
		var valid := true
		for i in 5:
			var path := Palm.path(i,side,Palm.Form.LOOSE)
			for k in 3:
				var dv := data[4*i+k+1]-data[4*i+k]
				valid=valid and absf(Vector3(dv.x,dv.y,dv.z).length()-path[k].distance_to(path[k+1]))<.0007
		check(valid,"hinges conserve length, side %s"%side)


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,96)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	for side: float in [-1.,1.]:
		var rays := PackedVector4Array()
		for i in 5:
			for j in 4: rays.append(Vector4(side*.018*i,.026*j,.0,.009))
		mat.set_shader_parameter(&"rays_l108" if side<.0 else &"rays_r108",rays)
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	var varied := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.b<.1: bad+=1
			if pixel.r>.27: varied+=1
	check(image.get_size()==view.size and bad==0 and varied>1000 and varied<12000,
		"GPU pair separation, facing and pinned roots, %d rejected, %d varied"%[bad,varied])
	view.free()


func _run() -> void:
	guard.begin("Street108")
	_lag()
	for fine: bool in [true,false]:
		for side: float in [-1.,1.]:
			for form in Palm.Form.size():
				_join(fine,side,form)
				await get_tree().process_frame
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Street108")
	guard.finish(passed,failed)
