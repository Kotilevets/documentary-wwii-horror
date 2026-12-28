extends Node3D
## Read production mesh indices, skin the five chains and run the actual
## separator on the GPU. The wrist opening is the only permitted boundary.
const Reach := preload("res://src/player/reach_gesture.gd")
const FIELD := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/player/pads88.gdshaderinc"
uniform sampler2D samples108: filter_nearest, repeat_disable;
void fragment(){
	vec4 src=texture(samples108,UV);
	int own=int(round(src.w))-1;
	if(own<0){
		COLOR=vec4(.0,.0,1.,1.);
	}else{
		vec3 p=src.xyz;
		vec4 other=neighbours88(p,own);
		vec4 ownHit=chain108(p,own,false);
		float before=max(.0,ownHit.w-other.w);
		vec3 move=split108(p,own,other,1.);
		vec3 raised=p+move;
		if(dot(move,move)>.0025){
			raised+=split108(raised,own,neighbours88(raised,own),1.);
		}
		float after=max(.0,chain108(raised,own,false).w-neighbours88(raised,own).w);
		vec2 facing;
		vec2 away;
		vec4 c=contact108(raised,-other.xyz,own,1.,facing);
		contact108(raised,other.xyz,own,1.,away);
		bool ok=facing.x>=.0 && facing.x<.77 && c.w<100. && length(raised-p)<11.601;
		ok=ok && length(split108(p,own,other,.0))<.00001;
		COLOR=vec4(clamp(.25*before,.0,1.),clamp(.25*after,.0,1.),ok?(facing.x>away.x+.1?.6:1.):.0,1.);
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


func _topology(h: HandRig) -> void:
	var a := h.skin.mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var zones: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var sides := {}
	var vertices := {}
	var sockets := PackedInt32Array([0,0,0,0,0])
	var ok := true
	for i in range(0,tri.size(),3):
		for j in 3:
			var x := tri[i+j]
			var y := tri[i+(j+1)%3]
			if x<0 or y<0 or x>=xyz.size() or y>=xyz.size() or x==y:
				ok=false
				continue
			var key := Vector2i(mini(x,y),maxi(x,y))
			var sign108 := 1 if x<y else -1
			if sides.has(key):
				ok=ok and sides[key]==-sign108
				sides[key]=0
			else:
				sides[key]=sign108
			vertices[x]=true
			if zones[x].y>.5 and zones[y].y<.5:
				sockets[roundi(zones[x].y)-1]+=1
	var boundary := 0
	for edge: Vector2i in sides:
		if sides[edge]!=0:
			# SurfaceTool reorders vertices during normal generation.
			# Verify the anatomical boundary in rest space, independent
			# of the order in which the first two rings were indexed.
			ok=ok and absf(xyz[edge.x].z-.024)<.00001 and absf(xyz[edge.y].z-.024)<.00001
			boundary+=1
	check(ok and boundary==56 and vertices.size()==xyz.size(),
			"wound edge pairs, only the cuff stays open, %d used of %d, boundary %d"%[vertices.size(),xyz.size(),boundary])
	check(Array(sockets).min()>8,"all five fingers share triangles with the palm "+str(sockets))
	check(xyz.size()-sides.size()+tri.size()/3==1,"one skin disk including all webbing and thumb")


func _time() -> void:
	var sequence := PackedFloat64Array()
	var last := .0
	var ok := true
	var peak := .0
	for i in 121:
		var t := i/120.
		var v := HandRig.lag108(t,.16,.76,.024)
		sequence.append(v)
		ok=ok and v>=last and v<=1.
		peak=maxf(peak,smoothstep(.16,.76,t)-v)
		last=v
	check(ok and peak>.06 and peak<.2 and sequence[0]==.0 and last==1.,
			"bounded wrist lag, exact arrival, peak %.3f"%peak)
	for i in range(120,-1,-1):
		ok=ok and is_equal_approx(sequence[i],HandRig.lag108(i/120.,.16,.76,.024))
	check(ok and HandRig.lag108(.5,.2,.7,.0)==smoothstep(.2,.7,.5),"seek and no lag")
	check(Reach._release108(-.1)==.0 and Reach._release108(.03)>.3 and
			Reach._release108(.095)<.0 and Reach._release108(.31)==.0,"damped load release")


func _gpu(h: HandRig, label: String) -> void:
	h._sample_pads()
	var a := h.skin.mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var zones: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var poses: Array[Transform3D] = []
	for i in 16:
		poses.append(h.wrist.get_bone_global_pose(i)*h.skin.skin.get_bind_pose(i))
	var view := SubViewport.new()
	view.size=Vector2i(256,ceili(xyz.size()/256.))
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var points := Image.create_empty(view.size.x,view.size.y,false,Image.FORMAT_RGBAF)
	var sampled := 0
	for i in xyz.size():
		var own := roundi(zones[i].y)-1
		if own<0 or uv[i].y<(23. if own==4 else 9.): continue
		var point := Vector3.ZERO
		for j in 2:
			var k := 4*i+j
			point+=(poses[bones[k]]*xyz[i])*weights[k]
		point*=1000.
		points.set_pixel(i%256,i>>8,Color(point.x,point.y,point.z,zones[i].y))
		sampled+=1
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=FIELD
	mat.set_shader_parameter(&"samples108",ImageTexture.create_from_image(points))
	mat.set_shader_parameter(&"pads88",h._pads)
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var before := .0
	var after := .0
	var bad := 0
	var sided := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x,y)
			before+=c.r
			after+=c.g
			bad+=int(c.b<.42)
			sided+=int(c.b>.42 and c.b<.89)
	check(image.get_size()==view.size and bad==0 and sampled>5000 and sided>100,
			"GPU %s, %d sampled, %d rejected, %d facing shadows"%[label,sampled,bad,sided])
	check(before>.1 and is_zero_approx(after),
			"GPU %s, sum of field violations %.3f -> %.3f mm"%[label,before*4.,after*4.])
	view.free()


func _run() -> void:
	guard.begin("Player108")
	var holder := Node3D.new()
	add_child(holder)
	var h := HandRig.new()
	h.mount(holder)
	_topology(h)
	_time()
	if DisplayServer.get_name()!="headless":
		h.pose(Vector4(.36,.39,.45,.51),.61,.12)
		await _gpu(h,"relaxed")
		h.pose(Vector4(.92,.98,1.,1.),.96,.14)
		await _gpu(h,"closed")
		h.pose(Vector4(.65,.71,.76,.79),.75,.41)
		h.clasp(Vector3(-.004,-.0453,-.075),Vector2(.0285,.0285),1.)
		await _gpu(h,"roll")
	holder.free()
	guard.end("Player108")
	guard.finish(passed,failed)
