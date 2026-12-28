extends Node3D
## Test the actual mesh bindings and load history, plus the shared shader.
const Hair := preload("res://src/rendering/hair84.gd")
const Sim := Hair.Dynamics
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#define STREET102
#include "res://src/rendering/shaders/locks85.gdshaderinc"
void fragment(){
	float seed102=UV.x;
	vec2 st=vec2(.03+.42*seed102,1.);
	vec3 tip102=strand102(st,237./255.,vec3(0.));
	// One constant pulse in the last complete interval. Independent
	// evaluation of the two boundaries of the damped step response.
	float w=mix(24.,56.,seed102);
	float d=mix(28.,35.,seed102);
	float a=.5/32.;
	float b=1.5/32.;
	float q=exp(-d*a)*(cos(w*a)+d*sin(w*a)/w);
	float r=exp(-d*b)*(cos(w*b)+d*sin(w*b)/w);
	vec3 expected=loadB102.xyz*(1.85*(q-r)/(w*w+d*d));
	bool ok=distance(tip102,expected)<.000003;
	vec3 base=strand102(vec2(st.x,0.),226./255.,vec3(.003));
	ok=ok && length(base)<.000001;
	vec3 forced=strand102(vec2(st.x,.15),(226.+11.*UV.y)/255.,vec3(.1));
	ok=ok && abs(length(forced)-.0045*UV.y)<.000002;
	vec3 soft=strand102(vec2(.03,1.),237./255.,vec3(0.));
	vec3 stiff=strand102(vec2(.45,1.),237./255.,vec3(0.));
	ok=ok && length(soft-stiff)>.0002;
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


func _geometry(style: int, street: bool, fine: bool) -> void:
	var hair := Hair.new()
	hair._grow(style,Color.WHITE,fine,street)
	var roots := 0
	var mobile := {}
	var bad := 0
	var prior := Vector2.ZERO
	for i in hair._points.size():
		var tag := hair._binding102[i]
		if tag.x==.0: continue
		var level := roundf(hair._paint[i].a*255.)-226.
		if tag.y==.0:
			if level!=.0: bad+=1
			if prior.y!=.0 or prior.x!=tag.x: roots+=1
		elif prior.x!=tag.x or tag.y<prior.y: bad+=1
		if tag.x>=.5 or tag.y>1.: bad+=1
		prior = tag
		if level<.5: continue
		mobile[tag.x]=true
		var p := hair._points[i]*1000.
		var reach := 4.5*level/11.
		if hair._short and p.y+reach>48.001+hair._offset: bad+=1
		if hair._wrap:
			var y := p.y+12.
			var r := Vector2(p.x,y*(.84 if y>=.0 else 1.30)).length()
			var tilt := Hair.TILT97.x if street else Hair.TILT97.y
			if p.z+reach>Hair.BACK97 or p.y-reach<Hair.BASE97: bad+=1
			for cone: Vector2 in (Hair.STREET97 if street else Hair.STAGE97):
				if r+2.2*reach>cone.x+cone.y*(p.z+tilt*y): bad+=1
	check(roots>=8 and mobile.size()>=4 and bad==0,
			"%s street=%s fine=%s roots %d moving %d bad %d"%[Hair.Style.keys()[style],street,fine,roots,mobile.size(),bad])


func _history() -> void:
	var sim := Sim.new()
	var pulse := Vector3(2.,-1.,.3)
	sim._history102(1./32.,pulse)
	sim._history102(1./64.,Vector3.ZERO)
	check(sim.packet102(0)==Vector4(.0,.0,.0,.5) and sim.packet102(1)==Vector4(2.,-1.,.3,.0),"subframe pulse retained")
	var other := Sim.new()
	for i in 4: other._history102(1./128.,pulse)
	other._history102(1./64.,Vector3.ZERO)
	check(other._loads102==sim._loads102,"partition independent")
	var turn := Basis(Vector3.UP,PI*.5)
	var out := turn*pulse
	check(sim.packet102(1,turn).is_equal_approx(Vector4(out.x,out.y,out.z,.0)),"street orientation")
	sim.advance(.0,Transform3D.IDENTITY,false,.0)
	sim.advance(.02,Transform3D(Basis(Vector3.UP,.14),Vector3.ZERO),false,.0)
	var first := sim.packet102(0)
	sim.advance(.02,Transform3D.IDENTITY,false,.0)
	check(first==sim.packet102(0) and absf(first.x)>.001,"turn inertia and pause")
	sim.advance(.03,Transform3D.IDENTITY,true,1.)
	check(sim._loads102.count(Vector3.ZERO)==6 and sim._phase102==.0,"reduce motion")
	sim.advance(.06,Transform3D.IDENTITY,false,1.)
	sim.advance(.01,Transform3D.IDENTITY,false,1.)
	check(sim._loads102.count(Vector3.ZERO)==6 and sim._phase102==.0,"seek clears history")
	sim.advance(.04,Transform3D.IDENTITY,false,1.)
	sim.advance(.06,Transform3D(Basis.IDENTITY,Vector3.ONE),false,1.)
	check(sim._loads102.count(Vector3.ZERO)==6 and sim._phase102==.0,"camera cut")


func _probe() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(192,64)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var rect := ColorRect.new()
	rect.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	var sim := Sim.new()
	sim._history102(1./32.,Vector3(2.,-1.,.3))
	sim._history102(1./64.,Vector3.ZERO)
	sim.bind102(mat)
	rect.material=mat
	view.add_child(rect)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.r>.01: bad+=1
	check(image.get_size()==view.size and bad==0,"GPU damped step, distinct tips, pinned roots and clearance, invalid %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Strands102")
	_history()
	for style in Hair.Style.size():
		for fine: bool in [true,false]:
			_geometry(style,false,fine)
			_geometry(style,true,fine)
		await get_tree().process_frame
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Strands102")
	guard.finish(passed,failed)
