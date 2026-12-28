extends Node3D
const Cast := preload("res://src/rendering/cast_hand87.gd")
const Grip := preload("res://src/rendering/grip105.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/grip105.gdshaderinc"
void fragment(){
	float a=UV.x*6.2831853;
	vec3 p,n;
	float digit=1.;
	if (contact_kind105<3) {
		vec4 root=UV.y<.5?start105:join105;
		vec4 endpt=UV.y<.5?join105:end105;
		vec3 axis=normalize(endpt.xyz-root.xyz);
		vec3 side=normalize(cross(axis,vec3(1.,.0,.0)));
		n=side*sin(a)+cross(axis,side)*cos(a);
		vec4 section=mix(root,endpt,.28+.44*fract(UV.y*2.));
		p=section.xyz-n*(section.w-.001);
	}else if (contact_kind105==3){
		// Closed sheet in the messenger's palm, both sides at the centre.
		p=vec3(.141,.018,.07945);
		digit=UV.y<.5?1.:5.;
		n=vec3(.0,.0,digit>4.?-1.:1.);
	}else{
		p=vec3(.02,-.001,.04);
		n=vec3(.0,-1.,.0);
	}
	float pressure=limit105(p,n,vec2(.0,-1.),vec2(2.72,digit),.0);
	float gap=p.y;
	if(contact_kind105<3){
		gap=min(shaft105(p,start105,join105,-n).w,shaft105(p,join105,end105,-n).w);
	}else if(contact_kind105==3){
		gap=abs(p.z-.079444)-.00217;
	}
	bool ok=gap>.000018 && gap<.00023 && pressure>.82 && abs(length(n)-1.)<.0004;
	vec3 anchor=vec3(.032,.0,.036);
	vec3 saved=anchor;
	limit105(anchor,n,vec2(.0,-1.),vec2(.0,-1.),.0);
	ok=ok && distance(anchor,saved)<.000001;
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


func _measure(h: Hand, centre: Transform3D, size: Vector3) -> float:
	var solver := Grip.new()
	solver._local=centre.affine_inverse()
	solver._radii=size
	solver._page=size==Vector3.ZERO
	var error := .0
	for d in 4:
		for j in 3: solver._original[j]=h.wrist.get_bone_pose_rotation(1+d*3+j)
		var residual := solver._contact(d,Vector3.ZERO)+.0003
		error+=minf(.030,absf(residual))
	return error


func _joints(page: bool, reflected: bool) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var h := Hand.new()
	h.mount(holder)
	h.wrist.scale.x=-1. if reflected else 1.
	var centre := Transform3D(Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN),Vector3(.0,-.022,-.11)) if page else Transform3D(
			h.wrist.basis.orthonormalized().transposed(),Vector3(.0,-.034,-.103))
	var size := Vector3.ZERO if page else Vector3(.042,.024,.045)
	var before := .0
	var after := .0
	var stable := true
	var turned := .0
	var initial: Array[Quaternion] = []
	var last: Array[Quaternion] = []
	for repeat in 2:
		h.pose(Vector4(.061,.047,.068,.094),.15,.12)
		for j in 15:
			if repeat==0: initial.append(h.wrist.get_bone_pose_rotation(j+1))
		before=_measure(h,centre,size)
		if page:
			Grip.sheet(h,centre.translated_local(Vector3(.0,.0,-.0007)),1.)
		else:
			Grip.cradle(h,centre.origin,size,1.)
		after=_measure(h,centre,size)
		for j in 15:
			var joint := h.wrist.get_bone_pose_rotation(j+1)
			turned=maxf(turned,initial[j].angle_to(joint))
			stable=stable and absf(joint.length()-1.)<.00002
			stable=stable and h.wrist.get_bone_pose_position(j+1).is_equal_approx(h.wrist.get_bone_rest(j+1).origin)
			if repeat==0: last.append(joint)
			else: stable=stable and joint.is_equal_approx(last[j])
	var label := ("paper" if page else "toy")+" reflected="+str(reflected)
	check(after<before-.0004,label+" pad error %.3f to %.3f mm"%[1000.*before,1000.*after])
	check(stable and turned<=.382 and turned>.001,label+" repeat, fixed lengths and limited angle %.4f"%turned)
	holder.free()


func _prop(mode: String) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var cast := Cast.new()
	cast.call(mode)
	cast.place(holder,Color(.43,.29,.21),false)
	var axis := cast.width105()
	cast.spread(.42,.28)
	check(axis.is_normalized() and cast.width105()==axis,mode+" wrist across knuckles")
	cast.mesh.visible=false
	check(cast.width105()==Vector3.ZERO,mode+" hidden grip")
	if DisplayServer.get_name()!="headless":
		var view := SubViewport.new()
		view.size=Vector2i(128,64)
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(view)
		var patch := ColorRect.new()
		patch.size=Vector2(view.size)
		var mat := ShaderMaterial.new()
		mat.shader=Shader.new()
		mat.shader.code=PROBE
		cast._support105(mat)
		patch.material=mat
		view.add_child(patch)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x,y)
				if pixel.g<.99 or pixel.r>.01: bad+=1
		check(image.get_size()==view.size and bad==0,"GPU "+mode+" signed clearance and pressure, invalid %d"%bad)
		view.free()
	holder.free()


func _run() -> void:
	guard.begin("Fingers105")
	for page: bool in [true,false]:
		for reflected: bool in [true,false]: _joints(page,reflected)
	for mode: String in ["pole","write","page","map_grip"]:
		await _prop(mode)
	guard.end("Fingers105")
	guard.finish(passed,failed)
