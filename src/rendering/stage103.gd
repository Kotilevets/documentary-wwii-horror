extends RefCounted
## Local jacket measurements in metres. The waist and shoulder are
## independent of the animated actor transform and the hand targets.
const Resp := preload("res://src/rendering/respiration103.gd")
# centre X, waist height, half width, shoulder height
const ADULT := Vector4(0.,0.,.20,.43)
const CHILD := Vector4(0.,0.,.129,.304)
const FISHER := Vector4(0.,0.,.211,.458)
const MOTHER := Vector4(-.061,.638,.174,.958)
const WRAP := Vector4(.103,.651,.121,.906)
const REFUGE := Vector4(-.174,.018,.167,.447)
const DAUGHTER := Vector4(.185,.021,.134,.328)
const COMMAND := Vector4(0.,-.105,.209,.301)


static func breathe(rig: Node3D, t: float, phase: float, effort: float, voice: float,
		child: bool, still: bool, profile := ADULT, hold := .0) -> float:
	var quiet := still or GameState.flag("reduce_motion")
	var small := profile==WRAP or profile==DAUGHTER
	var slot := &"_dependent104" if small else &"_respiratory104"
	var air := Resp.solve(rig,t,phase,effort,voice,child,quiet,slot)*(1.-hold)
	if not small:
		rig.set_meta(&"_air103",air)
	var key := &"_wrap103" if profile==WRAP else &"_stage_jacket102"
	if rig.has_meta(key):
		var panel := rig.get_meta(key) as MeshInstance3D
		if profile==COMMAND:
			panel.set_blend_shape_value(0,air.x)
			panel.set_blend_shape_value(1,air.y)
			if rig.has_meta(&"_sling104"):
				var sling := rig.get_meta(&"_sling104") as MeshInstance3D
				sling.set_blend_shape_value(0,air.x)
				sling.set_blend_shape_value(1,air.y)
		elif profile==DAUGHTER:
			panel.set_instance_shader_parameter(&"daughter103",air)
		else:
			var depth := -.039 if profile==MOTHER else (.23 if profile==WRAP else .0)
			var facing := -1. if profile==FISHER else (2. if profile==REFUGE else 1.)
			panel.set_instance_shader_parameter(&"cage103",profile)
			panel.set_instance_shader_parameter(&"air103",Vector4(air.x,air.y,depth,facing))
	# Keep the vertical gesture on the same clock as the upper ribs.
	return 0. if quiet else (1.62*air.x-.64*(1.-hold))


static func cut_command(panel: MeshInstance3D, data: Array) -> void:
	# Two relative shapes sit below the three shoulder bones. Their
	# weights change, but the original canvas and its anchors stay put.
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var layers: Array[Array] = []
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for lower in [false,true]:
		mesh.add_blend_shape("Abdomen" if lower else "Ribs")
		var layer := []
		layer.resize(Mesh.ARRAY_MAX)
		var shifts := PackedVector3Array()
		var tilts := PackedVector3Array()
		for i in points.size():
			var p := points[i]
			var n := normals[i]
			var u := (p.y-(.108 if lower else .227))/(.088 if lower else .142)
			var w := maxf(0.,1.-u*u)
			var slope := -4.*u*w/(.088 if lower else .142)
			var stretch := Vector3(.009,0.,.022) if lower else Vector3(.019,0.,.027)
			# Keep the belt and front strap close to the fixed surface.
			var strap := smoothstep(.015,.071,absf(p.x+.128+.71*(p.y-.298)))
			var anchor := 1.-.86*(1.-strap)*smoothstep(.014,.092,p.z)
			if lower:
				anchor *= smoothstep(.08,.15,p.y)
			var offset := p*stretch+Vector3(0.,.0004 if lower else .0016,.0012)
			shifts.append(offset*w*w*anchor)
			var correction := n*stretch*w*w+Vector3.UP*(slope*n.dot(offset))
			tilts.append((n-correction*anchor).normalized()-n)
		layer[Mesh.ARRAY_VERTEX] = shifts
		layer[Mesh.ARRAY_NORMAL] = tilts
		if data[Mesh.ARRAY_TANGENT]!=null:
			var tangents := PackedFloat32Array()
			tangents.resize(points.size()*4)
			layer[Mesh.ARRAY_TANGENT] = tangents
		layers.append(layer)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,layers)
	panel.mesh = mesh
