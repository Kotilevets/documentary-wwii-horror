extends Node3D
## Run the production relief and pressure fields on a mirrored pair.
const Reach := preload("res://src/player/reach_gesture.gd")
const FIELD := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/palm106.gdshaderinc"
#include "res://src/player/pads88.gdshaderinc"
#include "res://src/player/contact107.gdshaderinc"
#include "res://src/player/pair109.gdshaderinc"
#include "res://src/player/flex109.gdshaderinc"
void fragment(){
	vec3 n=vec3(.0,-1.,.0);
	vec3 normal109=n;
	vec3 response=vec3(.0);
	if(UV.x<.33){
		vec3 p=mix(roots108[0].xyz,pads88[0].xyz,.56)+7.9*n;
		vec4 hit=visitor109(p);
		vec3 shift=yield109(p,0,hit,n,1.,1.,response,normal109);
		vec3 next=p+shift;
		float residual=chain108(next,0,false).w-visitor109(next).w;
		COLOR=vec4(clamp(shift.y*.25,.0,1.),response.x,max(.0,residual),1.);
	}else if(UV.x<.67){
		normal109=-n;
		vec3 move=body_stop109(n*17.,-n,1.,1.,response,normal109);
		COLOR=vec4(dot(n,move)*.25,response.x,response.y,1.);
	}else{
		vec2 blush;
		vec3 lift=heads109(vec2(-8.,72.),1.,blush);
		vec3 axis=normalize(pads88[12].xyz-roots108[4].xyz);
		vec3 center=roots108[4].xyz+axis*12.;
		vec3 rooted;
		vec3 radial;
		vec3 p=socket109(center+vec3(-7.,6.,.0),vec2(.0,12.),1.,axis,1.,rooted,radial);
		COLOR=vec4(length(lift)/4.,blush.x,length(radial)*.25+length(p-rooted)*.01,1.);
	}
}
"""
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _sweep(a: HandRig) -> void:
	var least := INF
	var last := Vector3.ZERO
	var step := .0
	for i in 121:
		var phase := i/120.
		a.pose(Vector4.ONE*phase,phase,.51)
		a._sample_pads()
		var tip := a._pads[14]
		var end := Vector3(tip.x,tip.y,tip.z)
		if i>0: step=maxf(step,last.distance_to(end))
		last=end
		var thumb: Vector3 = HandRig.BASE[4]
		for k in range(12,15):
			var b := a._pads[k]
			var next := Vector3(b.x,b.y,b.z)
			for digit in 4:
				var start: Vector3 = HandRig.BASE[digit]
				for h in 3:
					var d := a._pads[3*digit+h]
					var finish := Vector3(d.x,d.y,d.z)
					var close := Geometry3D.get_closest_points_between_segments(thumb,next,start,finish)
					least=minf(least,close[0].distance_to(close[1]))
					start=finish
			thumb=next
	check(least>11. and step<2.,"121 poses, minimum centreline %.3f mm, step %.3f mm"%[least,step])
	check(last.y< -51. and last.x> -25. and last.z> -56.,"thumb rests outside the curled index")


func _pair(a: HandRig,b: HandRig) -> void:
	a.pose(Vector4.ZERO,.0,.0)
	b.pose(Vector4(.15,.16,.17,.18),.21,.2)
	b.wrist.transform=Transform3D(Basis.from_scale(Vector3(.81,-.83,.87)),Vector3.DOWN*.026)
	a.touch_axis(Vector3.FORWARD*.05,Vector3.RIGHT,.008,.71)
	a.touch_body109(Vector3.DOWN*.08,Vector3.ONE*.064,.63,true)
	HandRig.pair109(a,b,.8)
	check(a._pressure109==.8 and b._pressure109==.8 and
			(a._peer109*b._peer109).is_equal_approx(Transform3D.IDENTITY),"reciprocal frames")
	var at := b._pads[14]
	var point := Vector3(at.x,at.y,at.z)
	var expected := a.wrist.to_local(b.wrist.to_global(point*.001))*1000.
	check(expected.distance_to(b._peer109*point)<.001 and a._peer109.basis.determinant()<.0,
			"mirrored, nonuniform wrist scale and millimetres")
	a.tint_skin(Color("b57857"))
	var mat := a.skin.material_override as ShaderMaterial
	check(mat.get_shader_parameter(&"peerPads109")==b._pads and a._shape.w>.7 and
			a._body109.w<-.6 and mat.get_shader_parameter(&"peer109")==a._peer109,
			"retint retains separate partner, garment and object")
	b.wrist.position.z=2.
	HandRig.pair109(a,b)
	check(a._pressure109==.0 and b._pressure109==.0,"separation clears both")
	b.wrist.position.z=.0
	HandRig.pair109(a,b)
	check(mat.get_shader_parameter(&"peerPads109")==b._pads and b._pressure109==1.,"seek back into contact")
	a.pose(Vector4.ZERO,.0,.0)
	check(a._body109.w==.0 and a._shape.w==.0 and b._pressure109==.0,"pose releases three constraints")


func _gpu(a: HandRig,b: HandRig) -> void:
	b.wrist.transform=Transform3D(Basis.from_scale(Vector3(1.,-1.,1.)),Vector3.DOWN*.014)
	b.pose(Vector4.ZERO,.0,.0)
	HandRig.pair109(a,b)
	var view := SubViewport.new()
	view.size=Vector2i(12,4)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=FIELD
	patch.material=mat
	view.add_child(patch)
	var first := .0
	for fabric in [false,true]:
		a.touch_body109(Vector3.ZERO,Vector3(.03,.02,.03),1.,fabric)
		for key in ["pads88","peer109","peerPads109","pressure109","bodyFrame109","body109"]:
			mat.set_shader_parameter(key,a.skin.material_override.get_shader_parameter(key))
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		var pair := img.get_pixel(1,1)
		var body := img.get_pixel(5,1)
		var back := img.get_pixel(10,1)
		if not fabric:
			first=body.r
			check(pair.r>.2 and pair.g>.34 and pair.b<.01,"GPU bilateral separation "+str(pair))
			check(body.r>.42 and body.g>.3 and back.r<.02,"GPU cheek and relaxed MCP "+str(body))
			a.pose(Vector4.ONE,1.,.0)
			a._sample_pads()
		else:
			check(body.r>.3 and body.r<first-.07 and body.g>.28,"GPU fabric yields "+str(body))
			check(back.r>.52 and back.g>.7 and back.b>.22,"GPU closed MCP and saddle "+str(back))
	view.free()


func _run() -> void:
	guard.begin("Player109")
	var a := HandRig.new()
	a.mount(self)
	var b := HandRig.new()
	b.mount(self,a)
	_sweep(a)
	_pair(a,b)
	if DisplayServer.get_name()!="headless": await _gpu(a,b)
	var arm := Reach.new()
	add_child(arm)
	arm.set_process(false)
	arm._right=a
	arm._build_left()
	arm._wrap(.84,1.)
	var gauze := arm._gauze.material_override as ShaderMaterial
	check(gauze.get_shader_parameter(&"pull109")>.5 and gauze.get_shader_parameter(&"pads88")==a._pads,
			"gauze follows the tucking index")
	arm._wrap(.98,1.)
	check(gauze.get_shader_parameter(&"pull109")==.0,"gauze unloads")
	guard.end("Player109")
	guard.finish(passed,failed)
