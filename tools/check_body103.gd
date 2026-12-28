extends Node3D
const Breath := preload("res://src/rendering/respiration103.gd")
const Crowd := preload("res://src/rendering/village_people.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Shape := preload("res://src/rendering/shoulders102.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/body103.gdshaderinc"
void fragment(){
	float a=UV.x*6.283185307;
	vec3 p=vec3(.195*sin(a),.58*UV.y,-.145*cos(a));
	vec3 n=vec3(sin(a),0.,-cos(a));
	vec3 neutral=p;
	vec2 air=vec2(1.09,.77);
	vec3 above=p+vec3(0.,.0002,0.);
	vec3 below=p-vec3(0.,.0002,0.);
	vec3 tmp=n;
	chest103(above,tmp,air);
	tmp=n;
	chest103(below,tmp,air);
	chest103(p,n,air);
	bool ok=abs(length(n)-1.)<.0001 && abs(dot(n,normalize(above-below)))<.001;
	ok=ok && distance(p,neutral)<.013 && above.y>below.y;
	if(neutral.y<=.096 || neutral.y>=.531) ok=ok && distance(p,neutral)<.000001;
	vec3 chest=vec3(0.,.354,-.14);
	vec3 lower=vec3(0.,.201,-.14);
	chest103(chest,tmp,vec2(1.,0.));
	chest103(lower,tmp,vec2(0.,1.));
	ok=ok && chest.z<-.147 && lower.z<-.146 && chest.y>.357;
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


func _pattern() -> void:
	# Exercise the real low-detail coat without constructing a portrait.
	var cut := Crowd.Pattern.new()
	cut.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	cut._bind(0)
	cut.coat = Color(.22,.2,.17,.85)
	cut.scarf = Color(.18,.13,.09,.74)
	cut._jacket()
	cut._bind(3)
	Crowd.Body.arm(cut,-1.,cut.coat,false,false,true)
	var arrays := cut.surface.commit().surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var panels := 0
	var caps := 0
	var isolated := true
	# Lift the upper arm and turn it around its long axis, as when
	# bringing a book to the chest. Sample the outside of the sleeve.
	var xyz: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var raise := Basis(Vector3.FORWARD,1.14)*Basis(Vector3.DOWN,.82)
	var outer := 0
	var least := 1.
	for i in uv.size():
		if uv[i].x!=.0:
			continue
		if uv[i].y>2.:
			panels+=1
			isolated = isolated and bones[4*i]==0
		elif uv[i].y< -2.:
			caps+=1
			isolated = isolated and bones[4*i]==3
			var offset: Vector3 = xyz[i]-Crowd.Body.REST[3]
			if offset.x<-.024 and offset.y>-.064:
				var skin := (raise*offset).lerp(offset,weights[4*i+1])
				least = minf(least,skin.length()/offset.length())
				outer += 1
	check(outer>=10 and least>.90,"raised and twisted outer sleeve retains radius, minimum %.3f across %d samples"%[least,outer])
	check(panels>50 and caps>30 and isolated,"rib and sleeve charts separated on real coat")
	var front := Vector3(.105,.337,-.143)
	var belt := Vector3(.091,.083,-.143)
	check(Shape.torso(front,1.,false).z<front.z-.006 and Shape.torso(belt,1.,false)==belt,
			"chest planes stay above the belt")


func _rig() -> void:
	var figure := Road.Prisoner.new()
	figure.add_child(figure.piece)
	figure.fabric.shader = Shader.new()
	figure.fabric.shader.code = "shader_type spatial; uniform vec3 ribs103; void vertex(){ VERTEX+=ribs103; }"
	for name103 in Crowd.BONE_NAMES:
		figure.add_bone(name103)
	figure.add_bone("PalmL")
	figure.add_bone("PalmR")
	figure.spine = Basis.from_euler(Vector3(-.2,.7,-.12))
	var palm := figure.spine*Vector3(.06,.3,-.316)
	var accurate := true
	var peak := .0
	var delay := .0
	for tick in 240:
		var t := tick/60.
		figure.breathe103(t,1.91,.37,.45,true,false)
		var air := figure.breath103
		peak = maxf(peak,air.x)
		delay = maxf(delay,air.y-air.x)
		figure._arm(0,palm)
		var wrist := figure.get_bone_pose(4)*(Vector3.DOWN*.327)
		accurate = accurate and wrist.distance_to(palm)<.00001
		accurate = accurate and figure.get_bone_pose_position(13).distance_to(palm)<.00001
	check(accurate and peak>.6 and delay>.05,"delayed abdomen and planted hand across 240 poses")
	var silent := figure.breathe103(.89,1.91,.37,.45,true,true)
	check(figure.breath103==Vector2.ZERO and silent==.0,"quiet mode returns to the resting cut")
	figure.free()
	var patrol := Stride.new()
	patrol._coat = MeshInstance3D.new()
	var valid := true
	for i in 300:
		patrol.breathe(1./60.,false,.52)
		var a := Breath.cycle(patrol._breath/1.57,.0,.52,.0,false,GameState.flag("reduce_motion"))
		var lift := .0 if GameState.flag("reduce_motion") else clampf(2.98*a.x-1.,-1.,1.)
		valid = valid and is_equal_approx(lift,patrol.rise103)
	check(valid,"moving patrol shares the rib clock")
	patrol._coat.free()


func _probe() -> void:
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
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.r>.01: bad+=1
	check(image.get_size()==view.size and bad==0,"GPU rib, abdomen, normals and anchors, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Body103")
	_pattern()
	_rig()
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Body103")
	guard.finish(passed,failed)
