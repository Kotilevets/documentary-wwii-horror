extends Skeleton3D
## Join the two lofted panels that meet at a moving elbow or knee. Both
## rigid caps disappear. Rings spanning the bend share actual vertices.
## The two existing pivot nodes still control the wrist, grip and feet.
const Tailor := preload("res://src/rendering/sleeve104.gd")
const Fore := preload("res://src/rendering/forearm105.gd")
const Elbow := preload("res://src/rendering/elbow106.gd")
const STEPS := 8
var fore105: Fore
var cap104: Tailor
var near := .0
var far := .0
var radius := .0
var joined: MeshInstance3D
var sleeve := preload("res://src/rendering/sleeve86.gd").new()
var _frames: Array[Transform3D] = []
var _tool := SurfaceTool.new()
var _count := 0
var _last_width := 0
var _skin_origin := .0


static func follow(upper: Node3D, lower: Node3D, length: float, width: float, bare := false,
		body: Node3D = null, desk := -INF, parcel: Variant = null, grip: Fore.Grip = null) -> void:
	var rig := upper.get_node_or_null(^"Flexure85") as Skeleton3D
	if not rig:
		rig = new()
		rig.name = &"Flexure85"
		upper.add_child(rig)
		rig.call("_make_panel",upper,lower,length,width,bare,body!=null)
	var chest := Transform3D.IDENTITY
	if body and body!=upper.get_parent():
		chest = body.transform
	if body:
		Tailor.align(upper,lower,chest)
	rig.call("_follow",upper,lower,length,chest,desk,parcel,grip)
	if body:
		preload("res://src/rendering/contacts103.gd").sleeve(body,upper,lower,width,
				rig.get_node_or_null(^"Continuous") as MeshInstance3D)


# Read only the first connected grid of triangles. Cuffs, trims and
# buttons that follow in the same draw remain attached to their pivot.
class Loft85:
	var points: PackedVector3Array
	var colors: PackedColorArray
	var uv: PackedVector2Array
	var edges: PackedInt32Array
	var rings: Array[PackedInt32Array] = []
	var first := 0
	var last := 0
	var y: PackedFloat32Array

	func read(mesh: ArrayMesh, piece: int) -> bool:
		if mesh.get_surface_count()==0 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:
			return false
		var a := mesh.surface_get_arrays(0)
		if not a[Mesh.ARRAY_VERTEX] is PackedVector3Array or not a[Mesh.ARRAY_INDEX] is PackedInt32Array:
			return false
		points = a[Mesh.ARRAY_VERTEX]
		# Plain canvas cuffs are shaded by their material alone.
		if a[Mesh.ARRAY_COLOR] is PackedColorArray:
			colors = a[Mesh.ARRAY_COLOR]
		else:
			colors.resize(points.size())
			colors.fill(Color.WHITE)
		edges = a[Mesh.ARRAY_INDEX]
		if a[Mesh.ARRAY_TEX_UV2]!=null:
			uv = a[Mesh.ARRAY_TEX_UV2]
		else:
			uv.resize(points.size())
		for section in piece+1:
			first = last
			var width := 0
			while first+width*6+5<edges.size():
				width += 1
				if edges[first+width*6-4]==edges[first]:
					break
			if width<6 or width>128:
				return false
			var start := edges[first]
			while last+6*width<=edges.size() and edges[last]==start:
				if section==piece:
					var row := PackedInt32Array()
					for i in width:
						row.append(edges[last+6*i])
					_append(row)
				start = edges[last+1]
				last += 6*width
		if rings.is_empty():
			return false
		var final_row := PackedInt32Array()
		for i in rings[0].size():
			final_row.append(edges[last-6*(rings[0].size()-i)+1])
		_append(final_row)
		return rings.size()>=3

	func _append(row: PackedInt32Array) -> void:
		var height := .0
		for i in row:
			height += points[i].y
		y.append(height/row.size())
		rings.append(row)

	func trim(mesh: MeshInstance3D, drop_after: bool) -> void:
		var arr := mesh.mesh.surface_get_arrays(0)
		var keep := edges.slice(0,first)
		if not drop_after:
			keep.append_array(edges.slice(last))
		if keep.is_empty():
			mesh.hide()
			return
		arr[Mesh.ARRAY_INDEX] = keep
		var parts := ArrayMesh.new()
		parts.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		mesh.mesh = parts


