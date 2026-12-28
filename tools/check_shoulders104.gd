extends Node3D
const Crowd := preload("res://src/rendering/village_people.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Uniform := preload("res://src/rendering/figure_mesh.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/sleeve104.gdshaderinc"
void fragment(){
	float w=.6*UV.x;
	float angle=1.65*UV.y;
	vec3 ray=vec3(.048,0.,0.);
	vec3 centre=vec3(.19,.45,-.02);
	vec3 base=vec3(.17,.454,0.);
	vec4 turn=vec4(0.,0.,sin(.5*angle),cos(.5*angle));
	vec3 origin=mix(centre,base,w);
	vec3 p=origin+mix(rotate104(ray,turn),ray,w);
	vec3 n=normalize(p-origin);
	cap104(p,n,centre,base,vec4(0.,0.,1.,turn.z*turn.z),w);
	bool ok=abs(distance(p,origin)-.048)<.00001 && abs(length(n)-1.)<.0001;
	// An almost reversed wrist previously collapsed half-way through the turn.
	float q=3.135*UV.y;
	vec4 wrist=wrist104(.0,vec4(0.,sin(.5*q),0.,cos(.5*q)),UV.x);
	ok=ok && abs(length(rotate104(ray,wrist))-.048)<.00001;
	p=vec3(.063,-.156,0.);
	n=vec3(1.,0.,0.);
	muscle104(p,n,vec3(0.),vec3(0.,-1.,0.),UV.y);
	ok=ok && abs(p.x-.063*(1.+.119*UV.y))<.00001;
	p=vec3(.068,.0,.0);
	armhole104(p,n,vec3(.0),vec3(.0,-1.,.0),1.);
	ok=ok && p.x>.072 && p.x<=.0731;
	p=vec3(.145,.378,-.115);
	vec3 before=p;
	pull104(p,n,.186,UV);
	ok=ok && distance(p,before)<.019 && abs(length(n)-1.)<.0001;
	if(UV.x>.74 && UV.y>.74) ok=ok && distance(p,before)>.005;
	COLOR=vec4(0.,ok?1.:0.,0.,1.);
}
"""

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _sleeve(side: float,width: float) -> void:
	var cut := Crowd.Pattern.new()
	cut.frame_width = width
	cut.fine = false
	cut.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	cut._bind(3 if side<0. else 5)
	Crowd.Body.arm(cut,side,Color(.22,.21,.17,.85),false,false,false)
	var arrays := cut.surface.commit().surface_get_arrays(0)
	var tags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var edges: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	const RING := 15
	var intact := points.size()%RING==0
	var links := {}
	var count := 0
	var error := .0
	for i in points.size():
		if i%RING==0:
			intact = intact and points[i].distance_to(points[i+RING-1])<.00001
		if tags[i].y< -2.:
			var painted := -tags[i].y-(3. if side<0. else 4.)
			error = maxf(error,absf(painted-weights[i*4+1]))
			count+=1
		if i<6*RING:
			intact = intact and weights[i*4+1]>.999
	for i in range(0,edges.size(),3):
		var a := edges[i]
		var b := edges[i+1]
		var c := edges[i+2]
		var low := floori(mini(a,mini(b,c))/float(RING))
		var high := floori(maxi(a,maxi(b,c))/float(RING))
		if high==low+1: links[low]=true
	intact = intact and links.size()+1==floori(points.size()/float(RING))
	check(intact,"continuous cuff, elbow and crown with fixed wrist %.2f"%side)
	check(count>100 and error<.0025,"correct socket and shoulder weights %.2f"%side)


func _uniform() -> void:
	var chest := Basis.from_euler(Vector3(-.32,1.17,.05))
	for side: float in [-1.,1.]:
		var neutral := Stride.pull104(chest,chest,side)
		var raised := Stride.pull104(chest,chest*Basis(Vector3.RIGHT,1.43),side)
		check(neutral.length()<.02 and raised.x>.95 and raised.y>.6,"torso-relative raised sleeve "+str(side))
		var arm := Uniform._surface("Arm",Uniform.SECTIONS.Arm,20,side,4,side)
		var arrays := arm.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var valid := true
		for j in range(9*20,20*20):
			valid = valid and points[j].is_finite() and normals[j].length()>.99
		check(valid,"folded investigator sleeve and crown "+str(side))


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,96)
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
	for y in image.get_height():
		for x in image.get_width():
			var sample104 := image.get_pixel(x,y)
			if sample104.g<.99 or sample104.r>.01: bad+=1
	check(image.get_size()==view.size and bad==0,"GPU cap, shoulder pressure, sleeve and wrist, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Shoulders104")
	_sleeve(-1.,.864)
	_sleeve(1.,1.)
	_uniform()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Shoulders104")
	guard.finish(passed,failed)
