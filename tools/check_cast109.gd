extends Node3D
const Cast:=preload("res://src/rendering/cast_hand87.gd")
const Stage:=preload("res://src/rendering/before_neighbors.gd")
const PROBE:="""
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/grip105.gdshaderinc"
#include "res://src/rendering/shaders/cast_touch109.gdshaderinc"
void fragment(){
	float depth=mix(.0004,.005,UV.x);
	float theta=UV.y*6.28;
	vec3 dir=vec3(cos(theta),sin(theta),.0);
	vec3 p=dir*(.041-depth);
	vec3 n=-dir;
	vec2 contact=touch109(p,n,vec2(2.84,1.));
	float travel=length(p)-(.041-depth);
	bool valid=abs(travel-.64*(depth+.00012))<.00001 && contact.x>.97 && contact.y>.07;
	vec3 far_point=dir*.064;
	vec3 point=far_point;
	vec2 air=touch109(point,n,vec2(2.84,1.));
	valid=valid && length(air)<.00001 && distance(point,far_point)<.000001;
	COLOR=vec4(.0,valid?1.:.0,.0,1.);
}
"""
@onready var guard=$RunGuard
var passed:=0
var failed:=0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _shape(fine: bool, side: float) -> void:
	var holder:=Node3D.new()
	add_child(holder)
	var hand:=Cast.new()
	hand.bundle(side)
	hand.place(holder,Color(.42,.305,.247),fine)
	var body:=hand.mesh.mesh as ArrayMesh
	var attrs:=body.surface_get_arrays(0)
	var uv: PackedVector2Array=attrs[Mesh.ARRAY_TEX_UV]
	var chart: PackedVector2Array=attrs[Mesh.ARRAY_TEX_UV2]
	var shapes:=body.surface_get_blend_shape_arrays(0)
	var four: PackedVector3Array=shapes[0][Mesh.ARRAY_VERTEX]
	var thumb: PackedVector3Array=shapes[1][Mesh.ARRAY_VERTEX]
	var ball:=.0
	var crown:=.0
	var still:=.0
	for j in chart.size():
		if chart[j].y>.5: continue
		var t:=chart[j].x
		if t<.16:
			still=maxf(still,maxf(four[j].length(),thumb[j].length()))
		if t>.67 and t<.93 and uv[j].y>.36:
			crown=maxf(crown,four[j].length())
		if t>.38 and t<.69 and uv[j].y<-.49 and uv[j].x>.24:
			ball=maxf(ball,thumb[j].length())
	check(ball>.002 and ball<.009,"thenar travel %.3f mm, fine %s, side %d"%[ball*1000.,fine,side])
	check(crown>.0003 and crown<.004,"metacarpal prominence changes %.3f mm"%[crown*1000.])
	check(still<.00001,"no motion at wrist anchor")
	holder.free()


func _cheek() -> void:
	var man:=Stage.Neighbor.new()
	add_child(man)
	man.dress(0)
	var hand:=man._fingers87[0]
	var mat: ShaderMaterial=hand.mesh.material_override
	var minimum:=1.
	var maximum:=-1.
	var last:=Vector3.ZERO
	var jump:=.0
	var highest:=-INF
	for k in 21:
		man.listen(13.23+.8*k/20.)
		var sphere: Vector4=mat.get_shader_parameter(&"cheek109")
		var p: Vector4=hand.contact108.posed[8]
		var depth:=p.w+sphere.w-Vector3(sphere.x-p.x,sphere.y-p.y,sphere.z-p.z).length()
		minimum=minf(minimum,depth)
		maximum=maxf(maximum,depth)
		var pad: Vector4=man._skin.get_shader_parameter(&"pad109")
		var tip:=Vector3(pad.x,pad.y,pad.z)
		var frame:=man._head.transform.affine_inverse()*man._hands[0].transform
		for j in range(9,36):
			var other: Vector4=hand.contact108.posed[j]
			var q: Vector3=frame*Vector3(other.x,other.y,other.z)
			highest=maxf(highest,q.y+other.w/.94)
		if k>0: jump=maxf(jump,tip.distance_to(last))
		last=tip
	check(highest<.0,"other fingers below eye line, highest %.2f mm"%(1000.*highest))
	check(minimum>.001 and maximum<.005,"brush pressure %.2f..%.2f mm"%[1000.*minimum,1000.*maximum])
	check(jump<.011,"continuous 40 ms sweep along cheek %.3f mm"%(jump*1000.))
	var end:=man._hands[0].transform
	man.listen(15.1)
	var gone: Vector4=mat.get_shader_parameter(&"cheek109")
	var clear: Vector4=man._skin.get_shader_parameter(&"pad109")
	check(gone.w==.0 and clear.w==.0,"both sides release")
	man.listen(14.03)
	check(end.is_equal_approx(man._hands[0].transform),"stroke restored after seek")
	man.free()


