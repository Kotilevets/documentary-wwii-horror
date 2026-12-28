extends Node3D

const Body := preload("res://src/rendering/stage84.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _gap(data: Array, support, label: String) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var phase: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var count := 0
	var nearest := INF
	for i in points.size():
		if phase[i].y<.5: continue
		count+=1
		nearest=minf(nearest,support.sample(points[i]).w)
	check(count>500 and is_finite(nearest) and nearest>.00033,
		"%s, %d finger vertices, minimum %.3f mm"%[label,count,1000.*nearest])


func _interview(side: float) -> void:
	var support := Figure.opposite107(side)
	var skin := Figure._surface("Arm",Figure.SECTIONS.Arm,20,side,4,side)
	_gap(skin.surface_get_arrays(0),support,"folded hand "+str(side))
	if side<.0: return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for i in 4:
		first+=Body.digit(st,first,Figure.folded_path93(i,side),.0103-.0005*i,
			Vector3.FORWARD,Color.WHITE,true,i+1,-side)
	var raw := st.commit_to_arrays()
	var through := 0
	for p: Vector3 in raw[Mesh.ARRAY_VERTEX]:
		if support.sample(p).w<.0: through+=1
	check(through>0,"%d original vertices inside the opposite cuff"%through)


func _child(side: float, fine: bool) -> void:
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
	_gap(actor._st.commit_to_arrays(),Refuge.Travellers.sleeve107(side),"small hand %s fine %s"%[side,fine])
	actor.free()


func _run() -> void:
	guard.begin("Static107")
	for side: float in [-1.,1.]:
		_interview(side)
		_child(side,false)
		_child(side,true)
	guard.end("Static107")
	guard.finish(passed,failed)
