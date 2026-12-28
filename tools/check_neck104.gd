extends Node3D
## Test the solver on the same actor twice at one timestamp, then test
## the actual vertex routine with the strongest admissible inputs.
const Bind := preload("res://src/rendering/throat97.gd")
const Sim := Bind.Neck
const Resp := Sim.Resp
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/throat97.gdshaderinc"
void fragment(){
	float a=UV.x*6.2831853;
	float y=-156.+87.*UV.y;
	float yaw=1.27*sin(a+1.6*UV.y);
	float s=sin(yaw), c=cos(yaw);
	mat3 head=mat3(vec3(c,0.,-s),vec3(0.,1.,0.),vec3(s,0.,c));
	vec3 radial=vec3(sin(a),0.,-cos(a));
	vec3 drive=vec3(UV.x,1.-UV.y,.41);
	vec3 at=vec3(.0,y*.001,.012)+.056*head*radial;
	vec3 n=head*radial;
	vec3 p=at;
	throat103(p,n,vec3(.0,y,12.)+56.*radial,head,drive);
	bool ok=abs(length(n)-1.)<.0002 && length(p-at)<.139;
	if(y>=-72.) ok=ok && distance(p,at)<.000001;
	if(y<=-154.){
		float inset=open_collar97?smoothstep(.47,.99,-radial.z):0.;
		vec3 target=(collar_frame97*vec4(radial-vec3(.0,.352,.671)*inset,1.)).xyz;
		ok=ok && distance(p,target)<.000002;
	}
	vec3 front=vec3(.0);
	vec3 nf=vec3(.0,.0,-1.);
	neck_bend103(front,nf,vec2(.0,-1.),-106.,mat3(1.),mat3(collar_frame97),.45,vec3(0.,0.,.51));
	// At rest the centreline has no lateral motion. This proves that
	// the material receives live displacement, including deceleration.
	ok=ok && front.x>.00032 && front.y<-.00047 && abs(length(nf)-1.)<.0002;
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


func _rate(rate: int) -> Vector4:
	var sim := Sim.new()
	var peak := .0
	var lag := .0
	var at := Vector4.ZERO
	var repeat := true
	for k in 2*rate+1:
		var t := float(k)/rate
		var u := smoothstep(.18,.75,t)
		var axes := Basis.from_euler(Vector3(-.27*u,.88*u,-.24*u))
		var frame := Transform3D(axes,Vector3(.0,.048*u,-.21*u))
		var air := Vector2(.76,.67)*u
		sim.advance(t,.32,Basis.IDENTITY,frame,air,false)
		var motion := sim.tissue
		var strain := sim.tendons
		if k*2==rate: at=strain
		peak=maxf(peak,Vector3(motion.x,motion.y,motion.z).length())
		lag=maxf(lag,absf(strain.x))
		# Last-minute corrections at the same time must not inject a kick.
		sim.advance(t,.32,Basis.IDENTITY,Transform3D.IDENTITY,air,false)
		sim.advance(t,.32,Basis.IDENTITY,frame,air,false)
		repeat=repeat and motion==sim.tissue and strain==sim.tendons
	var label := "%d Hz "%rate
	check(repeat,label+"repeated pose and director override")
	check(peak>.035 and peak<=1.141 and lag>.04 and lag<=.361,label+"peak %.4f mm, lag %.4f"%[peak,lag])
	check(at.x<-.032 and at.w>.05 and at.w<.46,label+"elastic delay on inhalation and yaw")
	check(sim.tissue.length()<.001 and absf(sim.tendons.x)<.001,label+"release to rest")
	return at


func _cuts() -> void:
	var sim := Sim.new()
	var pose := Transform3D.IDENTITY
	for i in 12:
		pose.origin.x=.02*i
		sim.advance(i/60.,.0,Basis.IDENTITY,pose,Vector2.ZERO,false)
	check(sim.tissue.length()<.001,"no drift at constant speed")
	pose.origin.z=.5
	sim.advance(.2,.0,Basis.IDENTITY,pose,Vector2.ZERO,false)
	check(sim.tissue==Vector4.ZERO and sim.tendons==Vector4.ZERO,"teleport")
	pose.basis=Basis(Vector3.UP,.64)
	sim.advance(.23,.0,Basis.IDENTITY,pose,Vector2.ONE,false)
	check(sim.tendons.x<-.1,"lag on reversal")
	sim.advance(.03,.0,Basis.IDENTITY,pose,Vector2.ZERO,false)
	check(sim.tendons==Vector4.ZERO and sim.tissue==Vector4.ZERO,"rewind")


func _pair() -> void:
	var rig := Node3D.new()
	var one := Node3D.new()
	var two := Node3D.new()
	rig.add_child(one)
	rig.add_child(two)
	var m := ShaderMaterial.new()
	m.shader=Shader.new()
	m.shader.code="shader_type spatial; uniform mat4 collar_frame97; uniform vec4 tendon104; uniform vec4 drift104;"
	var n := m.duplicate() as ShaderMaterial
	for i in 31:
		var t := i/60.
		one.rotation.y=PI+smoothstep(.0,.55,t)
		two.rotation.y=PI-.7*smoothstep(.0,.55,t)
		Resp.solve(rig,t,.43,.38,.1,false,false)
		Resp.solve(rig,t,2.4,.15,.0,true,false,Sim.PARTNER)
		Bind.bind_pose(m,one,null,Vector3(-.056,1.023,.011),.057,.059,.072)
		Bind.bind_pose(n,two,null,Vector3(.185,.92,.242),.045,.047,.061,true,Sim.PARTNER)
	var a: Vector4=m.get_shader_parameter(&"tendon104")
	var b: Vector4=n.get_shader_parameter(&"tendon104")
	if not GameState.flag("reduce_motion"):
		check(a.x<-.018 and b.x>.012 and absf(a.w-b.w)>.03,"mother and child load independently")
	Resp.solve(rig,.53,.43,.38,.1,false,true)
	Bind.bind_pose(m,one,null,Vector3(-.056,1.023,.011),.057,.059,.072)
	check(m.get_shader_parameter(&"tendon104")==Vector4.ZERO and m.get_shader_parameter(&"drift104")==Vector4.ZERO,"still pose clears both responses")
	check(n.get_shader_parameter(&"tendon104")==b,"child continues while adult is held")
	rig.free()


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
	mat.set_shader_parameter("tendon104",Vector4(.27,-.11,.13,.98))
	mat.set_shader_parameter("drift104",Vector4(.61,-.37,.32,.6))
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
		check(image.get_size()==view.size and bad==0,"GPU collar %s, free motion, speech seam and normal bounds, rejected %d"%[opened,bad])
	view.free()


func _run() -> void:
	guard.begin("Neck104")
	var a := _rate(30)
	var b := _rate(60)
	var c := _rate(120)
	check(a.distance_to(c)<.007 and b.distance_to(c)<.003,"frame rate convergence")
	_cuts()
	_pair()
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Neck104")
	guard.finish(passed,failed)
