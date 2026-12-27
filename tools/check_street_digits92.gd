extends Node
## Ring geometry, hinge transport, visibility, contact and LOD continuity.
const Body := preload("res://src/rendering/stage84.gd")
const Finger := preload("res://src/rendering/phalanges92.gd")
const Family := preload("res://src/rendering/village_people.gd")
const Palm := preload("res://src/rendering/palm87.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func _fold(form: int, fine: bool) -> void:
	var count := Finger.FINE_SIDES if fine else Finger.LOW_SIDES
	var seated := true
	var minimum := INF
	var worst := Vector3.ZERO
	for i in 5:
		var thumb := i==4
		var glove := form==Palm.Form.STOCK
		var radius := (.0125 if thumb else .0104-.00042*i)*(1.08 if glove else 1.)
		var samples := Finger.sections(fine,thumb,glove,true)
		for side: float in [-1.,1.]:
			var edge := Vector3(.62*side,.0,.78) if thumb else Vector3.BACK
			var path := Palm.path(i,side,form)
			var finger := Finger.new(path,radius,edge,fine,true)
			var prev := PackedVector3Array()
			for j in finger.points.size():
				var basis := finger.frames[j]
				seated = seated and absf(1.-basis.determinant())<.0001
				var next := PackedVector3Array()
				for k in count:
					var d := finger.offset(j,samples[j*count+k],radius)
					seated = seated and absf(d.dot(basis.y))<.00001
					var p := finger.points[j]+d
					next.append(p)
					if j>0:
						var axis := (basis.y+finger.frames[j-1].y).normalized()
						var depth := (p-prev[k]).dot(axis)
						if depth<minimum:
							minimum=depth
							worst=Vector3(i,finger.phase[j],k)
				prev=next
			var tip := finger.points[-1]
			var delta := tip-path[3]
			seated=seated and absf(delta.length()-.688*radius)<.00001
			seated=seated and absf(delta.normalized().dot(path[2].direction_to(path[3]))-1.)<.0001
	var title := str(Palm.Form.keys()[form])+" fine "+str(fine)
	check(seated,title+" transported orthogonal sections with conserved tip reach")
	check(minimum>0.,title+" bend gap %.4f mm at "%(minimum*1000.)+str(worst))


func _relief(fine: bool, thumb: bool) -> void:
	var data := Finger.sections(fine,thumb,false,false)
	var covered := Finger.sections(fine,thumb,true,false)
	var count := Finger.FINE_SIDES if fine else Finger.LOW_SIDES
	var rows := Finger.PHASE.size() if fine else Finger.LOW.size()
	var nails := 0
	var ok := true
	for j in rows:
		var t: float = Finger.PHASE[j if fine else Finger.LOW[j]]
		var outer := data[j*count]
		var inner := data[j*count+count/2]
		ok=ok and outer.y>0. and inner.y<0.
		if t>2.65 and t<2.8:
			ok=ok and outer.z>.5 and -inner.y>outer.y*1.14
			ok=ok and outer.y>data[j*count+1].y
		for k in count:
			var at := j*count+k
			ok=ok and covered[at].z==0.
			if data[at].z>.5:
				nails+=1
				ok=ok and t>2.33 and t<3.1 and data[at].y>.5
	var title := "thumb %s fine %s"%[thumb,fine]
	check(ok and nails>=(27 if fine else 5),title+" asymmetric pads and nail arc")
	if fine:
		check(data[6*count+10].y>data[7*count+10].y+.032,title+" proximal fold")
		check(data[15*count+10].y>data[16*count+10].y+.03,title+" distal fold")


func _stage(fine: bool) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := [Vector3.ZERO,Vector3(0,.034,0),Vector3(0,.035,.021),Vector3(0,.018,.021)]
	var total := Body.digit(s,0,path,.009,Vector3.BACK,Color(.42,.34,.21),fine,1)
	s.generate_normals()
	var data := s.commit_to_arrays()
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var edges := {}
	var valid := indices.size()==(total-2)*6
	for i in range(0,indices.size(),3):
		var a := points[indices[i]]
		var b := points[indices[i+1]]
		var c := points[indices[i+2]]
		valid=valid and (a-b).cross(c-b).length_squared()>1.e-24
		for j in 3:
			var left := indices[i+j]
			var right := indices[i+((j+1)%3)]
			var key := Vector2i(mini(left,right),maxi(left,right))
			edges[key]=edges.get(key,0)+(1 if left<right else -1)
	for value in edges.values():
		valid=valid and value==0
	check(valid,"watertight bent stage finger, fine "+str(fine))


func _street(fine: bool) -> void:
	var count := Finger.FINE_SIDES if fine else Finger.LOW_SIDES
	var rows := 1+(Finger.PHASE.size() if fine else Finger.LOW.size())
	var form := Palm.Form.BREAD
	var batch := Family.Pattern.new()
	batch.petite=true
	batch.fine=fine
	batch.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch._bind(14)
	Palm.build(batch,1.,Family.SKIN,form)
	var data := batch.surface.commit_to_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var start := points.size()-5*rows*(count+1)
	var valid := start>0
	for i in range(start,points.size()):
		valid=valid and points[i].is_finite() and normals[i].is_finite()
		valid=valid and Palm.gap(points[i],form,1.,true)>-.00005 and uv[i].y>8.99
		if (i-start)%(count+1)==0:
			valid=valid and points[i].distance_to(points[i+count])<.000001
	check(valid,"seams and dynamic bread contact, fine "+str(fine))
	check(points.size()<=(4200 if fine else 1000),"hand vertex budget %d, fine %s"%[points.size(),fine])


func _run() -> void:
	guard.begin("StreetDigits92")
	for fine: bool in [true,false]:
		_relief(fine,false)
		_relief(fine,true)
		_stage(fine)
		_street(fine)
		for form in Palm.Form.size():
			_fold(form,fine)
			await get_tree().process_frame
	guard.end("StreetDigits92")
	guard.finish(passes,failures)
