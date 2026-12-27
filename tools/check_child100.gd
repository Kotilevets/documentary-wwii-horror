extends Node3D
## Measure actual assembled street heads, and the staged shape function
## separately from speech, gaze and individual contour uniforms.
const Street := preload("res://src/rendering/street_portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Loft := preload("res://src/rendering/cranial92.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
uniform float growth100;
uniform float plane100;
#include "res://src/rendering/shaders/juvenile100.gdshaderinc"
void fragment(){
	vec3 p=vec3(UV*vec2(180.,220.)-vec2(90.,105.),plane100);
	vec3 h=vec3(.04,0.,0.);
	vec3 dx=(juvenile100(p+h,growth100)-juvenile100(p-h,growth100))*12500.;
	vec3 dy=(juvenile100(p+h.yxz,growth100)-juvenile100(p-h.yxz,growth100))*12500.;
	vec3 dz=(juvenile100(p+h.zyx,growth100)-juvenile100(p-h.zyx,growth100))*12500.;
	bool ok=dot(cross(dx,dy),dz)>.42 && dy.y>.52;
	if(p.y>=8. && p.y<=42.) ok=ok && dy.y<1.09;
	float eye=juvenile100(vec3(40.,26.,-98.),growth100).y;
	float mouth=juvenile100(vec3(0.,-42.,-113.),growth100).y;
	float lip=juvenile100(vec3(15.,-42.,-113.),growth100).y;
	float tooth=juvenile100(vec3(15.,-42.,-105.),growth100).y;
	ok=ok && abs(lip-tooth)<.000001;
	COLOR=vec4((eye-mouth)*10.,ok?1.:0.,.0,1.);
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


class Capture:
	var surface := SurfaceTool.new()
	var count := 0
	var lid_motion87 := Vector2.ZERO
	var points := PackedVector3Array()
	var peak := .0
	var seams := {}
	var hits := 0

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func point(p: Vector3,_n: Vector3,_uv: Vector2,ink: Color) -> void:
		points.append(p)
		surface.add_vertex(p)
		count += 1
		if ink.g<=.65: return
		var closed := Vector3(p.x,p.y+lid_motion87.x,p.z+lid_motion87.y)
		# Group by original eye meridian, never by the result being tested.
		var key := Vector2i(signi(roundi(p.x*1000.)),roundi(_uv.x*100.))
		if seams.has(key):
			peak=maxf(peak,closed.distance_to(seams[key])*1000.)
			hits += 1
		else:
			seams[key]=closed


func _street(style: int, role: String, tag: String, near: bool) -> void:
	var batch := Capture.new()
	Street.mount(batch,style,1.,true,false,role,near,tag)
	var label := "%s %s near=%s "%[role,tag,near]
	var rows := Loft.loft(Shape.SECTIONS.Head,not near)
	var n := 128 if near else 56
	var edge := {}
	var radius := {}
	for j in rows.size():
		var value := -INF
		var width := .0
		for i in n:
			var p := batch.points[j*n+i]*1000.
			value=maxf(value,.62932*p.x-.77715*p.z)
			width=maxf(width,absf(p.x))
		var level := roundi(float(rows[j][0])*1000.)
		edge[level] = value
		radius[level] = width
	var rise := float(edge[-4])-lerpf(edge[-31],edge[27],27./58.)
	check(rise>.7 and rise<4.2,label+"cheek projection %.3f mm"%rise)
	var lower := float(radius[-31])/float(radius[-4])
	check(lower>.87 and lower<1.02,label+"lower facial width %.3f"%lower)
	check(batch.hits>120 and batch.peak<.0005,label+"closed XYZ gap %.6f mm"%batch.peak)


func _probe() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(180,220)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PROBE
	patch.material = mat
	patch.size = Vector2(view.size)
	view.add_child(patch)
	for z: float in [-105.,-62.,-15.]:
		mat.set_shader_parameter("plane100",z)
		var previous := .0
		for phase: float in [.0,.24,.42,.72]:
			mat.set_shader_parameter("growth100",phase)
			for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			var bad := 0
			for y in image.get_height():
				for x in image.get_width():
					if image.get_pixel(x,y).g<.99: bad+=1
			var span := image.get_pixel(2,2).r
			var label := "GPU growth %.2f plane %.0f "%[phase,z]
			check(image.get_size()==view.size and bad==0,label+"orientation, eye rows, arch depth, rejected %d"%bad)
			check(span>.46 and span<.56 and span>previous,label+"eye to mouth %.3f"%span)
			previous=span
	view.free()


func _run() -> void:
	guard.begin("Child100")
	for near in [false,true]:
		for pose in [[3,"girl","Варя"],[0,"girl","Дуня"],[3,"boy","Сашка"],[0,"boy","Митя"],[3,"",""],[0,"",""]]:
			_street(pose[0],pose[1],pose[2],near)
			await get_tree().process_frame
	var forms := {}
	for tag in ["Митя","Сашка","Вера","Дуня","Нюра","Девочка","Варя"]:
		var growth := Street._growth100(3,"girl",tag)
		var tip := Street._child100(Vector3(.0,-.008,-.124),Vector4(1.,1.,1.,.0),growth)
		check(not forms.has(tip.z) and absf(tip.x)<.00001,"distinct nose bridge "+tag)
		forms[tip.z]=true
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Child100")
	guard.finish(passed,failed)
