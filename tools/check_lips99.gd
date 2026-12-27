extends Node3D
## Inspect the actual lip insert in both indexed meshes. Sample the live
## shader separately so the distribution of test points is independent of LOD.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 mouth84;
uniform vec4 cheek98;
uniform vec4 support94;
uniform vec3 complexion87;
uniform vec4 relief94;
#include "res://src/rendering/shaders/oral89.gdshaderinc"
void fragment(){
	vec2 p=(UV-vec2(.5))*vec2(40.5,16.5);
	float a=labial_curve99(p.x,p.y);
	float slope=(labial_curve99(p.x,p.y+.01)-labial_curve99(p.x,p.y-.01))*50.;
	bool ok=abs(a)<.62 && abs(slope)<.2;
	if(abs(p.x)>16. || abs(p.y)>=7.) ok=ok && abs(a)<.00001;
	float u=lip_motion90(vec2(p.x,-41.),1.).x;
	float l=lip_motion90(vec2(p.x,-43.),-1.).x;
	ok=ok && abs(u-l)<.00001 && abs(u-labial_curve99(p.x,.0))<.00001;
	COLOR=vec4(.5+a*.55,ok?1.:0.,.0,1.);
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


func _inspect(style: int, street: bool) -> void:
	var head := Portrait.Carving.new()
	var data := head.build(Shape.SECTIONS.Head,style,street).surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var columns := 31 if street else 43
	var mid := 15 if street else 21
	var label := ("street " if street else "stage ")+str(style)+" "
	var centre := -1
	for i in points.size():
		if absf(tones[i].b-.176)<.004 and absf(points[i].x)<.00001 and absf(points[i].y+.042)<.00001:
			centre=i
			break
	check(centre>0,label+"wet midline")
	if centre<0:
		return
	var error := .0
	var depths := {}
	var heights := {}
	var j := -9 if street else -14
	for row in head.LIP_SECTIONS93.size():
		if street and row in head.LIP_REDUCED93:
			continue
		var gap := PackedFloat32Array()
		var advance := PackedFloat32Array()
		for i in columns:
			var p := points[centre+j*columns+i-mid]*1000.
			var t := float(i-mid)/mid
			var dy := p.y-head._line89(p.x)
			var dz := head._depth(p.x,p.y)-p.z
			gap.append(dy)
			# Remove the lateral taper to compare volumes on a curved face.
			advance.append((dz-.49)/maxf(.01,1.-t*t))
			if row>=11 and row<=17 and absf(p.x)<10.:
				var section: Vector3 = head.LIP_SECTIONS93[row]
				var expected := Vector2(section.x*(1.-.77*t*t),section.y*(1.-t*t)+.49)
				error=maxf(error,expected.distance_to(Vector2(dy,dz)))
		depths[row]=advance
		heights[row]=gap
		j+=1
	check(error<.001,label+"wet contact chart preserved, delta %.6f mm"%error)
	for side in [-1,1]:
		var crest := mid+int(side)*(3 if street else 4)
		var flank := mid+int(side)*(6 if street else 8)
		var pad := mid+int(side)*(4 if street else 5)
		var suffix := label+str(side)
		check(heights[24][crest]-heights[24][mid]>1.35,suffix+" philtral crest")
		check(depths[20][mid]-depths[20][crest]>.15,suffix+" central upper tubercle")
		check(depths[22][flank]-depths[22][crest]>.06,suffix+" lateral upper pad")
		check(depths[6][pad]-depths[6][mid]>.41,suffix+" paired lower pads")


func _probe() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(81,33)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	mat.set_shader_parameter("support94",Vector4(1.,1.,.51,.7))
	mat.set_shader_parameter("complexion87",Vector3(.34,.7,.5))
	patch.material=mat
	view.add_child(patch)
	for mode in ["rest","seal","bite","vowel","pressure"]:
		var cue := Vector4.ZERO
		if mode=="seal": cue.x=1.
		if mode=="bite": cue.z=.65
		mat.set_shader_parameter("mouth84",cue)
		mat.set_shader_parameter("cheek98",Vector4(1.,0.,0.,0.) if mode=="vowel" else Vector4.ZERO)
		mat.set_shader_parameter("pressure90",Vector4(0.,.48,0.,0.) if mode=="pressure" else Vector4.ZERO)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x,y)
				if c.g<.98 or (mode!="rest" and absf(c.r-.5)>.01):
					bad+=1
		check(image.get_size()==view.size and bad==0,"GPU "+mode+" equal margin travel and bounded slope, rejected "+str(bad))
		if mode=="rest":
			check(image.get_pixel(40,16).r<.3 and image.get_pixel(24,16).r>.61 and image.get_pixel(56,16).r>.61,
					"GPU central notch between two raised flanks")
	view.free()


func _run() -> void:
	guard.begin("Lips99")
	for style in 5:
		for street in [true,false]:
			_inspect(style,street)
			await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await _probe()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Lips99")
	guard.finish(passed,failed)
