extends Node3D

const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/nail107.gdshaderinc"
#include "res://src/rendering/shaders/glove107.gdshaderinc"

void fragment(){
	// Five adjacent fingers in each of the two parameterisations.
	float id=floor(UV.x*5.)+1.;
	bool first=UV.y>.5;
	float u=2.*fract(UV.x*5.)-1.;
	float v=fract(UV.y*2.);
	float seed=first?7.16:1.31;
	vec2 q=vec2(u,sqrt(max(.0,1.-u*u)));
	vec2 t=vec2(v*3.36,id);
	vec4 d=plate107(q,t,seed,first);
	float mask=cover107(d,q.y);
	bool ok=cover107(d,-q.y)==.0;
	if(abs(u)<.34 && t.x>2.59 && t.x<2.91)ok=ok && mask>.98;
	if(abs(u)>.9 || t.x<2.28 || t.x>3.2)ok=ok && mask<.01;
	vec3 p=vec3(u*.009,v*.059,.0);
	vec3 n=vec3(.0,.0,1.);
	vec3 m=n;
	vec3 tint=vec3(.6);
	vec3 bare=tint;
	float gloss=.6;
	float back=.6;
	digit_surface107(q,t,d,mask,vec2(1.),.61,seed,.24,p,n,tint,gloss);
	digit_surface107(q,t,d,mask,vec2(1.),.61,seed,.24,p*vec3(-1.,1.,1.),m,bare,back);
	ok=ok && abs(length(n)-1.)<.0005 && distance(n,m*vec3(-1.,1.,1.))<.0005;
	ok=ok && gloss>=.19 && gloss<=.96 && all(greaterThan(tint,vec3(.0)));
	// The rough free edge is less polished than the nail bed.
	if(mask>.99){
		ok=ok && gloss<.59;
		if(d.z>1.5 && abs(d.w)<.52)ok=ok && gloss<.44;
		if(d.z<.25)ok=ok && gloss>.45;
	}
	vec3 far_n=vec3(.0,.0,1.);
	digit_surface107(q,t,d,mask,vec2(.0),.61,seed,.2,p*48.,far_n,bare,back);
	ok=ok && length(far_n.xy)<.0001;
	// The same kernel is used after posing both left and right gloves.
	float side=first?1.:-1.;
	float r=.008+.003*id;
	vec3 handle=vec3(u*.033,(v-.5)*.064,.02);
	vec3 idle=handle;
	float release=fit_glove107(idle,vec4(.0),.0,side);
	float pressure=fit_glove107(handle,vec4(.0,.0,.0,r),1.,side);
	ok=ok && release==.0 && length(handle.xy)>=r+.00034 && handle.z==idle.z;
	if(length(idle.xy)>=r+.00035)ok=ok && distance(handle,idle)<.000001;
	vec2 norm=vec2(.8,.6*side);
	vec2 along=vec2(norm.y,-norm.x);
	vec2 edge=first?vec2(-.027,.111):vec2(.055,-.109);
	vec3 sheet=vec3(along*(u*.056)+norm*(v-.5)*.016,(v-.5)*.048);
	float book=fit_glove107(sheet,vec4(norm,edge),1.,side);
	vec3 gap=vec3(.0867,.1192,.00585)-abs(vec3(dot(sheet.xy,along)+edge.x,
			edge.y-sheet.z,dot(sheet.xy,norm)));
	ok=ok && min(gap.x,min(gap.y,gap.z))<.000001;
	COLOR=vec4(mask,ok?1.:.0,length(n.xy),1.);
}
"""

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(800,896)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	var varied := 0
	var raised := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99: bad+=1
			if pixel.r>.2: varied+=1
			if pixel.b>.08: raised+=1
	check(image.get_size()==view.size and bad==0,"GPU nail bed, volar exclusion, mirrored normals, focus, rods and wallet, rejected %d"%bad)
	check(varied>65000 and varied<122000 and raised>3500,"GPU distinct nail coverage and microrelief, %d / %d pixels"%[varied,raised])
	view.free()


func _run() -> void:
	guard.begin("Nails107")
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Nails107")
	guard.finish(passed,failed)
