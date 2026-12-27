extends Node3D
## Exercise both speech directors. On GPU measure the same analytic field
## used for the moving face and its normals, isolated from the static pose.
const Play := preload("res://src/rendering/performance84.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
const Probe := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 mouth84;
uniform vec4 action84;
uniform vec2 response89;
uniform vec3 follow88;
#include "res://src/rendering/shaders/support94.gdshaderinc"
vec3 move98(vec2 p, out vec3 dx, out vec3 dy){
	vec3 a=vec3(0.),b=vec3(0.),c=vec3(0.);
	speech_pads98(vec2(abs(p.x),p.y),sign(p.x),a,b,c);
	dx=vec3(a.y,b.y,c.y)*sign(p.x);
	dy=vec3(a.z,b.z,c.z);
	return vec3(a.x,b.x,c.x);
}
vec3 shift98(vec2 p){
	vec3 dx,dy;
	return move98(p,dx,dy);
}
void fragment(){
	vec2 p=vec2(160.*UV.x-80.,16.-120.*UV.y);
	vec2 h=vec2(.02,0.);
	vec3 dx,dy;
	vec3 a=move98(p,dx,dy);
	vec3 rx=(shift98(p+h)-shift98(p-h))/.04;
	vec3 ry=(shift98(p+h.yx)-shift98(p-h.yx))/.04;
	float area=(1.+dx.x)*(1.+dy.y)-dx.y*dy.x;
	bool safe=length(dx-rx)<.004 && length(dy-ry)<.004 && area>.68 && area<1.46 && length(a)<4.5;
	if((abs(p.x)<33. && p.y> -64.) || p.y>=3. || p.y<=-92.) safe=safe && length(a)<.00001;
	COLOR=vec4(clamp(.5+a.z*.135,0.,1.),safe?1.:0.,clamp(.5+a.y*.135,0.,1.),1.);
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


func _line(id: String) -> void:
	var row: Array = Play.tracks()[id]
	var at := .0
	var peak := .0
	for i: int in row[0].length():
		var t: float = (i+.5)/Play.FPS
		var value := Play.aperture(id,t)*(1.-Play.lips(id,t).x)
		if value>peak:
			peak=value
			at=t
	var cue := Play.lips(id,at)
	var jaw := Play.aperture(id,at)
	var scene := Node3D.new()
	add_child(scene)
	var street := ShaderMaterial.new()
	var stage := ShaderMaterial.new()
	Play.speak(street,id,at)
	Play.street_mouth(street,at,jaw)
	Play.mark(scene,id,at)
	Play.shape(scene,stage,.8,&"jaw",at)
	var drive: Vector4 = street.get_shader_parameter("cheek98")
	check(peak>.1 and is_equal_approx(drive.x,peak),id+" jaw opens without pulling through the seal")
	check(stage.get_shader_parameter("cheek98")==drive and stage.get_shader_parameter("mouth84")==cue,id+" staged / street controls")
	var delay := Play.follow88(id,at)
	check(street.get_shader_parameter("follow88")==delay and stage.get_shader_parameter("follow88")==delay,id+" shared delay")
	Play.shape(scene,stage,.8,&"jaw",at)
	check(stage.get_shader_parameter("cheek98")==drive,id+" pause")
	Play.mark(scene,id,at+.054)
	Play.shape(scene,stage,.8,&"jaw",at+.054)
	Play.mark(scene,id,at)
	Play.shape(scene,stage,.8,&"jaw",at)
	check(stage.get_shader_parameter("cheek98")==drive and stage.get_shader_parameter("follow88")==delay,id+" seek")
	Play.speak(street,"",.0)
	Play.street_mouth(street,at,.0)
	stage.set_shader_parameter("jaw",.0)
	Play.shape(scene,stage,.0,&"jaw",at)
	check(street.get_shader_parameter("cheek98")==Vector4.ZERO and stage.get_shader_parameter("cheek98")==Vector4.ZERO and
			stage.get_shader_parameter("follow88")==Vector3.ZERO,id+" cancel / listener")
	scene.free()


func _mesh() -> void:
	for far in [false,true]:
		for i in 5:
			var data := Portrait.Carving.new().build(Shape.SECTIONS.Head,i,far).surface_get_arrays(0)
			var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var pads := Vector3i.ZERO
			for j in verts.size():
				var p := verts[j]*1000.
				if p.z>=-49. or tones[j].b<.19 or tones[j].b>.31:
					continue
				if absf(absf(p.x)-51.)<13. and absf(p.y+38.)<18.:
					if p.x<.0: pads.x+=1
					else: pads.y+=1
				if absf(p.x)<22. and absf(p.y+78.)<10.:
					pads.z+=1
			check(pads.x>2 and pads.y>2 and pads.z>2,"both cheeks and chin sampled by head %d far=%s "%[i,far]+str(pads))


func _probe() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(160,120)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = Probe
	mat.set_shader_parameter("support94",Vector4(1.,1.,.52,.83))
	patch.material = mat
	patch.size = Vector2(view.size)
	view.add_child(patch)
	for load98: Vector4 in [Vector4.ZERO,Vector4(1.,.0,.0,.0),Vector4(.0,.0,1.,.0),
			Vector4(.0,.0,.0,1.),Vector4(.0,-1.,.0,.0),Vector4(.65,1.,.0,.0)]:
		mat.set_shader_parameter("cheek98",load98)
		mat.set_shader_parameter("follow88",Vector3(load98.z,load98.y,load98.x))
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x,y).g<.98: bad+=1
		check(image.get_size()==view.size and bad==0,"GPU protected seams, derivatives, orientation, rejected %d at "%bad+str(load98))
		var hollow := image.get_pixel(131,54).r
		var chin := image.get_pixel(80,94).b
		var base := image.get_pixel(80,20).r
		if load98.x>.5:
			check(hollow>base+.08 and chin<base-.04,"open vowel draws in cheek and lowers chin")
		elif load98.z>.5:
			check(hollow<base-.025 and chin>base+.06,"seal compresses cheek and lifts chin")
		elif load98.w>.5:
			check(chin>base+.06,"bite raises mentalis")
		elif load98.y<-.5:
			check(hollow<base-.04 and absf(chin-base)<.01,"spread leaves chin at rest")
		else:
			check(absf(hollow-base)<.01 and absf(chin-base)<.01,"no motion in silence")
	view.free()


func _run() -> void:
	guard.begin("Cheek98")
	for id in ["way_0_1","way_8_5","path_0_0","wood_3_0","bank_1_0","camp_01","lida_04"]:
		_line(id)
	_mesh()
	if DisplayServer.get_name()!="headless":
		await _probe()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Cheek98")
	guard.finish(passed,failed)
