extends Node3D

const Family := preload("res://src/rendering/village_people.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Wall := preload("res://src/rendering/garrison_leaf.gd")
const Palm := preload("res://src/rendering/palm87.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/finger_contact107.gdshaderinc"
void fragment(){
	float s=UV.x>.5?1.:-1.;
	float a=UV.x*6.2831853;
	vec3 crust=vec3(.058,.034,.087);
	vec3 p=crust*normalize(vec3(cos(a),sin(a),UV.y-.5))*.90;
	float push=shell107(p,mat4(1.),true,s);
	vec3 r=abs(p/crust);
	bool ok=push>.0 && abs(dot(r*r,r)-1.015076)<.001;
	vec3 page=vec3(UV*vec2(.141,.188)*s,-.001);
	push=shell107(page,mat4(1.),false,s);
	ok=ok && push>.0 && abs(page.z-.00213)<.00001;
	vec3 away=vec3(.17*s,.035*s,-.001);
	push=shell107(away,mat4(1.),false,s);
	ok=ok && push==.0 && away.z<.0;
	vec3 cuff=vec3(.042*s,.19,.0);
	push=seam107(cuff,vec3(.0),vec3(.0,.31,.0),1.);
	ok=ok && push>.0 && abs(cuff.x)>.047;
	vec3 corner=vec3(.045*s,.831*.31-.001,.0);
	push=seam107(corner,vec3(.0),vec3(.0,.31,.0),1.);
	ok=ok && push>.0 && (abs(corner.x)>.04799 || corner.y>.831*.31+.00199);
	vec3 coat=vec3(.171*s,.28,.004);
	push=coat107(coat,mat3(1.),vec3(.0),vec3(1.),1.);
	ok=ok && push>.0 && abs(coat.x)>.176 && abs(coat.x)<.1881;
	vec3 margin=vec3(.0);
	vec4 tip=vec4(s,.0,2.72,1.);
	push=fingertip107(margin,vec3(s,.0,.0),tip,1.,.49,1.);
	ok=ok && push>.48 && margin.x*s>.0 && margin.x*s<.00082;
	vec3 fixedPad=vec3(.0);
	push=fingertip107(fixedPad,vec3(s,.0,.0),tip,1.,1.,1.);
	ok=ok && push>.99 && length(fixedPad)<.000001;
	COLOR=vec4(abs(p.x)*10.,ok?1.:.0,abs(margin.x)*1500.,1.);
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


func _profile() -> void:
	var radius := Vector4(1.,.0,.0,.0)
	var first := Palm.section107(radius,.952,1.,0.,1.,false)
	var second := Palm.section107(radius,1.947,1.,0.,1.,false)
	var thumb := Palm.section107(radius,.952,1.,0.,1.,true)
	var tip := Palm.section107(radius,2.7,.0,-1.,.0,false)
	var plate := Vector4(.0,.709,1.,.0)
	check(first.x>second.x and second.x>1.04 and thumb.x<second.x,"different hinge profiles and opposable thumb")
	check(tip.y<-.066 and Palm.section107(plate,2.7,.0,1.,.0,false)==plate,"raised pulp keeps dorsal plate rigid")
	var socket := Vector3(.026,.025-.064*.026/.131,-.011)
	check(Palm.gap(socket,Palm.Form.CUP,1.,false)<.0 and Palm.gap(socket,Palm.Form.CUP,-1.,false)>.0,
		"handle leans into the front of the grip on the correct side")


func _pail(p: Vector3, side: float) -> bool:
	var h := .057+p.y
	var radial := Vector2(.126+p.z,p.x).length()
	if h>=.0 and h<=.119 and radial<.093+.015*h/.119: return false
	if Vector2(radial-.107,h-.123).length()<.005: return false
	var local := Vector3(.126+p.z,h,-side*p.x)
	var prev := Vector3(.113,.082,.0)
	for k in range(1,8):
		var angle := PI*k/14.
		var end := Vector3(.113*cos(angle),.082-.064*sin(angle),-.131*sin(angle))
		if local.distance_to(Geometry3D.get_closest_point_to_segment(local,prev,end))<.005: return false
		prev=end
	return true


func _mesh(mesh: ArrayMesh, form: int, tier: int, child := false) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ink: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var pressure: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var chart: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	var hands := [Palm.frame(form,-1.).affine_inverse(),Palm.frame(form,1.).affine_inverse()]
	var nearest := 1.
	var digits := 0
	var contact := 0
	var valid := true
	for i in at.size():
		if absf(ink[i].a-.665)>.004 or chart.decode_half(i*8+6)<.5: continue
		var code := pressure[i]
		valid=valid and absf(code.x)>.02 and absf(code.x)<.5 and code.y>=.0 and code.y<=1.
		if roundi(absf(code.x)*32.)-1!=form: continue
		var side := signf(code.x)
		var p: Vector3 = hands[int(side>.0)]*at[i]
		nearest=minf(nearest,Palm.gap(p,form,side,child))
		if form==Palm.Form.CUP: valid=valid and _pail(p,side)
		digits+=1
		if code.y>.01: contact+=1
		if ink[i].a>.665: valid=valid and code.y==.0
	check(valid and nearest>-.00001 and digits>300 and contact>0,
		"%s LOD %d child %s, %d of %d loaded, gap %.3f mm"%[Palm.Form.keys()[form],tier,child,contact,digits,nearest*1000.])


func _prop(actor, hand: int, support: Node3D) -> bool:
	var frame: Transform3D = actor.fabric.get_shader_parameter(&"object_l107" if hand==0 else &"object_r107")
	if not support.is_visible_in_tree(): return frame.basis.x.is_zero_approx()
	var world: Transform3D = actor.global_transform*frame
	return world.is_equal_approx(support.global_transform)


func _motion() -> void:
	var yard := Road.new()
	yard.attach(self)
	var fit := true
	for t: float in [1.23,3.35,3.54,3.82,4.23,3.54,-.22]:
		yard.pose(t,t)
		fit=fit and _prop(yard._people[0],0,yard._piece)
		for j in 2: fit=fit and _prop(yard._people[1],j,yard._piece)
	check(fit,"three hands follow the same bread at different scales including replay and hiding")
	yard.free()
	var wall := Wall.new()
	wall.attach(self)
	fit=true
	for t: float in [1.5,2.2,2.53,3.33,3.74,2.1]:
		wall.pose(t,t)
		fit=fit and _prop(wall._older,1,wall._folds[1]) and _prop(wall._older,0,wall._folds[2])
	check(fit,"paper follows the two hinge frames through fold, tuck, hiding and replay")
	wall.free()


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
	var varied := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.b<.1: bad+=1
			if pixel.r>.2: varied+=1
	check(image.get_size()==view.size and bad==0 and varied>1000 and varied<12000,
		"GPU prop, sleeve, coat and fingertip constraints, %d rejected, %d varied"%[bad,varied])
	view.free()


func _run() -> void:
	guard.begin("Street107")
	_profile()
	for tier in 2:
		_mesh(Actor.Tailor.new().sew("teacher",1,tier),Palm.Form.COVER,tier)
		_mesh(Road.Tailor.new().cut(0,tier,true),Palm.Form.BREAD,tier)
		_mesh(Road.Tailor.new().cut(1,tier,true),Palm.Form.BREAD,tier,true)
		_mesh(Road.Tailor.new().cut(4,tier,true),Palm.Form.CUP,tier)
		_mesh(Wall.Seamstress.new().cut(3,tier),Palm.Form.PAPER,tier)
		_mesh(Family.Pattern.new().make(Family.Role.BUNDLE,tier),Palm.Form.BUNDLE,tier)
	_motion()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Street107")
	guard.finish(passed,failed)
