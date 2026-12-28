extends Node3D
## History-dependent respiratory loading, rib deformations and the sling
## over the commander's coat. Includes a finite-difference GPU probe.
const Resp := preload("res://src/rendering/respiration103.gd")
const Strap := preload("res://src/rendering/strap104.gd")
const PAD := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/scapula103.gdshaderinc"
void warp104(inout vec3 v, inout vec3 n, float f, float lean){
	vec3 r=v-vec3((v.y-.28)*lean,.0,.0);
	ribs104(v,n,r,.43,.20,f,lean,vec2(.98,.73));
	blade103(v,n,vec3(.0,.43,.0),.20,f,.82,.6);
}
void fragment(){
	bool valid=true;
	for(int i=0;i<2;i++){
		float f=i==0?-1.:1.;
		float lean=i==0?.0:.52;
		vec3 p=vec3((UV.x-.5)*.49,UV.y*.49,f*(.093+.044*UV.y));
		vec3 n=normalize(vec3(.0,-.044/.49,f));
		vec3 base=p;
		vec3 dx=vec3(.00008,.0,.0);
		vec3 dy=vec3(.0,.00008,.00008*.044*f/.49);
		vec3 a=p+dx,b=p-dx,c=p+dy,d=p-dy;
		vec3 tmp=n;
		warp104(a,tmp,f,lean);
		warp104(b,tmp,f,lean);
		warp104(c,tmp,f,lean);
		warp104(d,tmp,f,lean);
		warp104(p,n,f,lean);
		valid=valid && abs(length(n)-1.)<.0002 && distance(base,p)<.009;
		valid=valid && abs(dot(n,normalize(a-b)))<.0015 && abs(dot(n,normalize(c-d)))<.0015;
		if(base.y<.09 || base.y>.465) valid=valid && base==p;
	}
	vec3 patch104=vec3(.11,.245,.144),axis104=vec3(1.,.0,.0);
	ribs104(patch104,axis104,patch104,.43,.20,1.,.0,vec2(1.,.54));
	valid=valid && patch104.x>.111 && patch104.y>.246;
	COLOR=vec4(0.,valid?1.:0.,0.,1.);
}
"""

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func _ramp(rate: int) -> Vector2:
	var effort := Resp.Drive.new()
	for i in rate+1:
		var t := float(i)/rate
		effort.integrate(t,.0,Vector2(t,1.-t),false)
	return effort.strain


func _dynamics() -> void:
	var a := _ramp(30)
	var b := _ramp(120)
	check(a.distance_to(b)<.00001 and a.x>.8 and a.x<.9,"same ramp at 30 and 120 fps")
	var h := RefCounted.new()
	Resp.solve(h,.0,.47,.0,.0,false,false)
	Resp.solve(h,.01,.47,1.,.0,false,false)
	var load_at: Resp.Drive = h.get_meta(&"_respiratory104")
	var start := load_at.strain.x
	var at := Resp.solve(h,.11,.47,1.,.0,false,false)
	check(start>0. and start<.02 and load_at.strain.x>.2 and load_at.strain.x<.5,"finite recruitment under a sudden load")
	check(Resp.solve(h,.11,.47,1.,.0,false,false)==at,"repeated draw does not step the spring")
	var rewind := Resp.solve(h,.045,.47,.0,.0,false,false)
	check(rewind.is_equal_approx(Resp.cycle(.045,.47,.0,.0,false,false)) and load_at.velocity==Vector2.ZERO,"rewind resets momentum")
	Resp.solve(h,.25,.91,.2,.3,true,false,&"_dependent104")
	var quiet := Resp.solve(h,.3,.47,.3,.0,false,true)
	check(quiet==Vector2.ZERO and not h.has_meta(&"_respiratory104") and h.has_meta(&"_dependent104"),"quiet mode resets only the requested actor")
	var peak := Vector2.ZERO
	var stamps := Vector2i.ZERO
	for i in 240:
		var value := Resp.cycle(i/60.,.0,.25,.0,false,false)
		for j in 2:
			if value[j]>peak[j]:
				peak[j]=value[j]
				stamps[j]=i
	check(stamps.y>stamps.x+3 and stamps.y<stamps.x+16 and peak.y>.5,"lower wall trails upper ribs by %d ticks"%(stamps.y-stamps.x))


func _sling() -> void:
	var model := preload("res://src/rendering/dugout_commander.gd").new()
	add_child(model)
	var belt: MeshInstance3D = model._body.get_meta(&"_sling104")
	var coat: MeshInstance3D = model._body.get_meta(&"_stage_jacket102")
	var mesh := belt.mesh as ArrayMesh
	var data := mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tris: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var count := Strap.SECTION.size()
	var rows := (Strap.PATH.size()-1)*Strap.STEPS+1
	var good := xyz.size()==count*rows and tris.size()==(rows-1)*count*6
	var clearance := INF
	var near := 0
	# Cover the strip between stations as well as the actual vertices.
	for i in range(0,tris.size(),3):
		var a := xyz[tris[i]]
		var b := xyz[tris[i+1]]
		var c := xyz[tris[i+2]]
		good = good and (b-a).cross(c-a).length_squared()>1.e-14
		for p: Vector3 in [a,(b+c)*.5,(a+b+c)/3.]:
			for j in 3:
				if Vector2(p.x-.009,p.y-.117-.066*j).length()<.009:
					clearance = minf(clearance,p.z-.173)
					near += 1
	check(good,"continuous section with no collapsed triangles")
	check(near>0 and clearance>.0007,"clearance over raised studs %.3f mm, samples %d"%[1000.*clearance,near])
	var locked := belt.skeleton==coat.skeleton or belt.get_node(belt.skeleton)==coat.get_node(coat.skeleton)
	for i in 48:
		model.pose(2.+i/15.,.41,false)
		for j in 2:
			locked = locked and belt.get_blend_shape_value(j)==coat.get_blend_shape_value(j)
	model.pose(6.,.0,true)
	check(locked and belt.mesh==mesh and belt.get_blend_shape_value(0)==0.,"sling follows both chest channels and their reset")
	model.free()


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,96)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PAD
	patch.material=mat
	view.add_child(patch)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	for y in image.get_height():
		for x in image.get_width():
			bad += int(image.get_pixel(x,y).g<.97)
	check(bad==0,"rib and pectoral gradients on upright and leaning garments, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Chest104")
	_dynamics()
	_sling()
	if DisplayServer.get_name()!="headless":
		await _gpu()
	guard.end("Chest104")
	guard.finish(passed,failed)
