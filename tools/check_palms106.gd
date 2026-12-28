extends Node3D

const CastHand := preload("res://src/rendering/cast_hand87.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/palm106.gdshaderinc"
void fragment(){
	vec2 q=(UV-vec2(.5,.0))*vec2(72.,104.);
	vec3 full=vec3(1.);
	vec3 rest=vec3(0.);
	bool ok=arch106(vec2(18.,54.),-1.,full)>1.9;
	ok=ok && arch106(vec2(-21.,61.),-1.,full)>1.8;
	ok=ok && arch106(vec2(.0,59.),-1.,full)<-1.4;
	ok=ok && arch106(q,-1.,rest)==.0 && arch106(q,1.,rest)==.0;
	ok=ok && abs(arch106(q,-1.,full))<2.2 && abs(arch106(q,1.,full))<1.6;
	ok=ok && palm_mm106(q,-1.,full,2.,.84,.0)==.0;
	ok=ok && palm_mm106(vec2(q.x,.0),1.,full,2.,.84,1.)==.0;
	ok=ok && palm_mm106(vec2(q.x,104.),1.,full,2.,.84,1.)==.0;
	float old=veins106(q,1.,full,2.,.84,.0);
	float child=veins106(q,1.,full,2.,.12,.0);
	float other=veins106(q,1.,full,3.,.84,.0);
	ok=ok && old>=child*4. && old<=1.001;
	ok=ok && veins106(q,-1.,full,2.,.84,.0)==.0 && folds106(q,1.,full)==.0;
	vec3 n=vec3(.0,.0,1.);
	vec3 m=n;
	vec3 tint=vec3(1.);
	vec3 shade=tint;
	float gloss=.65;
	float side=.65;
	vec3 p=vec3(q*.001,.0);
	palm_surface106(q,1.,full,2.,.84,1.,p,n,tint,gloss);
	palm_surface106(q,1.,full,2.,.84,1.,p*vec3(-1.,1.,1.),m,shade,side);
	ok=ok && abs(length(n)-1.)<.0005 && distance(n,m*vec3(-1.,1.,1.))<.0005;
	ok=ok && gloss>.60 && tint.r<=tint.b+.0001;
	COLOR=vec4(abs(old-other),ok?1.:.0,length(n.xy),1.);
}
"""

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _player() -> void:
	var hand := HandRig.new()
	hand.mount(self)
	hand.pose(Vector4.ZERO,.0,.0)
	hand._sample_pads()
	var mat := hand.skin.material_override as ShaderMaterial
	var neutral: float = mat.get_shader_parameter(&"oppose106")
	hand.pose(Vector4.ZERO,1.,.0)
	hand._sample_pads()
	var thumb: float = mat.get_shader_parameter(&"oppose106")
	check(neutral<.08 and thumb>.8 and hand.effort105<.01,"thumb opposition independent of the four flexors")
	hand.pose(Vector4.ONE,.0,.0)
	hand._sample_pads()
	var flex: Vector4 = mat.get_shader_parameter(&"tension105")
	check(is_equal_approx(mat.get_shader_parameter(&"oppose106"),neutral) and flex.w>.95,"outer fingers cup without forcing the thumb")
	hand.touch_axis(Vector3.FORWARD*.012,Vector3.RIGHT,.03,.87)
	hand.tint_skin(Color("bd957e"),.6)
	mat=hand.skin.material_override as ShaderMaterial
	var contact: Vector4 = mat.get_shader_parameter(&"contact88")
	check(mat.get_shader_parameter(&"tension105")==flex and is_equal_approx(contact.w,.87) and
			is_equal_approx(mat.get_shader_parameter(&"oppose106"),neutral),"skin swap preserves measured grip and contact")
	hand.pose(Vector4.ZERO,.0,.0)
	hand._sample_pads()
	contact=mat.get_shader_parameter(&"contact88")
	check(contact.w==.0 and hand.effort105<.01,"release clears load")


func _stage() -> void:
	var rod := CastHand.new()
	rod.pole()
	rod.place(self,Color("be8d73"),false)
	var mat := rod.mesh.material_override as ShaderMaterial
	var closed: Vector3 = mat.get_shader_parameter(&"grip106")
	rod.spread(.0,1.)
	var thumb: Vector3 = mat.get_shader_parameter(&"grip106")
	rod.spread(1.,.0)
	var fingers: Vector3 = mat.get_shader_parameter(&"grip106")
	rod.spread(1.)
	var open: Vector3 = mat.get_shader_parameter(&"grip106")
	check(closed.is_equal_approx(Vector3.ONE) and thumb.is_equal_approx(Vector3(0,1,1)) and
			fingers.is_equal_approx(Vector3.RIGHT) and open.is_zero_approx(),"rod release, independent thumb and fingers")
	var sheet := CastHand.new()
	sheet.page()
	sheet.place(self,Color("bb8d71"),false)
	var pinch: Vector3 = sheet.mesh.material_override.get_shader_parameter(&"grip106")
	check(pinch.z<.1 and pinch.x>pinch.y and pinch.y>.1,"pinch loads the palm less than the rod")


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(144,208)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	var varied := 0
	var raised := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99: bad+=1
			if pixel.r>.2: varied+=1
			if pixel.b>.08: raised+=1
	check(image.get_size()==view.size and bad==0,"GPU palm shape, fixed seams, vessel mask, age, mirrored normals, rejected %d"%bad)
	check(varied>1500 and raised>1000,"GPU actor-specific vessels and moving normals, %d / %d pixels"%[varied,raised])
	view.free()


func _run() -> void:
	guard.begin("Palms106")
	_player()
	_stage()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Palms106")
	guard.finish(passed,failed)
