extends Node3D
## Feed the skinned finger vertices of the real grasp to the same contact
## include as the spatial shader. No threshold on an image of a staged hand.
const Reach := preload("res://src/player/reach_gesture.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/player/contact107.gdshaderinc"
uniform sampler2D posed107 : filter_nearest, repeat_disable;
uniform sampler2D normal107 : filter_nearest, repeat_disable;
uniform mat4 field107;
uniform vec4 shape107;
void fragment(){
	vec4 src107=texture(posed107,UV);
	vec4 base107=texture(normal107,UV);
	int digit107=int(round(src107.w))-1;
	vec3 pageSize107=vec3(75.,-2.17,52.);
	bool ok=page107(vec3(.0),pageSize107,4).y>.9;
	ok=ok && page107(vec3(.0),pageSize107,0).y<-.9;
	ok=ok && page107(vec3(78.,.0,.0),pageSize107,0).w>2.9;
	ok=ok && wool107(vec3(.0,22.,11.),mat4(1.),vec3(.0),.0).w<.0;
	ok=ok && wool107(vec3(.0,22.,11.),mat4(1.),vec3(.0,.0,1.),.0).w>.0;
	ok=ok && prop107(vec3(40.,.0,.0),vec3(-38.,28.5,28.5),0,.0).w>1.99;
	vec3 response107=vec3(.0);
	float blocked107=.0;
	if(digit107>=0){
		vec3 n107=base107.xyz;
		vec4 hit107=wrist_hit107(src107.xyz,digit107,field107,shape107.xyz,bread107);
		vec3 delta107=cushion107(hit107,base107.xyz,shape107.w,
				1.-.94*smoothstep(.04,.66,base107.w),max(-base107.w,.0),response107,n107);
		vec4 after107=wrist_hit107(src107.xyz+delta107,digit107,field107,shape107.xyz,bread107);
		ok=ok && after107.w>=-.001 && abs(length(n107)-1.)<.003;
		blocked107=hit107.w<.0?1.:.0;
	}
	COLOR=vec4(blocked107,ok?1.:.0,response107.y,1.);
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


func _gpu(h: HandRig, label: String) -> void:
	var a := h.skin.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var zones: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var skin: Array[Transform3D] = []
	for i in 16:
		skin.append(h.wrist.get_bone_global_pose(i)*h.skin.skin.get_bind_pose(i))
	var view := SubViewport.new()
	view.size=Vector2i(256,ceili(pos.size()/256.))
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var points := Image.create(view.size.x,view.size.y,false,Image.FORMAT_RGBAF)
	var vectors := Image.create(view.size.x,view.size.y,false,Image.FORMAT_RGBAF)
	for i in pos.size():
		if zones[i].y<.5: continue
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for j in 2:
			var k := 4*i+j
			p+=(skin[bones[k]]*pos[i])*weights[k]
			n+=(skin[bones[k]].basis*normals[i])*weights[k]
		p*=1000.
		n=n.normalized()
		points.set_pixel(i%256,i>>8,Color(p.x,p.y,p.z,zones[i].y))
		vectors.set_pixel(i%256,i>>8,Color(n.x,n.y,n.z,zones[i].x))
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	mat.set_shader_parameter(&"posed107",ImageTexture.create_from_image(points))
	mat.set_shader_parameter(&"normal107",ImageTexture.create_from_image(vectors))
	mat.set_shader_parameter(&"field107",h._space)
	mat.set_shader_parameter(&"shape107",h._shape)
	mat.set_shader_parameter(&"crust107",h._bread107)
	mat.set_shader_parameter(&"bread107",h._bread_size107)
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	var blocked := 0
	var loaded := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99: bad+=1
			if pixel.r>.5: blocked+=1
			if pixel.b>.2: loaded+=1
	check(image.get_size()==view.size and bad==0,"GPU %s contact, page sides, cuff and unit normals, rejected %d"%[label,bad])
	check(loaded>20 and blocked>0,"GPU %s loaded %d, projected %d"%[label,loaded,blocked])
	view.free()


func _run() -> void:
	guard.begin("Player107")
	var arm := Reach.new()
	add_child(arm)
	arm.set_process(false)
	var h := HandRig.new()
	h.mount(arm)
	arm._right=h
	arm._build_left()
	h.aim_sleeve(Vector3(.03,0.,.4))
	for key: String in ["bread","bandage"]:
		var item := arm._prop(key)
		check(item!=null,key+" mesh")
		if not item: continue
		item.scale=Vector3.ONE*(.114 if key=="bread" else .076)
		h.pose(Vector4(.63,.68,.74,.77),.74,.64)
		arm._cup_item(item,1.)
		h._sample_pads()
		check((h._space*(item.position*1000.)).length()<.001,key+" centre in the posed wrist")
		if key=="bread":
			h.tint_skin(Color(.68,.53,.42))
			var planes: PackedVector4Array = h.skin.material_override.get_shader_parameter(&"crust107")
			var ok := planes.size()==82
			for c in planes:
				ok=ok and Vector3(c.x,c.y,c.z).is_normalized() and c.w>.1 and c.w<.8
			check(ok and absf(h._bread_size107-114.)<.001,"convex bread support survives skin replacement")
		else:
			check(h._bread_size107==.0 and absf(h._shape.x+38.)<.001 and absf(h._shape.y-28.5)<.001,
					"finite gauze roll replaces bread")
		if DisplayServer.get_name()!="headless": await _gpu(h,key)
	h.touch_surface(Vector3.ZERO,Vector3.BACK,1.,true,Vector2(.075,.0525),Basis.IDENTITY,.00217)
	check(h._shape.is_equal_approx(Vector4(75.,-2.17,52.5,1.)) and (h._space*Vector3.BACK).is_equal_approx(Vector3.UP),
			"folded letter uses two faces and four edges")
	for fit: float in [.78,1.]:
		var worst := INF
		for i in range(10,96):
			arm._wrap(i*.01,fit)
			h._sample_pads()
			for c in h._pads:
				var p := h._other107*Vector3(c.x,c.y,c.z)
				var r := 31.+6.*smoothstep(42.,68.,p.z)+11.*smoothstep(80.,160.,p.z)
				var u := (p.z-13.)/(.08+.92*h._layers107.y)
				if h._layers107.y>.0 and u>.0 and u<45.:
					r=35.+6.*smoothstep(24.,45.,u)
				var gap := maxf(9.-p.z,Vector2(p.x,p.y).length()-r)-c.w
				worst=minf(worst,gap)
		check(worst> -3.,"winding at %.2f, minimum pad clearance %.2f mm"%[fit,worst])
	arm._wrap(.84,1.)
	check(h._layers107.x>.8 and h._layers107.y==1. and h._shape.w>.99 and h._other107.basis.determinant()<.0,
			"mirror, wool and tuck coexist")
	h.pose(Vector4.ZERO,.0,.0)
	check(h._shape.w==.0 and h._layers107==Vector2.ZERO and h._bread_size107==.0,"release clears both fields")
	arm.free()
	guard.end("Player107")
	guard.finish(passed,failed)
