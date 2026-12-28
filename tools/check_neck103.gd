extends Node3D
## Exercise the live pose bindings and the actual cervical displacement.
const Bind := preload("res://src/rendering/throat97.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Mirror := preload("res://src/props/looking_glass.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/throat97.gdshaderinc"

mat3 yaw_probe(float a){
	float c=cos(a),s=sin(a);
	return mat3(vec3(c,.0,-s),vec3(.0,1.,.0),vec3(s,.0,c));
}
mat3 flex_probe(float a){
	float c=cos(a),s=sin(a);
	return mat3(vec3(1.,.0,.0),vec3(.0,c,s),vec3(.0,-s,c));
}
mat3 tilt_probe(float a){
	float c=cos(a),s=sin(a);
	return mat3(vec3(c,s,.0),vec3(-s,c,.0),vec3(.0,.0,1.));
}
vec3 response_probe(vec2 r,mat3 basis,vec3 drive){
	vec3 p=vec3(0.);
	vec3 n=vec3(r.x,.0,r.y);
	neck_bend103(p,n,r,-113.,basis,mat3(collar_frame97),.5,drive);
	return p;
}
void fragment(){
	vec2 right_side=normalize(vec2(.97,-.24));
	vec2 left_side=vec2(-right_side.x,right_side.y);
	vec3 quiet=vec3(.0,.0,.56);
	mat3 turn=yaw_probe(.88);
	float firm=length(response_probe(right_side,turn,quiet));
	float slack=length(response_probe(left_side,turn,quiet));
	bool ok=firm>slack+.001;
	ok=ok && abs(firm-length(response_probe(left_side,yaw_probe(-.88),quiet)))<.000002;
	ok=ok && length(response_probe(right_side,turn,vec3(.0,.0,.07)))<firm*.76;
	ok=ok && length(response_probe(right_side,tilt_probe(-.36),quiet))>
			length(response_probe(left_side,tilt_probe(-.36),quiet))+.0003;
	vec2 throat=vec2(0.,-1.);
	vec3 spoken=response_probe(throat,mat3(1.),vec3(1.,0.,.56));
	ok=ok && spoken.y>.001 && length(response_probe(throat,mat3(1.),quiet))<.00001;
	ok=ok && length(response_probe(throat,flex_probe(-.48),quiet))>.00025;
	float a=6.2831853*UV.x;
	float y=-153.+80.*UV.y;
	vec3 radial=vec3(sin(a),0.,-cos(a));
	vec3 drive=vec3(UV.x,1.-UV.y,.51);
	mat3 head=yaw_probe(2.5*UV.y-1.25)*flex_probe(.47*cos(a))*tilt_probe(.29*sin(a));
	vec3 n=head*radial;
	vec3 rise=vec3(.0);
	neck_bend103(rise,n,radial.xz,y,head,mat3(collar_frame97),1.-UV.y,drive);
	ok=ok && length(rise)<.0065 && abs(length(n)-1.)<.0002 && dot(n,head*radial)>.70;
	// Turning the entire actor cannot add muscle activity.
	mat3 room=yaw_probe(.73)*tilt_probe(-.2);
	vec3 q=vec3(0.);
	vec3 rot=room*head*radial;
	neck_bend103(q,rot,radial.xz,y,room*head,room*mat3(collar_frame97),1.-UV.y,drive);
	ok=ok && distance(q,room*rise)<.000003 && distance(rot,room*n)<.0004;
	// The hidden ring and the jaw match the original fit even while
	// speaking, including the open collar below the sternum.
	vec3 rim=vec3(0.,-.154,.012)+head*radial*.055;
	n=head*radial;
	throat103(rim,n,vec3(.0,-154.,12.)+55.*radial,head,drive);
	float inset=open_collar97?smoothstep(.47,.99,-radial.z):0.;
	vec3 target=(collar_frame97*vec4(radial-vec3(0.,.352,.671)*inset,1.)).xyz;
	ok=ok && distance(rim,target)<.000002 && abs(length(n)-1.)<.0002;
	vec3 jaw=vec3(.0,-.072,.012)+head*radial*.067;
	vec3 expected=jaw;
	throat103(jaw,n,vec3(.0,-72.,12.)+67.*radial,head,drive);
	ok=ok && distance(jaw,expected)<.000001;
	COLOR=vec4(.0,ok?1.:.0,.0,1.);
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


func _error(mat: ShaderMaterial, origin: Transform3D, target: Transform3D) -> float:
	var value: Variant = mat.get_shader_parameter(&"collar_frame97")
	if not value is Transform3D: return INF
	var ring: Transform3D = origin*value
	var worst := .0
	for v: Vector3 in [Vector3.ZERO,Vector3.RIGHT,Vector3.FORWARD,Vector3.UP]:
		worst = maxf(worst,(ring*v).distance_to(target*v))
	return worst


func _bindings() -> void:
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code="shader_type spatial; uniform mat4 collar_frame97;"
	var head := MeshInstance3D.new()
	head.name="Head"
	head.position=Vector3(.0,1.62,.0)
	head.material_override=skin
	var coat := MeshInstance3D.new()
	var stride := Stride.new()
	stride._coat=coat
	stride._head.append(head)
	stride._fittings.append(head.transform)
	stride._pivot=head.position
	var mirror := Mirror.new()
	mirror._face=skin
	mirror._head=head
	mirror._jumper=coat
	var patrol := .0
	var silver := .0
	var street := .0
	for k in 37:
		var t := k*TAU/37.
		coat.transform=Transform3D(Basis(Vector3.RIGHT,.12*sin(t)),Vector3(.0,.975,.0))
		if k==17:
			skin=skin.duplicate() as ShaderMaterial
			head.material_override=skin
			mirror._face=skin
		stride.face(Vector2(1.11*cos(t),.44*sin(t)))
		var ring := Bind.opening(Vector3(.0,.506,.006),.061,.064,.066,false)
		patrol=maxf(patrol,_error(skin,head.transform,coat.transform*ring))
		Bind.street(skin,coat.transform,.93)
		ring=Bind.opening(Vector3(.0,.492,-.006),.063*.93,.062*(.27+.73*.93),.087,false)
		street=maxf(street,_error(skin,Transform3D.IDENTITY,coat.transform*ring))
		head.transform=Transform3D(Basis.from_euler(Vector3(.48*sin(t),PI+cos(t),.19))*Basis.from_scale(
				Vector3(.905,.83,.92)),Vector3.ZERO)
		coat.transform=Transform3D(Basis(Vector3.BACK,-.025),Vector3.UP*.003*sin(t))
		mirror._neck103()
		ring=Bind.opening(Vector3(.0,-.15,-.002),.050,.051,.083)
		silver=maxf(silver,_error(skin,head.transform,coat.transform*ring))
	check(patrol<.000002,"patrol, head turn and relief change %.6f mm"%(patrol*1000.))
	check(street<.000002,"street and column %.6f mm"%(street*1000.))
	check(silver<.000002,"mirror, nonuniform child scale %.6f mm"%(silver*1000.))
	mirror.free()
	head.free()
	coat.free()


func _probe() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(256,128)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	mat.set_shader_parameter("collar_frame97",Bind.opening(Vector3(0.,-.154,.0),.060,.060,.075,false))
	patch.material=mat
	view.add_child(patch)
	for opened: bool in [false,true]:
		mat.set_shader_parameter("open_collar97",opened)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x,y)
				if pixel.g<.99 or pixel.r>.01: bad+=1
		check(image.get_size()==view.size and bad==0,"GPU opening %s muscles, stress, voice, anchors and normals, rejected %d"%[opened,bad])
	view.free()


func _run() -> void:
	guard.begin("Neck103")
	_bindings()
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Neck103")
	guard.finish(passed,failed)
