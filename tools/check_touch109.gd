extends Node3D

const Idle := preload("res://src/ai/patrol_idle.gd")
const Family := preload("res://src/rendering/lida_family.gd")
const Shop := preload("res://src/rendering/lida_repair.gd")
const Pack := preload("res://src/rendering/evac_pack.gd")
const Visit := preload("res://src/rendering/orchard_visit.gd")
const Road := preload("res://src/rendering/road_refuge.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/glove109.gdshaderinc"
void fragment(){
	float slip=(UV.x-.5)*.064;
	vec3 left=vec3(.024,slip,.0);
	vec3 right=vec3(-.024,slip,.0);
	float a=touch109(left,vec3(2.,.0,.0),-1.,1.);
	float b=touch109(right,vec3(2.,.0,.0),1.,1.);
	bool ok=abs(right.x+left.x)<.000001 && .0377+right.x-left.x>.0009;
	vec3 test=vec3(.0);
	float load=touch109(test,vec3(.0,.0,.077),1.,1.);
	ok=ok && test.z<-.007 && load>.99;
	vec3 distant=vec3(.0);
	float clear109=touch109(distant,vec3(.0,.0,.2),1.,1.);
	ok=ok && clear109==.0 && length(distant)<.000001;
	vec3 crown=vec3(.0);
	leather109(crown,vec3(.012,-.315,-.162),1.,1.,.0,UV.y);
	COLOR=vec4(a,ok?1.:.0,crown.x*260.,1.);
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


func _pairs() -> void:
	var pair := Family.new()
	add_child(pair)
	pair.build(0)
	var adult := pair._lida._hands[1]
	var child := pair._boy._hands[1]
	var midpoint := Shop.TOUCH+Shop.OVERLAP*.5
	var share := smoothstep(.56,6.41,midpoint)
	var toy := Shop.handover(share,Shop.support106(share,false).z)
	pair.sample(midpoint,toy,share,.0,.0,.0,.0,false)
	var first := adult._peer109
	check(adult._pressure109>.9 and child._pressure109>.9,"two contact frames on the same toy")
	pair.sample(6.41,Shop.handover(1.),1.,.0,.0,.0,.0,true)
	check(adult._pressure109==.0 and child._pressure109>.9,"boy replaces the withdrawing hand")
	pair.sample(midpoint,toy,share,.0,.0,.0,.0,false)
	check(adult._pressure109>.9 and adult._peer109.is_equal_approx(first),"toy seek restores both frames")
	pair.free()
	var bag := Pack.new()
	add_child(bag)
	bag.sample(.38,.0,.0,false)
	check(bag._left._body109.w<-.9 and bag._right._body109.w<-.9,"shawl in both hands")
	bag.sample(1.,.38,.0,false)
	check(bag._right._body109.w==.0,"no wool pressure on the cup")
	bag.free()


func _fruit() -> void:
	var scene := Visit.new()
	var tree := Visit.TreeModel.new()
	var lens := Camera3D.new()
	add_child(scene)
	add_child(tree)
	add_child(lens)
	tree.build(0)
	scene.build(tree,lens,0,0,false)
	var hand := scene.right.hand
	for i in 2:
		scene.sample(Visit.Beat.GIVE,Visit.TOUCH+Visit.OVERLAP*.5,1.3,.0,Vector2.ZERO)
		check(hand._pressure109>.9 and scene.palm.hand._pressure109>.9,
				"apple relative frames, seek %d"%i)
		scene.sample(Visit.Beat.SMILE,3.8,4.7,.0,Vector2.ZERO)
		check(hand._pressure109==.0 and scene.palm.hand._pressure109==.0,"apple separation")
	scene.free()
	tree.free()
	lens.free()


func _road() -> void:
	var pair := Road.Travellers.new()
	add_child(pair)
	pair.sit(1)
	pair.listen(2.5,.0,2.5)
	var at := pair._clasp.transform
	var span := INF
	var off := INF
	for k in 2:
		if k: pair.listen(4.,.0,4.)
		for a in pair._upper_pads109:
			for b in pair._lower_pads109:
				var p := pair._clasp.transform*Vector3(a.x,a.y,a.z)
				var gap := p.distance_to(Vector3(b.x,b.y,b.z))-a.w-b.w
				if k: off=minf(off,gap)
				else: span=minf(span,gap)
	check(span<.007 and span>-.008 and off>span+.008,"covering fingers %.2f mm, raised %.2f mm"%[span*1000.,off*1000.])
	pair.listen(2.5,.0,2.5)
	check(pair._clasp.transform.is_equal_approx(at),"return to rest without drift")
	var sleeve: Transform3D=pair._thread.get_shader_parameter(&"wrap109")
	check((sleeve*pair._embrace.transform).is_equal_approx(Transform3D.IDENTITY),"hand and sleeve share the contact frame")
	pair.free()


func _camp() -> void:
	var pair:=preload("res://src/rendering/camp_mother.gd").new()
	add_child(pair)
	pair.build(1)
	pair.pose(1.46,1,.0,true,false,.31)
	var wrap: float=pair._thread.get_shader_parameter(&"carry109")
	var grip: float=pair._thread.get_shader_parameter(&"spoon109")
	var at:=pair._spoon.transform
	pair._taste(.57)
	var loaded: float=pair._thread.get_shader_parameter(&"spoon109")
	check(loaded>grip+.48 and loaded<=1.,"spoon mitten tightens without sliding along the handle")
	pair._taste(.0)
	check(pair._spoon.transform.is_equal_approx(at) and is_equal_approx(pair._thread.get_shader_parameter(&"spoon109"),grip),
			"spoon and wool release on seek")
	pair.pose(1.46,3,.0,true,false,.51)
	var close: float=pair._thread.get_shader_parameter(&"carry109")
	check(close>wrap+.28 and is_equal_approx(close,pair._jacket.get_shader_parameter(&"carry109")),
			"blanket and supporting mitten share pressure")
	pair.farewell(.0,"",.0,true,2.,false)
	var rise: float=pair._thread.get_shader_parameter(&"carry109")
	check(rise>.8 and pair._wave.visible and not pair._spoon.visible,"weight transfers to the carrying arm")
	pair.free()


func _idle() -> void:
	var idle := Idle.new()
	idle.reach=1.
	idle.age=1.46
	for cue: StringName in [&"rub",&"collar",&"wipe",&"yawn",&"shake"]:
		idle.action=cue
		var head := Transform3D(Basis.IDENTITY,Vector3(.0,1.65,.0))
		var palm := idle.palm(1.,Transform3D.IDENTITY,head)
		var stop := idle.support109(1.,palm,head)
		check(stop.x>1. if cue==&"rub" else (stop.is_zero_approx() if cue==&"shake" else stop.length()<.16 and stop.length()>.05),
				"%s calibrated glove support %s"%[cue,stop])
	idle.reach=.0
	check(idle.support109(1.,Transform3D.IDENTITY,Transform3D.IDENTITY).is_zero_approx(),"no idle contact after release")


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
			"GPU glove counterpressure, separation and knuckle relief, %d rejected"%bad)
	view.free()


func _run() -> void:
	_idle()
	_pairs()
	_fruit()
	_road()
	_camp()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Touch109")
	guard.finish(passed,failed)