func _joined() -> void:
	var man:=Stage.Neighbor.new()
	add_child(man)
	man.dress(1)
	man.listen(15.4)
	var a:=man._fingers87[0]
	var b:=man._fingers87[1]
	var mat: ShaderMaterial=b.mesh.material_override
	var other: ShaderMaterial=a.mesh.material_override
	var relative:=man._hands[1].transform.affine_inverse()*man._hands[0].transform
	var axes: PackedVector4Array=mat.get_shader_parameter(&"peer109")
	var actual:=Vector3(axes[3].x,axes[3].y,axes[3].z)
	var p:=a.contact108.posed[8]
	var expected:=relative*Vector3(p.x,p.y,p.z)
	check(actual.distance_to(expected)<.00001 and axes.size()==20,"opposing fingertips in palm frame")
	check(mat.get_shader_parameter(&"paired109") and other.get_shader_parameter(&"paired109"),"both hands sense each other")
	var palm: Transform3D=mat.get_shader_parameter(&"palm109")
	var spans: Vector3=mat.get_shader_parameter(&"spans109")
	var gap:=1.
	for j in 4:
		var ray:=b.contact108.posed[9*j+8]
		var unit: Vector3=(palm*Vector3(ray.x,ray.y,ray.z))/spans
		gap=minf(gap,(unit.length()-1.)*spans.y-ray.w)
	check(gap>-.008 and gap<.001,"finger contact on back of hand %.3f mm"%(gap*1000.))
	var index: Vector4=man._thread.get_shader_parameter(&"index109")
	var pad:=b.contact108.posed[8]
	var delta:=man._arms[0].transform*Vector3(index.x,index.y,index.z)-man._hands[1].transform*Vector3(pad.x,pad.y,pad.z)
	var edge: Vector4=mat.get_shader_parameter(&"edge109")
	var cuff:=Vector3(edge.x-pad.x,edge.y-pad.y,edge.z-pad.z).length()-pad.w-edge.w
	check(delta.length()<.00001 and absf(cuff)<.016,"matching pad on sleeve, cuff gap %.2f mm"%(cuff*1000.))
	man.listen(3.)
	check(not mat.get_shader_parameter(&"paired109"),"separation clears peer responses")
	man.listen(15.4)
	check(axes==mat.get_shader_parameter(&"peer109"),"paired contacts restored on seek")
	man.free()


func _gpu() -> void:
	var view:=SubViewport.new()
	view.size=Vector2i(128,96)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch:=ColorRect.new()
	patch.size=Vector2(view.size)
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	mat.set_shader_parameter(&"cheek109",Vector4(.0,.0,.0,.041))
	patch.material=mat
	view.add_child(patch)
	for j in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame:=view.get_texture().get_image()
	var bad:=0
	for y in frame.get_height():
		for x in frame.get_width():
			var pixel:=frame.get_pixel(x,y)
			bad+=int(pixel.g<.99 or pixel.r>.01)
	check(frame.get_size()==view.size and bad==0,"shader pressure, distance and release, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Cast109")
	for side: float in [-1.,1.]:
		for fine in [true,false]:
			_shape(fine,side)
	_cheek()
	_joined()
	if DisplayServer.get_name()!="headless":
		await _gpu()
	guard.end("Cast109")
	guard.finish(passed,failed)
