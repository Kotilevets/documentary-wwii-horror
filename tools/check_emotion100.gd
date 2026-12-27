extends Node3D
## Replayed cues, identical camera time and a shader-level check of the contact line.
const Mood := preload("res://src/rendering/mood89.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
vec2 target88(vec2 q,float lid){return q;}
#include "res://src/rendering/shaders/eyelids100.gdshaderinc"
void fragment(){
	float lid=clamp((UV.x-.02)/.96,0.,1.);
	float gaze=4.*UV.y-2.;
	float f=closure100(lid,gaze,.028);
	vec3 upper=vec3(.041,.032,-.092);
	vec3 lower=vec3(.041,.020,-.092);
	vec2 hi=upper.xy, lo=lower.xy;
	stage_lid100(upper,hi,vec2(-.009,-.001),lid,vec2(0.,gaze),.028);
	stage_lid100(lower,lo,vec2(.003,-.001),lid,vec2(0.,gaze),.028);
	bool valid=upper.y+.0000001>=lower.y && f<=1. && f>=-.055;
	valid=valid && abs(upper.y-hi.y)+abs(lower.y-lo.y)<.0000001;
	if(lid==1.) valid=valid && length(upper-lower)<.0000001;
	if(f>.22 && f<.76) valid=valid && upper.z<lower.z;
	if(lid==0. && gaze>1.) valid=valid && upper.y>.032;
	vec2 anchor=glide100(vec2(0.),f);
	COLOR=vec4(0.,(valid && length(anchor)==0.)?1.:0.,0.,1.);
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


func _cue(mat: ShaderMaterial, clock: float, fear: float, warm: float, reverse := false) -> Vector2:
	if reverse: Mood.accent(mat,clock,warm)
	Mood.direct(mat,clock,Vector4(.34*warm,fear,.2*fear,.0),GameState.flag("reduce_motion"))
	if not reverse: Mood.accent(mat,clock,warm)
	return mat.get_shader_parameter("transition100")


func _take(rate: int) -> Vector2:
	var face := ShaderMaterial.new()
	_cue(face,.0,.0,.0)
	for i in range(1,rate/5+1):
		_cue(face,float(i)/float(rate),.73,.63,i%2==0)
	return face.get_shader_parameter("transition100")


func _timing() -> void:
	var face := ShaderMaterial.new()
	var other := ShaderMaterial.new()
	check(_cue(face,1.,.0,1.)==Vector2.ZERO,"first pose")
	_cue(other,1.,.0,1.)
	var startled := _cue(face,1.10,1.,.0)
	check(startled.x>.35 and startled.y<-.08,"brow lift while warmth drains")
	check(startled.is_equal_approx(_cue(other,1.10,1.,.0,true)),"same-time order")
	for i in 10: _cue(face,1.10,.4,.6)
	check(startled.is_equal_approx(_cue(face,1.10,1.,.0)),"pause and replacement")
	var held := Vector2.ZERO
	for i in range(1,14): held = _cue(face,1.1+.2*i,1.,.0)
	check(held.length()<.0001,"no residual expression during hold")
	var relax := _cue(face,3.83,.0,.94)
	check(relax.x<-.09 and relax.y>.12,"release into a smile")
	var turn := _cue(face,3.84,.93,.0)
	check(turn.distance_to(relax)<.06,"continuous on reversal")
	check(_cue(face,2.,.4,.62)==Vector2.ZERO,"rewind")
	check(_cue(face,5.,.8,.0)==Vector2.ZERO,"cut")
	var copy := face.duplicate() as ShaderMaterial
	check(_cue(copy,5.02,.0,.76)==Vector2.ZERO,"duplicate has its own time")
	check(_take(30).distance_to(_take(60))<.00001 and _take(60).distance_to(_take(120))<.00001,"30/60/120 fps")
	Mood.reset(face)
	Mood.accent(face,6.,.0)
	Mood.accent(face,6.11,.8)
	var local: Vector2 = face.get_shader_parameter("transition100")
	check(local.y>.1 and local.x==.0,"local direction without general cue")
	Mood.reset(face)
	Mood.direct(face,7.,Vector4.ZERO,false)
	Mood.direct(face,7.09,Vector4(.0,1.,.0,.0),false)
	var street: Vector2 = face.get_shader_parameter("transition100")
	check(street.x>.35 and street.y==.0,"street direction without accent")
	GameState.settings["reduce_motion"] = true
	check(_cue(face,7.1,.7,.5).length()<.00001,"reduced motion suppresses transients")


func _probe() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256,144)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PROBE
	patch.material = mat
	patch.size = Vector2(view.size)
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).g<.99: bad+=1
	check(image.get_size()==view.size and bad==0,"GPU lid travel, arc, UV and full contact, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Emotion100")
	var reduced := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_timing()
	GameState.settings["reduce_motion"] = reduced
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Emotion100")
	guard.finish(passed,failed)
