extends Node3D
## Sample the actual skin meshes, then check the animated groove, return
## and cavity independently from the other cheek pads on the GPU.
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
const Support := preload("res://src/rendering/soft94.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 action84;
uniform vec2 response89;
uniform vec4 mouth84;
uniform vec3 follow88;
#include "res://src/rendering/shaders/support94.gdshaderinc"
vec3 sample99(vec2 p,out vec3 dx,out vec3 dy){
	vec3 a=vec3(0.), b=vec3(0.), c=vec3(0.);
	fold_pads99(vec2(abs(p.x),p.y),sign(p.x),support94.x,a,b,c);
	dx=vec3(a.y,b.y,c.y)*sign(p.x);
	dy=vec3(a.z,b.z,c.z);
	return vec3(a.x,b.x,c.x);
}
vec3 probe99(vec2 p){
	vec3 dx,dy;
	return sample99(p,dx,dy);
}
void fragment(){
	vec2 p=vec2(120.*UV.x-60.,-64.*UV.y);
	vec2 h=vec2(.02,0.);
	vec3 dx,dy;
	vec3 a=sample99(p,dx,dy);
	vec3 rx=(probe99(p+h)-probe99(p-h))/.04;
	vec3 ry=(probe99(p+h.yx)-probe99(p-h.yx))/.04;
	float area=(1.+dx.x)*(1.+dy.y)-dx.y*dy.x;
	vec3 fine=fold_detail99(p,.15);
	bool ok=length(dx-rx)<.004 && length(dy-ry)<.004 && area>.68 && area<1.46;
	ok=ok && length(a)<2.4 && length(fine.xy)<.47 && fine.z>=0. && fine.z<.22;
	ok=ok && length(fold_detail99(p,4.))==0.;
	if((abs(p.x)<33. && p.y< -28.) || p.y>=-9.) ok=ok && length(a)==0.;
	COLOR=vec4(fine.z*4.,ok?1.:0.,.5+.25*a.z,1.);
}
"""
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


func _skin() -> void:
	for far in [false,true]:
		for i in 5:
			var data := Portrait.Carving.new().build(Shape.SECTIONS.Head,i,far).surface_get_arrays(0)
			var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var left := Vector3i.ZERO
			var right := Vector3i.ZERO
			var clear := true
			for j in verts.size():
				var p := verts[j]*1000.
				var x := absf(p.x)
				if absf(tones[j].b-.176)<.004:
					clear = clear and x<33. and p.y< -28.
				if p.z>=-55. or absf(tones[j].b-.25)>.006 or p.y< -43. or p.y> -14.:
					continue
				var t := (-p.y-14.)*.025
				var d := x-(18.75+t*(28.-11.35*t))
				var band := -1
				if absf(d)<5. and p.y>=-23.: band=0
				if d>4. and d<14. and p.y>=-29.: band=1
				if d>4. and d<14. and p.y< -29. and x>33.: band=2
				if band>=0:
					if p.x<0.: left[band]+=1
					else: right[band]+=1
			var label := " %d far=%s"%[i,far]
			check(clear,"contact strip protected"+label)
			check(left.x>0 and left.y>0 and left.z>0,"left groove and both banks"+label+str(left))
			check(right.x>0 and right.y>0 and right.z>0,"right groove and both banks"+label+str(right))


func _probe() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(240,128)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	patch.material=mat
	patch.size=Vector2(view.size)
	view.add_child(patch)
	var peaks := []
	for pose: Vector4 in [Vector4(.1,0.,0.,0.),Vector4(.75,0.,0.,0.),Vector4(.75,.95,0.,0.),
			Vector4(.75,0.,1.,.6),Vector4(.75,0.,-1.,.1),Vector4(1.,1.,-1.,.8)]:
		mat.set_shader_parameter("support94",Support.profile(pose.x,8.))
		mat.set_shader_parameter("action84",Vector4(pose.y,0.,0.,.43*pose.y))
		mat.set_shader_parameter("cheek98",Vector4(pose.w,pose.z,0.,0.))
		mat.set_shader_parameter("follow88",Vector3(0.,pose.z,pose.w))
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		var peak := .0
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x,y)
				if c.g<.98: bad+=1
				peak=maxf(peak,c.r)
		peaks.append(peak)
		check(image.get_size()==view.size and bad==0,"GPU protected seams, derivatives, filtering %d rejected "%bad+str(pose))
		var base := image.get_pixel(120,12).b
		check(image.get_pixel(166,40).b>base and image.get_pixel(200,68).b<base,"inward groove and outward return "+str(pose))
	check(peaks[1]>peaks[0] and peaks[2]>peaks[1],"depth responds to support and smiling")
	check(peaks[3]<peaks[1] and peaks[4]>peaks[1],"rounding softens and spreading deepens the groove")
	view.free()


func _run() -> void:
	guard.begin("Fold99")
	_skin()
	if DisplayServer.get_name()!="headless":
		await _probe()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Fold99")
	guard.finish(passed,failed)
