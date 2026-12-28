extends Node3D
## Contact pass in isolation and with real posed landing points.
const Cycle := preload("res://src/rendering/respiration103.gd")
const MASK := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
#include "res://src/rendering/shaders/scapula103.gdshaderinc"
void fragment(){
	float a=UV.x*6.2831853;
	float r=.035+.038*UV.y;
	mat4 f=mat4(vec4(cos(a)*r,0.,sin(a)*r,0.), vec4(.0,.081,.0,.0),
		vec4(-sin(a)*.053,0.,cos(a)*.053,0.),vec4(.02,.4,.01,1.));
	vec3 edge=(f*vec4(0.,0.,-1.,1.)).xyz;
	float skin=neck_contact103(edge,f,false);
	float high=neck_contact103(edge+vec3(0.,.094,0.),f,false);
	float cut=neck_contact103(edge,f,true);
	bool safe=skin>.44 && high<.001 && cut<.015;
	safe=safe && neck_contact103(edge,mat4(1.),false)==.0;
	safe=safe && visibility103(skin,vec3(0.,.0,-13.))>.999;
	vec3 origin=vec3(0.,.15,.0);
	vec3 stop=vec3(0.,-.13,.0);
	vec3 normal=vec3(-1.,0.,0.);
	float blocked=capsule103(vec3(.96*r,.0,.0),normal,origin,stop,r);
	float free_panel=capsule103(vec3(2.*r,.0,.0),normal,origin,stop,r);
	float other=capsule103(vec3(.96*r,.0,.0),-normal,origin,stop,r);
	safe=safe && blocked>.38 && free_panel==0. && blocked>other+.2;
	safe=safe && capsule103(edge,normal,origin,origin,r)==.0;
	// The tilted normal must remain orthogonal to the two displaced
	// tangents even with one shoulder higher than the other.
	vec3 back=vec3((UV.x-.5)*.51,(UV.y-.5)*.41,.138);
	vec3 nx=vec3(.0,.0,1.);
	vec3 ny=nx,blade_n=nx;
	vec3 bx=back+vec3(.00005,0.,0.);
	vec3 by=back+vec3(0.,.00005,0.);
	blade103(back,blade_n,vec3(0.),.204,-1.,.82,.66);
	blade103(bx,nx,vec3(0.),.204,-1.,.82,.66);
	blade103(by,ny,vec3(0.),.204,-1.,.82,.66);
	safe=safe && abs(dot(normalize(bx-back),blade_n))<.003 && abs(dot(normalize(by-back),blade_n))<.003;
	float band=capsule103(vec3(r*(.7+UV.x),.0,.0),normal,origin,stop,r);
	COLOR=vec4(skin,safe?1.:0.,band,1.);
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


func _cycles() -> void:
	var valid := true
	var step_max := .0
	var different := .0
	for young in [true,false]:
		for offset in [.0,.281,1.73,5.1]:
			var last := Cycle.cycle(.0,offset,.3,.2,young,false)
			for i in 1440:
				var clock := i/60.
				var wave := Cycle.cycle(clock,offset,.3,.2,young,false)
				valid = valid and wave.is_finite() and minf(wave.x,wave.y)>=0. and maxf(wave.x,wave.y)<=1.15
				different = maxf(different,absf(wave.x-wave.y))
				step_max = maxf(step_max,last.distance_to(wave))
				last = wave
	check(valid and different>.09 and step_max<.055,"continuous delayed motion, maximum step "+str(step_max))
	check(Cycle.cycle(7.,.3,1.,1.,true,true)==Vector2.ZERO,"reduced motion")
	var rest := Cycle.cycle(100000.,1.,.0,.0,false,false)
	check(rest.distance_to(Cycle.cycle(100000.,1.,.01,.0,false,false))<.01,"no phase jump on exertion")
	check(Cycle.cycle(200.,.55,.3,.0,true,false)==Cycle.cycle(200.,.55,.3,.0,true,false),"replay")


func _hands() -> void:
	var dad := preload("res://src/rendering/fishing_father.gd").new()
	add_child(dad)
	dad.build(2)
	var chest := dad._chest
	var shirt := chest.get_meta(&"_stage_jacket102") as MeshInstance3D
	var ready103 := true
	var span := .0
	var starts := [Vector3.ZERO,Vector3.ZERO]
	for i in 12:
		var t := i/11.
		dad.sample(t*6.,.52,.62,t,.23,false)
		var ring: Vector4 = shirt.get_instance_shader_parameter(&"neck_ring103")
		ready103 = ready103 and ring.w>.06 and ring.y>.51
		for k in 2:
			var top := dad._upper[k]
			var elbow := dad._lower[k]
			var panel := top.get_node("Flexure85/Continuous") as MeshInstance3D
			var block: Vector4 = panel.get_instance_shader_parameter(&"rib_side103")
			var local := chest.transform.affine_inverse()*top.position
			var root: Vector4 = shirt.get_instance_shader_parameter(&"sleeve_l103" if local.x<0. else &"sleeve_r103")
			var end: Vector3 = shirt.get_instance_shader_parameter(&"elbow_l103" if local.x<0. else &"elbow_r103")
			if i==0: starts[k] = end
			span = maxf(span,end.distance_to(starts[k]))
			ready103 = ready103 and block.w>.08 and root.w>.045
			ready103 = ready103 and Vector3(root.x,root.y,root.z).distance_to(local)<.00001
			ready103 = ready103 and (chest.transform*end).distance_to(elbow.position)<.00001
	check(ready103,"shirt and both sleeves share the current pose")
	check(span>.015,"moving elbow range "+str(span))
	dad.free()


func _capture(vp: SubViewport) -> Image:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _gpu() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(128,128)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var rect := ColorRect.new()
	rect.size = Vector2(vp.size)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = MASK
	rect.material = m
	vp.add_child(rect)
	var mask := await _capture(vp)
	var bad := 0
	for y in 128:
		for x in 128:
			bad += int(mask.get_pixel(x,y).g<.97)
	check(bad==0, "collar, open shirt, facing, separation, distant LOD and shoulder blade normals, rejected %d"%bad)
	rect.free()
	check(mask.get_pixel(4,64).b>mask.get_pixel(119,64).b+.3,"sleeve lifts off chest")
	vp.free()


func _run() -> void:
	guard.begin("Contact103")
	_cycles()
	_hands()
	if DisplayServer.get_name()!="headless":
		await _gpu()
	guard.end("Contact103")
	guard.finish(passed,failed)
