extends Node3D
## Same bind coordinates on the face and the hands, also at grazing angles.
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/skin101.gdshaderinc"
void fragment(){
	vec2 p=(UV-.5)*vec2(46.,23.);
	float age=UV.y;
	vec3 f=grooves101(p,.15);
	float h=.0005;
	float x=(grooves101(p-vec2(h,0.),.15).z-grooves101(p+vec2(h,0.),.15).z)/(.001);
	vec2 dir=vec2(.6,.8);
	vec3 skin=relief101(p,dir,age,.11);
	vec3 young=relief101(p,dir,.0,.11);
	vec3 old=relief101(p,dir,1.,.11);
	bool ok=abs(x-f.x)<.20 && length(skin.xy)<.137 && abs(skin.z)<.72;
	ok=ok && length(old.xy)>=length(young.xy)-.00001 && length(relief101(p,dir,age,.53))==0.;
	ok=ok && intact101(vec2(0.,-13.),28.)==0. && intact101(vec2(0.,-42.),0.)==0.;
	ok=ok && intact101(vec2(-39.,26.),75.)==0. && intact101(vec2(43.,-8.),36.)>.99;
	vec3 tone=vec3(190.,148.,125.)/255.;
	vec3 diffuse=diffuse101(vec3(.44),vec3(.36),tone,tone,age,.0,1.);
	ok=ok && diffuse.r<diffuse.g && diffuse.g<diffuse.b && diffuse.b<.44;
	vec3 same=diffuse101(vec3(.44),vec3(.44),tone,tone,age,.8,1.);
	ok=ok && distance(same,vec3(.44))<.0001;
	COLOR=vec4(clamp(20.*length(skin.xy),0.,1.),ok?1.:0.,0.,1.);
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
	var grooves := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99: bad+=1
			if pixel.r>.1: grooves+=1
	check(image.get_size()==view.size and bad==0,"GPU gradients, masks, skin tone and distance, rejected %d"%bad)
	check(grooves>5000 and grooves<34000,"partial fine coverage %d"%grooves)
	view.free()


func _run() -> void:
	guard.begin("Skin101")
	var folder := "res://assets/textures/cast/faces95/"
	var count := 0
	for key in DirAccess.get_files_at(folder):
		if not key.ends_with(".png"): continue
		var face := load(folder+key) as Texture2D
		var image := face.get_image()
		check(image!=null and image.has_mipmaps() and image.get_mipmap_count()>=4 and image.get_width()==2*image.get_height(),"pigment bands and relief "+key)
		count+=1
	check(count>=117,"full cast %d"%count)
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Skin101")
	guard.finish(passed,failed)
