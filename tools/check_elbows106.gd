extends Node3D
const Elbow := preload("res://src/rendering/elbow106.gd")
const Bend := preload("res://src/rendering/joints85.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/arms105.gdshaderinc"
#include "res://src/rendering/shaders/forearm91.gdshaderinc"

vec3 pose106(vec3 p,float side,inout vec3 n){
	elbow106(p,n,vec3(.0),normalize(vec3(.0,-1.,1.)),normalize(vec3(.0,1.,1.)),.5,.062,-.85,side);
	return p;
}

void fragment(){
	float side=UV.y<.5?-1.:1.;
	float a=UV.x*6.283185307;
	vec3 n=vec3(cos(a),sin(a),.0);
	vec3 along=vec3(.0,.0,.0001);
	vec3 across=.0001*vec3(-n.y,n.x,.0);
	vec3 p=.062*vec3(n.xy,(fract(UV.y*2.)-.5)*3.2);
	vec3 temp=n;
	vec3 q=pose106(p,side,n);
	vec3 hi=pose106(p+along,side,temp);
	vec3 lo=pose106(p-along,side,temp);
	vec3 right=pose106(p+across,side,temp);
	vec3 left=pose106(p-across,side,temp);
	vec3 actual=normalize(cross(right-left,hi-lo));
	bool ok=dot(n,actual)>.9997 && abs(length(n)-1.)<.0002 && length(q-p)<.012;
	vec3 bone=pose106(vec3(.0,-.062,.009),side,temp);
	vec3 pit=pose106(vec3(.0,.062,.0),side,temp);
	// With the probe's proximal direction the hinge axis points to -X.
	vec3 outer=pose106(vec3(-side*.062,.0,-.004),side,temp);
	vec3 inner=pose106(vec3(side*.062,.0,-.009),side,temp);
	ok=ok && bone.y<-.067 && pit.y<.060 && abs(inner.x)>abs(outer.x)+.001;
	// Follow one bank of a superficial vessel while changing load.
	float t=62.+UV.y*62.;
	float bank=1.5+UV.x*.66;
	vec3 mm=vec3(bank-8.-4.*sin(.035*t)-1.2*sin(.088*t+.67),t,33.);
	vec3 relaxed=vec3(.0,.0,1.);
	vec3 active106=relaxed;
	vec3 low106=vec3(1.);
	vec3 high106=low106;
	float dry106=.6;
	float wet106=.6;
	vessels106(mm,mm*.001,relaxed,low106,dry106,vec3(.0));
	vessels106(mm,mm*.001,active106,high106,wet106,vec3(.5,1.,.0));
	ok=ok && high106.r<low106.r && wet106<dry106 && active106.x>relaxed.x;
	ok=ok && abs(length(active106)-1.)<.0002;
	COLOR=vec4(0.,ok?1.:0.,0.,1.);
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


func _profiles() -> void:
	for side: float in [-1.,1.]:
		var tip := Elbow.relief(.55,.0,-1.,.6,.0,side,true)
		var pit := Elbow.relief(.5,.0,1.,.6,.0,side,true)
		var medial := Elbow.relief(.45,-side,.0,.6,.0,side,false)
		var lateral := Elbow.relief(.45,side,.0,.6,.0,side,false)
		check(tip>.145 and pit<-.067 and medial>lateral and lateral>.03,"landmarks, side %s"%side)
		var relaxed := Elbow.relief(.66,-.68*side,.733,.6,.0,side,false)
		var tight := Elbow.relief(.66,-.68*side,.733,.6,1.,side,false)
		check(tight>relaxed+.02,"flexor recruitment, side %s"%side)
		var valid := true
		for i in 64:
			var x := sin(TAU*i/64.)
			var y := cos(TAU*i/64.)
			for j in 17:
				var u := j/16.
				valid = valid and Elbow.relief(u,x,y,.0,.9,side,true)==.0
				var delta := Elbow.relief(u,x,y,.88,.92,side,true)
				valid = valid and absf(delta)<.235 and (j>0 and j<16 or delta==.0)
		check(valid,"pinned rims, bounded motion and straight-arm limit, side %s"%side)


func _staged() -> void:
	var father := Father.new()
	add_child(father)
	father.build(2)
	for index in 2:
		var rig := father._upper[index].get_node(^"Flexure85") as Bend
		var arr := rig.joined.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		var chart := uv.size()==uv2.size() and uv2[0].x<-.05 and uv2[-1].x>270.
		var jump := .0
		var smallest := INF
		for i in uv.size():
			chart = chart and uv2[i].y<-.5 and uv[i].length()>.5
			smallest = minf(smallest,uv[i].length())
			# The original forearm has up to .086 mm of axial relief.
			if i>0: jump = maxf(jump,uv2[i-1].x-uv2[i].x)
		check(chart and jump<.18,"skin chart arm %d, rows %s to %s, radius %.3f, backstep %.4f"%
				[index,uv2[0],uv2[-1],smallest,jump])
		father.sample(.7,.1,.4,.7,.2,false)
		var before := rig.sleeve._updated.duplicate()
		var light := rig.sleeve._lighting.duplicate()
		var valid := rig.sleeve._arm.x!=.0 and rig.sleeve._arm.y>.0
		var hand := father._rod87.mesh if index==0 else father._point87.mesh
		var matched := true
		for i in 21:
			father.sample(i*.1,.2,.6,i/20.,.2,false)
			var origin: Vector3 = rig.joined.get_instance_shader_parameter(&"wrist_base106")
			var anchor: Vector3 = hand.get_instance_shader_parameter(&"wrist_base106")
			var shaft: Vector3 = rig.joined.get_instance_shader_parameter(&"wrist_axis106")
			var direction: Vector3 = hand.get_instance_shader_parameter(&"wrist_axis106")
			matched = matched and rig.joined.to_global(origin).distance_to(hand.to_global(anchor))<.00002
			matched = matched and (rig.joined.global_basis*shaft).normalized().dot(
					(hand.global_basis*direction).normalized())>.9999
			for j in rig.sleeve.SECTORS:
				for k: int in [j,j+rig.sleeve.LAST]:
					valid = valid and rig.sleeve.points[k].is_equal_approx(rig.sleeve._posed[k])
			for p in rig.sleeve._updated:
				valid = valid and p.is_finite()
		check(matched,"same wrist centre and shading axis on both meshes, arm %d"%index)
		check(valid and before!=rig.sleeve._updated,"moving joint and two fixed rims, arm %d"%index)
		father.sample(.7,.1,.4,.7,.2,false)
		check(before==rig.sleeve._updated and light==rig.sleeve._lighting,
				"positions and normals agree after seek, arm %d"%index)
	father.free()


func _gpu() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(128,128)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size = Vector2(view.size)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = PROBE
	patch.material = material
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.r>.01: bad+=1
	check(image.get_size()==view.size and bad==0,"GPU landmarks, normal derivatives and veins, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Elbows106")
	_profiles()
	_staged()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Elbows106")
	guard.finish(passed,failed)