func _make_panel(upper: Node3D, lower: Node3D, length: float, width: float, bare: bool, shirt: bool) -> void:
	var a := upper.get_child(0) as MeshInstance3D
	var b := lower.get_child(0) as MeshInstance3D
	if not a or not b or not a.mesh is ArrayMesh or not b.mesh is ArrayMesh:
		return
	var arm := Loft85.new()
	var fore := Loft85.new()
	if not arm.read(a.mesh,3 if bare else 0) or not fore.read(b.mesh,0):
		return
	radius = width
	var i := arm.rings.size()-1
	var j := 0
	while i>0 and arm.y[i]>length-radius*(.9 if bare else 1.54):
		i -= 1
	while j<fore.rings.size()-2 and fore.y[j]<radius*1.52:
		j += 1
	near = length-arm.y[i]
	far = fore.y[j]
	if minf(near,far)<.005:
		return
	_skin_origin = length if bare else .0
	for k in STEPS+1:
		add_bone("Bend%d"%k)
		_frames.append(Transform3D.IDENTITY)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in i+1:
		_ring(arm,k,.0,0)
	# Keep UV2 continuous under the dye, including across unequal
	# numbers of flutes on each side of the joint.
	var shift := arm.uv[arm.rings[i][0]].y+1000.*(near+far)-fore.uv[fore.rings[j][0]].y
	var n := maxi(arm.rings[i].size(),fore.rings[j].size())
	var first := _count
	for k in range(1,STEPS):
		var t := float(k)/STEPS
		_bone(k)
		for h in n:
			var u := float(h)/n
			var r0 := arm.rings[i][roundi(u*arm.rings[i].size())%arm.rings[i].size()]
			var r1 := fore.rings[j][roundi(u*fore.rings[j].size())%fore.rings[j].size()]
			var v := arm.points[r0].lerp(fore.points[r1],t)
			var theta := TAU*u
			var fold := sin(t*PI)
			var rad := lerpf(Vector2(v.x,v.z).length(),radius,fold)
			_tool.set_color(arm.colors[r0].lerp(fore.colors[r1],t))
			_vertex(Vector3(rad*sin(theta),length+lerpf(-near,far,t),rad*cos(theta)),
					arm.uv[r0].lerp(fore.uv[r1]+Vector2(0.,shift),t))
		_stitch(n)
	for k in range(j,fore.rings.size()):
		_ring(fore,k,length,STEPS,shift)
	joined = MeshInstance3D.new()
	joined.name = &"Continuous"
	joined.mesh = _panel_mesh()
	sleeve.configure(joined.mesh,first,arm.rings[i].size(),n,fore.rings[j].size(),width,bare)
	joined.material_override = a.material_override
	joined.skeleton = ^".."
	joined.extra_cull_margin = .66
	add_child(joined)
	_tool = null
	arm.trim(a,true)
	fore.trim(b,false)
	if shirt:
		cap104 = Tailor.new()
		fore105 = Fore.new()
		var base := first+(STEPS-1)*n
		fore105.fore.bind(joined.mesh,base,fore.rings[j].size(),_count-base)
		# A sewn cuff either follows the main loft on the same draw,
		# or is a separate ring on the canvas commander.
		if not bare:
			for item in lower.get_children():
				var trim := item as MeshInstance3D
				if not trim or not trim.visible or not trim.mesh is ArrayMesh:
					continue
				var hem := Loft85.new()
				if not hem.read(trim.mesh,0) or hem.y[0]<.09:
					continue
				var columns := hem.rings[0].size()
				if trim!=b:
					var cloth := ArrayMesh.new()
					cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,trim.mesh.surface_get_arrays(0),
							[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
					trim.mesh = cloth
				fore105.cuff.bind(trim.mesh,hem.rings[0][0],columns,columns*hem.rings.size())
				if fore105.cuff.mesh:
					break
		if bare:
			# The rolled shirt and its cuff remain on the upper pivot.
			var roll := Loft85.new()
			if roll.read(a.mesh,0):
				var count := roll.rings[0].size()
				cap104.bind(a.mesh,count,roll.rings.size()*count)
		else:
			cap104.bind(joined.mesh,arm.rings[0].size(),first)


# SurfaceTool.generate_normals() reindexes the mesh in triangle order.
# That interleaves the first two rings and breaks the fixed offsets used
# by both the shoulder and elbow solvers. Accumulate the area-weighted
# normal of each clockwise triangle at its original three vertices.
func _panel_mesh() -> ArrayMesh:
	var data := _tool.commit_to_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0,index.size(),3):
		var a := index[i]
		var b := index[i+1]
		var c := index[i+2]
		var face := (points[c]-points[a]).cross(points[b]-points[a])
		normals[a] += face
		normals[b] += face
		normals[c] += face
	for i in normals.size():
		if normals[i].length_squared()<1.0e-18:
			normals[i] = Vector3(points[i].x,.0,points[i].z)
		normals[i] = normals[i].normalized()
	data[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	return mesh


func _bone(k: int) -> void:
	_tool.set_bones(PackedInt32Array([k,0,0,0]))
	_tool.set_weights(PackedFloat32Array([1.,0.,0.,0.]))


func _vertex(p: Vector3, uv: Vector2) -> void:
	# A negative second component marks skin. Offsetting this flag by
	# the cloth seam distance would paint linen over the entire forearm.
	if _skin_origin>.0:
		_tool.set_uv(Vector2(p.x,p.z)*1000.)
		_tool.set_uv2(Vector2((p.y-_skin_origin)*1000.,-1.))
	else:
		_tool.set_uv2(uv)
	_tool.add_vertex(p)


func _ring(panel: Loft85, k: int, rise: float, id: int, shift := .0) -> void:
	_bone(id)
	for index in panel.rings[k]:
		_tool.set_color(panel.colors[index])
		_vertex(panel.points[index]+Vector3.UP*rise,panel.uv[index]+Vector2(0.,shift))
	_stitch(panel.rings[k].size())


# Zip two loops with different vertex counts in angular order.
func _stitch(width: int) -> void:
	if _last_width>0:
		var i := 0
		var j := 0
		var start := _count-_last_width
		while i<_last_width or j<width:
			_tool.add_index(start+i%_last_width)
			_tool.add_index(_count+j%width)
			if (i+1)*width<=(j+1)*_last_width:
				i += 1
				_tool.add_index(start+i%_last_width)
			else:
				j += 1
				_tool.add_index(_count+j%width)
	_count += width
	_last_width = width


func _follow(upper: Node3D, lower: Node3D, length: float,
		body: Transform3D, desk: float, parcel: Variant, grip: Fore.Grip) -> void:
	if not joined:
		return
	# Parallel transport around the actual hinge, ignoring arbitrary axial
	# twist introduced by the two independent look-at rotations.
	var a := upper.basis.y
	var b := lower.basis.y
	var start := upper.basis.orthonormalized()
	var swing := Quaternion(a.normalized(),b.normalized())
	var angle := swing.get_angle()
	var squeeze := smoothstep(.62,2.4,angle)
	# Skin in the actor's local space, with its origin on the hinge.
	transform = upper.transform.affine_inverse()*Transform3D(Basis.IDENTITY,lower.position)
	for k in STEPS+1:
		var t := float(k)/STEPS
		var w := sin(t*PI)
		var frame := Basis(Quaternion.IDENTITY.slerp(swing,t))*start
		var center := b*far*t*t-a*near*(1.-t)*(1.-t)
		var scale_r := 1.-.076*squeeze*w*w
		var origin := length+lerpf(-near,far,t)
		var axes := frame.scaled_local(Vector3(scale_r,lerpf(a.length(),b.length(),t),scale_r))
		_frames[k] = Transform3D(axes,center-axes.y*origin)
		set_bone_pose(k,_frames[k])
	var arm := Vector2.ZERO
	if cap104:
		var force := fore105.load_arm(upper.transform,lower.transform,grip) if grip else Vector3.ZERO
		cap104.fit(upper.transform,body,body.basis.orthonormalized().transposed()*force)
		var shoulder := body.affine_inverse()*upper.position
		arm = Vector2(-1. if shoulder.x<.0 else 1.,fore105.contraction if grip else .0)
		if sleeve._bare:
			joined.set_instance_shader_parameter(&"tissue106",Vector3(.5-.5*cos(angle),arm.y,arm.x))
	sleeve.solve(_frames,upper.transform,lower.transform,body,desk,parcel,arm)
	if grip and fore105 and fore105.fore.mesh:
		# The elbow contact solver uses the unrolled endpoint. The first
		# forearm ring receives the inverse twist, so its posed position
		# agrees with that endpoint even under a rotating wrist.
		fore105.finish(lower,length,grip,desk,sleeve._bare)
		_frames[STEPS].basis = _frames[STEPS].basis*fore105._roll
		set_bone_pose(STEPS,_frames[STEPS])


## For a limb that stays folded while the whole parent moves, bake
## the arc directly into the parent's draw. No extra skeleton here.
static func folded(tool: SurfaceTool, first: int, start: Vector3, pivot: Vector3, end: Vector3,
		width: float, color: Color, fine: bool, leg := false) -> int:
	var steps := 32 if fine else 18
	var a := start.direction_to(pivot)
	var b := pivot.direction_to(end)
	var lateral := a.cross(b).normalized()
	if lateral.is_zero_approx():
		lateral = a.cross(Vector3.RIGHT if absf(a.x)<.9 else Vector3.UP).normalized()
	var d := start.distance_to(pivot)
	var e := pivot.distance_to(end)
	# Stop before the top of the boot. On short shins, the final hoop
	# of the bend used to double back over the first leather row.
	var h := minf(1.7*width,minf(.55*d,e*(.395 if leg else .55)))
	var angle_bent := a.angle_to(b)
	var flex := .5-.5*cos(angle_bent)
	var strain := width*angle_bent/(2.*h)
	var rows := [[-d-width,.07],[-d-.81*width,.68],[-d-.39*width,1.05],
			[-d,1.24 if leg else 1.12],[-.81*d,1.27 if leg else 1.06],[-.62*d,1.13 if leg else 1.03]]
	for i in 11:
		rows.append([lerpf(-h,h,i*.1),1.])
	if leg:
		rows.append_array([[.43*e,.94],[.54*e,.91],[.69*e,.85],[.754*e,.74],
				[.806*e,.81],[.844*e,.89],[.91*e,.67]])
	else:
		rows.append_array([[.68*e,.91],[.776*e,.94],[.84*e,.99],[.959*e,.91],[e,.84],[e+.001,.17]])
	var pos := first
	for row in rows:
		var y := float(row[0])
		var t := clampf(.5*(1.+y/h),.0,1.)
		var tangent := a.lerp(b,t).normalized()
		var inner := lateral.cross(tangent)
		var center := pivot+tangent*y
		if absf(y)<h:
			center = pivot+h*(b*t*t-a*(1.-t)*(1.-t))
		for i in steps:
			var angle := TAU*i/steps
			var x := sin(angle)
			var z := cos(angle)
			var weight := sin(t*PI)
			var excess := clampf(z*strain,.0,.75)
			var slack := sqrt(excess*(2.-excess))*h*.076/width
			var wrinkle := .019*sin(6.*angle+2.7*y/width)+slack*weight*sin(t*21.+1.16*x)
			var r := width*float(row[1])*(1.+wrinkle)
			if not leg and absf(y)<h:
				r += width*Elbow.relief(t,x,z,flex,.0,-1. if start.x<.0 else 1.,false)
			if not leg and y < -h:
				# Keep the elbow arc fixed. The sleeve over the deltoid
				# is fuller away from the inside of the folded arm.
				var cap := smoothstep(-d-width,-d,y)*(1.-smoothstep(-.85*d,-h,y))
				var outer := .5-.5*z
				r *= 1.+cap*(.027+.068*outer)
			var bend := .19*weight*weight*minf(1.,angle_bent)
			var point := center+r*(lateral*x+inner*(z-bend*z*z))
			if z>.36 and absf(y)<h:
				var start_seam := pivot-h*a+width*(lateral*x+lateral.cross(a)*z)
				var end_seam := pivot+h*b+width*(lateral*x+lateral.cross(b)*z)
				var bridge := smoothstep(.72,1.52,strain)*smoothstep(.36,.98,z)
				point = point.lerp(start_seam.lerp(end_seam,t),bridge*.94)
			var c := color*(1.+wrinkle*1.62-.11*weight*maxf(0.,z))
			c.a = color.a
			tool.set_color(c)
			tool.set_uv2(Vector2(1000.*r*z,1.+1000.*(y+d+width)))
			tool.add_vertex(point)
			if pos>first:
				var p := pos-steps+i
				var q := pos-steps+(i+1)%steps
				for idx: int in [p,p+steps,q,q,p+steps,q+steps]:
					tool.add_index(idx)
		pos+=steps
	tool.set_color(color)
	tool.set_uv2(Vector2.ZERO)
	return pos-first
