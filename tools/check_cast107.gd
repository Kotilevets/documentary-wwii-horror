extends Node3D
const Hand := preload("res://src/rendering/cast_hand87.gd")
const Grip := preload("res://src/rendering/grip105.gd")
const Courier := preload("res://src/rendering/courier_actor.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/grip105.gdshaderinc"
void fragment(){
	float near107=mix(.0002,.006,UV.x);
	float release107=UV.y;
	vec3 p=vec3(.105-near107,.05,mix(-.045,.045,UV.y));
	vec3 n=vec3(-1.,.0,.0);
	if(contact_kind105==6){
		p=vec3(.1015-near107,.040,.0);
		n=normalize(vec3(-62.,47.,.0));
	}else if(contact_kind105==7){
		p=vec3(.0,.021,.096-near107);
		n=vec3(.0,.0,-1.);
	}else if(contact_kind105==8){
		p=vec3(.023,-.003,.0178-near107);
		n=vec3(.0,.0,-1.);
	}else if(contact_kind105==9){
		p=vec3(.0,.0304-near107,.028);
		n=vec3(.0,-1.,.0);
	}else if(contact_kind105==0){
		p=vec3(.037-near107,.0,.0);
	}
	float load107=limit105(p,n,vec2(.0,-1.),vec2(2.74,2.),release107);
	float gap=contact_kind105==0?p.x-.037:article107(p).w;
	bool ok=gap>.00002 && gap<.00028 && abs(length(n)-1.)<.0005;
	if(contact_kind105==6){
		// Independent interpolation between successive mesh rings.
		float h=UV.x*.081;
		float r=h<.009?mix(.067,.078,h/.009):h<.071?mix(.078,.125,(h-.009)/.062):
				h<.078?mix(.125,.128,(h-.071)/.007):mix(.128,.122,(h-.078)/.003);
		vec3 section=vec3(r,h,.0);
		ok=ok && abs(article107(section).w)<.000002;
		section.x-=.007*UV.y;
		limit105(section,n,vec2(.0,-1.),vec2(2.81,2.),.0);
		ok=ok && article107(section).w>.00002;
	}
	if(contact_kind105!=0)ok=ok && abs(load107-(1.-release107))<.002;
	vec3 fixed107=vec3(.02,.0,.0);
	vec3 test107=fixed107;
	limit105(test107,n,vec2(.0,1.),vec2(.03,-1.),.0);
	ok=ok && distance(fixed107,test107)<.000001;
	COLOR=vec4(.0,ok?1.:.0,.0,1.);
}
"""

const MESH_PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/grip105.gdshaderinc"
uniform sampler2D samples107: filter_nearest, repeat_disable;
void fragment(){
	vec4 point=texture(samples107,UV);
	vec3 p=point.xyz;
	vec3 n=vec3(.0,-1.,.0);
	float initial=article107(p).w;
	limit105(p,n,vec2(.0,-1.),vec2(point.a,2.),.0);
	float residual=article107(p).w;
	float enabled107=point.a>.3?1.:.0;
	COLOR=vec4(clamp(-initial*50.,.0,1.)*enabled107,clamp(-residual*50.,.0,1.)*enabled107,enabled107,1.);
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


func _curve(mode: String, fine: bool) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var hand := Hand.new()
	hand.call(mode)
	hand.place(holder,Color(.42,.305,.247),fine)
	var curves: PackedVector4Array = hand.mesh.material_override.get_shader_parameter(&"bends107")
	var good := curves.size()==5
	var peak := .0
	for bend in curves:
		good = good and bend.is_finite() and bend==bend.clamp(Vector4.ZERO,Vector4.ONE)
		peak = maxf(peak,maxf(bend.x,bend.y))
	check(good and peak>.01,"independent closed and relaxed bends "+mode)
	var data := hand.mesh.mesh.surface_get_arrays(0)
	var chart: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var joints: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var compressed: PackedByteArray = data[Mesh.ARRAY_CUSTOM0]
	var nail := .0
	var pad := .0
	for i in joints.size():
		if joints[i].y<.5 or joints[i].x<2.46 or joints[i].x>3.1: continue
		var b := i*8
		var value := Vector3(compressed.decode_half(b),compressed.decode_half(b+2),compressed.decode_half(b+4)).length()
		if chart[i].y>.85: nail=maxf(nail,value)
		if chart[i].y<.0: pad=maxf(pad,value)
	check(nail<.001 and pad>.08 and pad<2.72,"rigid plate and compliant pulp, %s %.3f mm"%[mode,pad])
	holder.free()


func _carried() -> void:
	var actor := Courier.new()
	add_child(actor)
	actor.build(1)
	var ok := true
	var frames := true
	var start := Transform3D.IDENTITY
	for t: float in [.21,.59,.78,.87,1.,.21]:
		actor.sample(3.,1.,t,.0,.35,false)
		for hand in actor._fingers87:
			var mat := hand.mesh.material_override as ShaderMaterial
			var parcel: Transform3D = mat.get_shader_parameter(&"driver107")
			var arm: Vector4 = mat.get_shader_parameter(&"hem107")
			var cuff: Vector4 = mat.get_shader_parameter(&"cuff107")
			frames = frames and parcel.is_equal_approx(actor.parcel().affine_inverse()*hand.mesh.global_transform)
			ok = ok and arm.w>cuff.w and cuff.w>.03 and arm.is_finite() and cuff.is_finite()
			if hand==actor._fingers87[0] and t==.21:
				if start==Transform3D.IDENTITY: start=parcel
				else: frames=frames and parcel.is_equal_approx(start)
	check(ok,"both moving sleeves, positive cuff and elbow radii")
	check(frames,"both cloth contacts follow the parcel through release and rewind")
	actor.free()


func _edge() -> void:
	var solver := Grip.new()
	solver._page = true
	solver._gap = INF
	solver._sample(Vector3(.078,.0,.001),.006,2,true)
	check(solver._gap<.0,"pad overlaps sheet corner although the centre is outside")
	solver._gap = INF
	solver._sample(Vector3(.084,.0,.001),.006,2,true)
	check(solver._gap==INF,"free digit beyond the edge")


func _mesh_probe(view: SubViewport, mat: ShaderMaterial, kind: int) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var hand := Hand.new()
	match kind:
		5: hand.bundle(1.)
		6,7: hand.dishes(1.,kind==7)
		8: hand.handset()
		9: hand.breakfast(1.)
	hand.place(holder,Color(.42,.305,.247),true)
	hand._support105(mat)
	if kind==9:
		var gift := Transform3D(Basis(Vector3.UP,-.10),Vector3(.1,.001,-.05))
		var palm := Transform3D(Basis.from_euler(Vector3(.055,-.35,.07)),Vector3(.168,.083,-.211))
		hand.crust107(palm,gift,true)
		mat.set_shader_parameter(&"contact_kind105",kind)
		mat.set_shader_parameter(&"driver107",hand.mesh.material_override.get_shader_parameter(&"driver107"))
	var data := hand.mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var digits: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var samples := Image.create_empty(view.size.x,view.size.y,false,Image.FORMAT_RGBAF)
	for i in points.size():
		if digits[i].y<.5: continue
		var p := points[i]
		samples.set_pixel(i%view.size.x,floori(float(i)/view.size.x),Color(p.x,p.y,p.z,digits[i].x))
	mat.set_shader_parameter(&"samples107",ImageTexture.create_from_image(samples))
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := view.get_texture().get_image()
	var inside := .0
	var after := .0
	var count := 0
	for y in frame.get_height():
		for x in frame.get_width():
			var pixel := frame.get_pixel(x,y)
			if pixel.b<.99: continue
			count+=1
			inside+=pixel.r
			after+=pixel.g
	check(points.size()<=view.size.x*view.size.y and count>1000 and inside>.0 and is_zero_approx(after),
			"GPU mesh %d, vertices %d, projected overlap %.2f to %.2f mm"%[kind,count,inside*20.,after*20.])
	holder.free()


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,64)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	mat.set_shader_parameter(&"driver107",Transform3D.IDENTITY)
	patch.material=mat
	view.add_child(patch)
	for k: int in [5,6,7,8,9,0]:
		mat.set_shader_parameter(&"contact_kind105",k)
		if k==0:
			mat.set_shader_parameter(&"hem107",Vector4(0.,-.12,0.,.037))
			mat.set_shader_parameter(&"cuff107",Vector4(0.,.12,0.,.037))
			mat.set_shader_parameter(&"hip107",Vector4(.5,-.15,0.,.14))
			mat.set_shader_parameter(&"torso107",Vector4(.5,.15,0.,.14))
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x,y)
				if pixel.g<.99 or pixel.r>.01: bad+=1
		check(image.get_size()==view.size and bad==0,"GPU shape %d, clearance and load, rejected %d"%[k,bad])
	view.size=Vector2i(256,256)
	patch.size=Vector2(view.size)
	var mesh_test := ShaderMaterial.new()
	mesh_test.shader=Shader.new()
	mesh_test.shader.code=MESH_PROBE
	patch.material=mesh_test
	for k: int in [5,6,7,8,9]: await _mesh_probe(view,mesh_test,k)
	view.free()


func _run() -> void:
	guard.begin("Cast107")
	_curve("write",true)
	_curve("pole",false)
	_curve("page",false)
	_curve("map_grip",true)
	_carried()
	_edge()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Cast107")
	guard.finish(passed,failed)
