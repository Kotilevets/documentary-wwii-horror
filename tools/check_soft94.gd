extends Node3D
## Check the live material profiles, then probe the actual GPU deformation
## and compare its analytic normals with finite differences when available.
const Portrait := preload("res://src/rendering/portrait.gd")
const Support := preload("res://src/rendering/soft94.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Probe := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 mouth84;
uniform vec4 action84;
uniform vec2 response89;
uniform vec3 follow88;
#include "res://src/rendering/shaders/support94.gdshaderinc"
void fragment(){
	vec2 p=vec2(160.*UV.x-80.,20.-128.*UV.y);
	vec2 h=vec2(.02,0.);
	vec3 a=soft_offset94(p);
	vec3 dx=(soft_offset94(p+h)-soft_offset94(p-h))/.04;
	vec3 dy=(soft_offset94(p+h.yx)-soft_offset94(p-h.yx))/.04;
	float area=(1.+dx.x)*(1.+dy.y)-dx.y*dy.x;
	vec3 n=normalize(vec3(.26,.17,-1.));
	vec3 reference=normalize(n-vec3(dot(n,dx),dot(n,dy),0.));
	soft_normal94(n,p,1.);
	bool safe=length(n-reference)<.008 && area>.43 && area<1.78 && length(a)<7.;
	if((abs(p.x)<33. && p.y< -28. && p.y> -64.) || p.y>=13.) safe=safe && length(a)<.0001;
	vec3 cheek=soft_offset94(vec2(53.,-20.));
	vec3 jaw=soft_offset94(vec2(51.,-55.));
	vec3 eye=soft_offset94(vec2(39.,5.));
	safe=safe && cheek.y< -1. && cheek.z>.2 && jaw.z< -.7 && jaw.x>.4 && eye.z< -.35;
	COLOR=safe?vec4(0.,1.,0.,1.):vec4(1.,0.,0.,1.);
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


func _profiles() -> void:
	var seen := {}
	var extremes := Vector2.ZERO
	for key in range(1,65):
		var older := Support.profile(1.,key)
		var child := Support.profile(.08,key)
		var adult := Support.profile(.43,key)
		var valid := older.is_finite() and older==Support.profile(1.,key)
		for axis in 3:
			valid = valid and older[axis]>adult[axis] and adult[axis]>child[axis]
		extremes.x = minf(extremes.x,older.w)
		extremes.y = maxf(extremes.y,older.w)
		valid = valid and child.x<.2 and older.x<4.2 and older.y<3.4 and older.z<1.
		seen[adult] = true
		check(valid,"bounded tissue support for identity "+str(key))
	check(seen.size()==64 and extremes.x<-.92 and extremes.y>.92,"variation on both sides")
	for i in Portrait.AGE87.size():
		var mat := ShaderMaterial.new()
		Portrait.bind_skin(mat,i)
		var profile: Variant = mat.get_shader_parameter(&"support94")
		var expected := Support.profile(Portrait.AGE87[i],float(i+1))
		check(profile is Vector4 and profile.is_equal_approx(expected),"bound tissue "+str(i))


func _geometry() -> void:
	for street in [true,false]:
		for style in 5:
			var mesh := Portrait.Carving.new().build(Figure.SECTIONS.Head,style,street)
			var data := mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var tint: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var safe := true
			var wet := 0
			var seals := 0
			for i in vertices.size():
				var p := vertices[i]*1000.
				if tint[i].b>.65:
					wet+=1
					safe = safe and p.y>=13.
				elif absf(tint[i].b-.176)<.004:
					seals+=1
					safe = safe and absf(p.x)<33. and p.y< -28. and p.y> -64.
			check(wet>0 and seals>0 and safe,"orbital and lip contacts outside support field %s %d"%[street,style])


func _probe() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(160,128)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = Probe
	material.set_shader_parameter("support94",Support.profile(1.,8.))
	patch.material = material
	patch.size = Vector2(view.size)
	view.add_child(patch)
	for sample: Vector4 in [Vector4.ZERO,Vector4(1.,.2,.8,.93),Vector4(.1,.94,.2,-.92)]:
		material.set_shader_parameter("action84",sample)
		material.set_shader_parameter("response89",Vector2(.0,sample.y))
		material.set_shader_parameter("follow88",Vector3(sample.x,0.,sample.z))
		material.set_shader_parameter("mouth84",sample)
		for j in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pixels := view.get_texture().get_image()
		var rejected := 0
		for y in pixels.get_height():
			for x in pixels.get_width():
				var c := pixels.get_pixel(x,y)
				rejected += int(c.g<.9 or c.r>.1)
		check(pixels.get_size()==view.size and rejected==0,"GPU shape and normals, rejected %d at "%rejected+str(sample))
	view.free()


func _run() -> void:
	guard.begin("Soft94")
	_profiles()
	_geometry()
	if DisplayServer.get_name()!="headless":
		await _probe()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Soft94")
	guard.finish(passed,failed)
