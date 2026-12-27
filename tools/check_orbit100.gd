extends Node3D
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/orbit100.gdshaderinc"
void fragment(){
	float side=UV.x<.5?-1.:1.;
	vec2 shape=vec2(.42,.51);
	vec2 p=vec2(side*(26.+fract(UV.x*2.)*32.),21.+10.*UV.y);
	float young=seat100(p,.09,shape);
	float adult=seat100(p,.71,shape);
	bool rigid=abs(young-seat100(vec2(side*42.,26.),.09,shape))<.0001;
	bool clear=adult-young>1.5 && abs(seat100(vec2(0.,26.),.71,shape))<.0001;
	float deep=shelter100(vec2(side*32.,36.),.71,0.,.5,0.);
	float edge=shelter100(vec2(side*51.,36.),.71,0.,.5,0.);
	float shut=shelter100(vec2(side*32.,36.),.71,1.,.5,0.);
	bool relief=deep>edge && deep<.4 && shut<deep && shut>0.;
	COLOR=vec4(float(rigid),float(clear),float(relief),1.);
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


func _eye(c: Portrait.Carving, width: int, side: int, label: String) -> void:
	var p := c._points
	var first := -1
	for i in p.size():
		if p[i].x*side>0. and c._tones[i].b>.65:
			first=i
			break
	if first<0 or first+11*width>p.size():
		check(false,label+" missing globe")
		return
	var mid := first+5*width
	var nasal := p[mid if side>0 else mid+width-1]*1000.
	var outer := p[mid+width-1 if side>0 else mid]*1000.
	var centre := p[mid+(width>>1)]*1000.
	var sweep := outer.z-nasal.z
	var rise := .5*(outer.z+nasal.z)-centre.z
	var brow := centre.z-c._depth(side*42.,44.)
	check(sweep>5.6 and sweep<9.5,label+" medial to lateral sweep %.3f mm"%sweep)
	check(rise>3.5 and rise<7.5,label+" cornea ahead of chord %.3f mm"%rise)
	check(brow>3. and brow<7.,label+" brow ahead of cornea %.3f mm"%brow)
	var gap := 0.
	for i in width:
		var base := first+i
		var seam := p[base].z+c._closure[base].y
		for j in 11:
			var k := base+width*j
			gap=maxf(gap,absf((p[k].z+c._closure[k].y)-seam)*1000.)
	check(gap<.001,label+" wet rows meet at closure %.6f mm"%gap)


func _probe() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,64)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	patch.material=mat
	view.add_child(patch)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x,y)
			if minf(minf(c.r,c.g),c.b)<.98:
				bad+=1
	check(image.get_size()==view.size and bad==0,"GPU uniform aperture depth, age and contact shadow, rejected "+str(bad))
	view.free()


func _run() -> void:
	guard.begin("Orbit100")
	for role in 5:
		for street: bool in [true,false]:
			var width := Portrait.Carving.eye_steps96(role,street)+1
			var c := Portrait.Carving.new()
			c.build(Shape.SECTIONS.Head,role,street)
			for side: int in [-1,1]:
				_eye(c,width,side,"%s role %d side %d"%["far" if street else "near",role,side])
			await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await _probe()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Orbit100")
	guard.finish(passed,failed)
