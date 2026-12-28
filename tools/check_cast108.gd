extends Node3D
const Hand := preload("res://src/rendering/cast_hand87.gd")
const Stroke := preload("res://src/rendering/cast_support108.gd")
const Courier := preload("res://src/rendering/courier_actor.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/cast_contact108.gdshaderinc"
#include "res://src/rendering/shaders/grip105.gdshaderinc"
uniform sampler2D samples108: filter_nearest, repeat_disable;
uniform sampler2D normals108: filter_nearest, repeat_disable;
uniform bool synthetic108=false;

float loss108(vec3 p,int id){
	float own=distance108(p,id).w;
	float rival=1.;
	for(int j=0;j<5;j++){
		if(j!=id)rival=min(rival,distance108(p,j).w);
	}
	return clamp((own-rival)*.5,.0,.02)*50.;
}

void fragment(){
	if(synthetic108){
		float along=(UV.y-.5)*.064;
		vec3 left=vec3(.010,along,.0);
		vec3 right=vec3(.008,along,.0);
		vec3 n=vec3(1.,.0,.0);
		vec3 m=-n;
		float a=separate108(left,n,vec2(1.7,1.));
		float b=separate108(right,m,vec2(1.7,2.));
		vec3 outside=vec3(-.010,along,.0);
		vec3 f=vec3(-1.,.0,.0);
		float shade=separate108(outside,f,vec2(1.7,1.));
		float gap=right.x-left.x;
		bool ok=gap>.00031 && gap<.00037 && abs(left.x+right.x-.018)<.00001;
		ok=ok && a>.69 && abs(a-b)<.001 && shade<.01;
		ok=ok && abs(length(n)-1.)<.0001 && outside.x<-.00999;
		COLOR=vec4(.0,ok?1.:.0,.0,1.);
	}else{
		vec4 src=texture(samples108,UV);
		vec4 attr=texture(normals108,UV);
		if(attr.w<.5){
			COLOR=vec4(.0,.0,.0,1.);
		}else{
			vec3 p=src.xyz;
			vec3 normal=attr.xyz;
			int id=clamp(int(round(attr.w))-1,0,4);
			float old=loss108(p,id);
			float shadow=separate108(p,normal,vec2(src.w,attr.w));
			float residual=loss108(p,id);
			COLOR=vec4(old,residual,shadow,1.);
		}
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


func _stroke() -> void:
	var ok := true
	for direction: float in [-1.,1.]:
		for t: float in [.0,.0001,.9999,1.]:
			ok=ok and absf(Stroke.trail(t,.0,direction))<.000001
	check(ok,"no displacement or drift at stroke boundaries")
	check(Stroke.trail(.5)<-.03 and absf(Stroke.trail(.5,1.))<.02 and Stroke.trail(.5,.0,-1.)>.03,
			"wrist trails the stroke, supported grip moves less")
	var actor := Courier.new()
	add_child(actor)
	actor.build(1)
	var refs: Array[Transform3D]=[]
	var lock := true
	for u: float in [.52,.82,.91,1.,.52]:
		actor.sample(3.,1.,u,.0,.35,false)
		for i in 2:
			var hand: Transform3D=actor._hands[i].transform
			if u<.72:
				var anchor: Vector3=actor._load*Vector3(.117*(2*i-1),.093,-.088)
				lock=lock and hand.origin.distance_to(anchor)<.00001
				if refs.size()<2: refs.append(hand)
				else: lock=lock and hand.is_equal_approx(refs[i])
	check(lock,"both loaded grips stay on the parcel after a seek")
	actor.free()


func _probe(view: SubViewport, mat: ShaderMaterial, hand: Hand, mode: String, release: float) -> void:
	hand.spread(release,.76*release)
	var mesh := hand.mesh.mesh as ArrayMesh
	var rest := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array=rest[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array=rest[Mesh.ARRAY_NORMAL]
	var phase: PackedVector2Array=rest[Mesh.ARRAY_TEX_UV2]
	var contact: PackedByteArray=rest[Mesh.ARRAY_CUSTOM0]
	var shapes := mesh.surface_get_blend_shape_arrays(0)
	var samples := Image.create_empty(view.size.x,view.size.y,false,Image.FORMAT_RGBAF)
	var normals := Image.create_empty(view.size.x,view.size.y,false,Image.FORMAT_RGBAF)
	var count := 0
	for i in pos.size():
		if phase[i].y<.5 or phase[i].x<.34: continue
		var id := roundi(phase[i].y)-1
		var t := phase[i].x
		var u := hand.openings93[id]
		var lag := 4.*u*(1.-u)*smoothstep(.03,1.,t)*(.046-.095*smoothstep(1.23,2.88,t))
		var delta: Vector3=shapes[int(id==4)][Mesh.ARRAY_VERTEX][i]
		var press := Vector3(contact.decode_half(i*8),contact.decode_half(i*8+2),contact.decode_half(i*8+4))
		var p := pos[i]+(u+lag)*delta+.001*press*(hand.loads93[id]-(1.-u))
		var n := norms[i]
		var y := floori(float(i)/view.size.x)
		samples.set_pixel(i%view.size.x,y,Color(p.x,p.y,p.z,t))
		normals.set_pixel(i%view.size.x,y,Color(n.x,n.y,n.z,phase[i].y))
		count+=1
	mat.set_shader_parameter(&"rays108",hand.contact108.posed)
	mat.set_shader_parameter(&"samples108",ImageTexture.create_from_image(samples))
	mat.set_shader_parameter(&"normals108",ImageTexture.create_from_image(normals))
	for j in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := view.get_texture().get_image()
	var before := .0
	var after := .0
	var shaded := 0
	for y in frame.get_height():
		for x in frame.get_width():
			var pixel := frame.get_pixel(x,y)
			before+=pixel.r
			after+=pixel.g
			shaded+=int(pixel.b>.08)
	check(count>2000 and before>.0 and after<.12*before and shaded>40,
			"%s u=%.2f, %d vertices, %.2f to %.2f mm bisector crossings, %d shaded"%[mode,release,count,before*20.,after*20.,shaded])


func _run() -> void:
	guard.begin("Cast108")
	_stroke()
	var gpu := DisplayServer.get_name()!="headless"
	var view := SubViewport.new()
	view.size=Vector2i(128,96)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	if gpu:
		mat.shader=Shader.new()
		mat.shader.code=PROBE
		patch.material=mat
		view.add_child(patch)
		var centres := PackedVector4Array()
		for i in 5:
			for j in 9:
				centres.append(Vector4(.018*i if i<2 else .06*i,.01*(j-4),.0,.01))
		mat.set_shader_parameter(&"rays108",centres)
		mat.set_shader_parameter(&"synthetic108",true)
		for j in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x,y).g<.99: bad+=1
		check(image.get_size()==view.size and bad==0,"opposed digits, facing occlusion and free silhouette, rejected %d"%bad)
		mat.set_shader_parameter(&"synthetic108",false)
	else: patch.free()
	for mode in ["open","write","pole","point","page","map_grip","handset","bundle","breakfast","dishes","linen"]:
		var holder := Node3D.new()
		add_child(holder)
		var hand := Hand.new()
		match mode:
			"open","bundle","breakfast": hand.call(mode,1.)
			"linen","dishes": hand.dishes(-1.,mode=="linen")
			_: hand.call(mode)
		hand.place(holder,Color(.42,.305,.247),mode not in ["handset","point","linen"])
		var support := hand.contact108
		var ok := support._pairs.size()>12
		var axes := support.posed.duplicate()
		hand.spread(.7,.19)
		for i in 5:
			ok=ok and axes[9*i]==support.posed[i*9] and axes[9*i+8]!=support.posed[i*9+8]
		hand.spread(.0)
		check(ok and support.posed==axes,"%s shared normals (%d), fixed roots, independent tips on seek"%[mode,support._pairs.size()])
		if gpu:
			await _probe(view,mat,hand,mode,.0)
			if mode in ["open","point","page","bundle"]: await _probe(view,mat,hand,mode,.56)
		holder.free()
	view.free()
	guard.end("Cast108")
	guard.finish(passed,failed)
