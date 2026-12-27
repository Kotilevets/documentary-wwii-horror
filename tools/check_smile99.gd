extends Node3D
## Same cue order, release and contact test for cloth-mounted and staged heads.
const Mood := preload("res://src/rendering/mood89.gd")
const Acting := preload("res://src/rendering/performance84.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const Pair := preload("res://src/rendering/lida_family.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 action84;
uniform vec4 mouth84;
uniform vec2 response89;
uniform vec4 bias94;
uniform vec4 frame94;
#include "res://src/rendering/shaders/smile99.gdshaderinc"
void fragment(){
	vec2 p=UV*vec2(128.,72.)-vec2(64.,80.);
	vec3 pull;
	vec2 slope;
	float mask=smile_arc99(p,pull,slope);
	float det=1.+dot(slope,pull.xy);
	vec3 n=normalize(vec3(.29,.41,-1.));
	vec2 h=vec2(.02,0.);
	vec3 dx=(smile_pull99(p+h)-smile_pull99(p-h))/.04;
	vec3 dy=(smile_pull99(p+h.yx)-smile_pull99(p-h.yx))/.04;
	vec3 normal=normalize(cross(vec3(0.,1.,.41)+dy,vec3(1.,0.,.29)+dx));
	smile_normal99(n,p,1.);
	bool valid=det>.22 && mask>=0. && mask<=1. && distance(n,normal)<.0015;
	float seam=-42.-.034*p.x-.0026*p.x*p.x;
	vec3 a=smile_pull99(vec2(p.x,seam-.93));
	vec3 b=smile_pull99(vec2(p.x,seam+.93));
	valid=valid && length(a-b)<.00001 && (abs(p.x)>4. || length(a)==0.);
	float edge=smile_pull99(vec2(31.,-45.)).y;
	float other=smile_pull99(vec2(-31.,-43.)).y;
	COLOR=vec4(clamp(edge/12.,0.,1.),valid?1.:0.,clamp(other/12.,0.,1.),1.);
}
"""
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _direction(mat: ShaderMaterial, clock: float, warmth: float, reverse: bool) -> Vector3:
	if reverse: Mood.accent(mat,clock,warmth)
	Mood.direct(mat,clock,Vector4(.37*warmth,.12,.1,.0),false)
	if not reverse: Mood.accent(mat,clock,warmth)
	var act: Vector4 = mat.get_shader_parameter("action84")
	var response: Vector2 = mat.get_shader_parameter("response89")
	return Vector3(act.x,act.x+response.x,response.y)


func _timing() -> void:
	for fps: int in [24,30,60,120]:
		var a := ShaderMaterial.new()
		var b := ShaderMaterial.new()
		_direction(a,0.,0.,false)
		_direction(b,0.,0.,true)
		var error := .0
		var previous := Vector3.ZERO
		var ordered := true
		for i in range(1,fps+1):
			var t := float(i)/fps
			var motion := _direction(a,t,1.,false)
			var other := _direction(b,t,1.,true)
			error = maxf(error,motion.distance_to(other))
			if i==1:
				check(motion.y>0. and motion.x>motion.y and motion.x<.19,"cheek follows corner %d"%fps)
			ordered = ordered and motion.x>=previous.x and motion.y>=previous.y
			previous = motion
		check(ordered and previous.x>.95 and previous.x<=1.,"one bounded smile %d"%fps)
		check(error<.00001 and previous==_direction(a,1.,1.,true),"order and pause %d"%fps)
		var release := _direction(a,1.08,.0,false)
		check(release.y>release.x and release.y<previous.y,"cheek relaxes after the mouth %d"%fps)
		check(_direction(a,.15,.0,true).x==.0,"cut clears smile %d"%fps)
		Mood.accent(a,.35,.8,&"surprise")
		Mood.direct(a,.35,Vector4.ZERO,true)
		check(a.get_shader_parameter("action84")==Vector4.ZERO,"surprise alone does not pull corners %d"%fps)
		Mood.reset(a)
		Mood.accent(a,.8,-.13)
		check(a.get_shader_parameter("action84").x<.0,"refuge expression remains negative %d"%fps)


func _cast() -> void:
	var dad := Father.new()
	add_child(dad)
	dad.build(2)
	dad.sample(1.01,.0,.1,.0,1.,false)
	check(dad._skin.get_shader_parameter("action84").x>.9,"father uses one shared corner pull")
	var line := "fishing_02"
	Acting.mark(dad,line,2.435)
	dad.sample(1.06,.68,.1,.0,1.,false)
	check(dad._skin.get_shader_parameter("mouth84")==Acting.lips(line,2.435),"no delay to speech")
	dad.free()
	var family := Pair.new()
	add_child(family)
	family.build(2)
	for face in [family._lida,family._boy]:
		face.attend(1.,Vector3(0,1.,2.),Vector3(1.,1.,2.),.1,.98,.0)
		var act: Vector4 = face._skin.get_shader_parameter("action84")
		check(act.x>.78 and act.x<=1. and face._skin.get_shader_parameter("mouth84")==Vector4.ZERO,
				"warm expression at rest "+str(face.name))
	family.free()


func _probe() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256,144)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PROBE
	mat.set_shader_parameter("frame94",Vector4(0.,2.7,0.,0.))
	mat.set_shader_parameter("bias94",Vector4(0.,.0,-1.4,1.1))
	patch.material = mat
	patch.size = Vector2(view.size)
	view.add_child(patch)
	var rest := 0.
	for cue: Vector4 in [Vector4.ZERO,Vector4(.0,1.,.0,.0),Vector4(1.,.0,.0,.0),
			Vector4(.0,.0,1.,.0),Vector4(.0,-1.,.0,.0),Vector4.ONE]:
		mat.set_shader_parameter("mouth84",cue)
		mat.set_shader_parameter("action84",Vector4(1.,.0,.0,.8) if cue!=Vector4.ONE else Vector4(-.1,.4,.0,.3))
		mat.set_shader_parameter("response89",Vector2(-.23,.0))
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x,y).g<.99: bad+=1
		check(image.get_size()==view.size and bad==0,"GPU orientation, normals and seam, rejected %d at "%bad+str(cue))
		var color := image.get_pixel(4,4)
		if cue==Vector4.ZERO:
			rest = color.r
			check(color.r>color.b and color.b>.28,"individual lead")
		elif cue==Vector4.ONE: check(color.r==.0 and color.b==.0,"no smile during a frown")
		elif cue.y<.0: check(absf(color.r-rest)<.01,"spread leaves vertical pull")
		else: check(color.r<rest-.035,"contact or rounding takes priority")
	view.free()


func _run() -> void:
	guard.begin("Smile99")
	var reduced := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_timing()
	_cast()
	GameState.settings["reduce_motion"] = reduced
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Smile99")
	guard.finish(passed,failed)
