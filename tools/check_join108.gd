extends Node3D

const Body := preload("res://src/rendering/stage84.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Knuckles := preload("res://src/rendering/knuckle108.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/glove108.gdshaderinc"
void fragment(){
	float flex=UV.y;
	float i=1.+floor(UV.x*3.);
	float s=fract(UV.x*3.);
	vec3 rest=vec3(.0,-.314-s*.065,.0);
	vec3 left=vec3(.0,0.,.04);
	vec3 right=vec3(.0,0.,-.11);
	float a=lanes108(left,i,rest,flex,1.);
	float b=lanes108(right,i+1.,rest,flex,1.);
	bool ok=abs(right.z-left.z-.0004)<.000003 && abs(a-b)<.0001;
	vec3 centre=vec3(.0,.0,-.163+.0217*(i-1.)+.213*(rest.y+.314)+.134-.014*flex);
	vec3 fixed108=centre;
	float free108=lanes108(fixed108,i,rest,flex,1.);
	ok=ok && free108<.0001 && distance(fixed108,centre)<.000002;
	COLOR=vec4(a,ok?1.:.0,b,1.);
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


func _edges(data: Array, glove: bool, label: String) -> void:
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var ink: PackedColorArray=data[Mesh.ARRAY_COLOR]
	var phases=data[Mesh.ARRAY_TEX_UV2]
	var count := {}
	var winding := {}
	var touched := {}
	var digits := {}
	var bad := 0
	for k in range(0,indices.size(),3):
		for j in 3:
			var a := indices[k+j]
			var b := indices[k+(j+1)%3]
			var id := roundi(ink[a].b/.08) if glove else roundi(phases[a].y)
			var key := Vector2i(mini(a,b),maxi(a,b))
			count[key]=count.get(key,0)+1
			winding[key]=winding.get(key,0)+(1 if b>a else -1)
			if id>0 and id<=4:
				touched[key]=true
				digits[id]=true
	for edge in touched:
		if count[edge]!=2 or winding[edge]!=0: bad+=1
	check(digits.size()==4 and bad==0,"%s, %d oriented edges, %d leaks"%[label,touched.size(),bad])


func _family(side: float, fine: bool) -> void:
	var actor := Refuge.Travellers.new()
	# This probe builds just a palm. The full sit() sequence normally
	# attaches or disposes of the inherited camp and walking pivots.
	for node in [actor._head,actor._body,actor._little,actor._upper_sleeve,actor._forearm,
			actor._spoon,actor._food,actor._cuff,actor._hand,actor._travellers,
			actor._wave,actor._skirt,actor._embrace,actor._clasp]:
		actor.add_child(node)
	actor._fine=fine
	actor._begin()
	var end := Vector3(.114-.041*side,.069-.014*side,.284)
	actor._palm(end,Vector3(-.014,.072-.014*side,.331),true,side)
	_edges(actor._st.commit_to_arrays(),false,"road %s LOD %s"%[side,fine])
	actor.free()


func _folded(side: float) -> void:
	var data := Figure._surface("Arm",Figure.SECTIONS.Arm,20,side,4,side).surface_get_arrays(0)
	_edges(data,false,"folded %s"%side)
	var axes := []
	var widths := PackedFloat32Array()
	for i in 5:
		axes.append(Figure.folded_path93(i,side))
		widths.append(.0145 if i==4 else .0103-.0005*i)
	var join := Body.seat108(axes,widths,Figure.opposite107(side))
	var phase: PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var points: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var closest := INF
	var gaps := 0
	for i in points.size():
		var id := roundi(phase[i].y)-1
		if id<0: continue
		for cut: Vector4 in join.cuts[id]:
			var normal := Vector3(cut.x,cut.y,cut.z)
			var gap := cut.w-normal.dot(points[i])
			closest=minf(closest,gap)
			gaps+=1
	check(gaps>=8000 and closest>.000136,"%s, %d half spaces, smallest clearance %.4f mm"%[side,gaps,closest*1000.])
	var glove := Figure._surface("Arm",Figure.SECTIONS.Arm,20,.0,1,side)
	_edges(glove.surface_get_arrays(0),true,"leather %s"%side)


func _motion() -> void:
	var peak := .0
	var ok := true
	for i in 121:
		var cycle := float(i)/120.
		var a := Stride.wrist108(cycle,.33,.84,1.,1.)
		var b := Stride.wrist108(cycle,.33,.84,1.,-1.)
		ok=ok and is_equal_approx(a,-b) and absf(Stride.wrist108(cycle+1.,.33,.84,1.,1.)-a)<.00001
		ok=ok and Stride.wrist108(cycle,.33,.84,.0,1.)==.0
		peak=maxf(peak,absf(a))
	check(ok and peak>.035 and peak<=.145,"free wrists mirror, reset, periodic return, %.2f degrees"%rad_to_deg(peak))
	for span: float in [.145,.206,1.93,2.073]:
		var last := .0
		var lag := .0
		ok=true
		for i in 121:
			var t := float(i)*span/120.
			var delayed := Hand.lag108(t,.0,span,.021)
			var original := smoothstep(.0,span,t)
			ok=ok and delayed>=last and is_equal_approx(original,Hand.lag108(t,.0,span,.0))
			lag=maxf(lag,original-delayed)
			last=delayed
		check(ok and last==1. and lag>.01 and Hand.lag108(.0,.0,span,.021)==.0,
				"deterministic wrist settling, exact endpoints, span %s"%span)


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(192,128)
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
	check(image.get_size()==view.size and bad==0 and varied>18000 and raised>18000,
			"GPU glove lane clearance and contact shade, %d rejected"%bad)
	view.free()


func _run() -> void:
	guard.begin("Join108")
	for side: float in [-1.,1.]:
		_folded(side)
		for fine: bool in [true,false]:
			_family(side,fine)
	_motion()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Join108")
	guard.finish(passed,failed)
