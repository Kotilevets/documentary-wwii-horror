extends RefCounted
## Shared construction for the folded hands, the roadside pair and gloves.
## Coordinates are in metres. Only evaluated when a character mesh is built.
var cuts: Array = []
var roots := PackedVector3Array()
var starts := PackedInt32Array()


func _init(paths: Array, widths: PackedFloat32Array) -> void:
	for i in paths.size():
		cuts.append(PackedVector4Array())
	for i in paths.size():
		for j in range(i+1,paths.size()):
			if j!=i+1 and j!=4: continue
			_pair(paths[i],paths[j],i,j,widths[i]/(widths[i]+widths[j]))


func _pair(a: Array,b: Array,i: int,j: int,fraction: float) -> void:
	# Common tangent plane for both sides of the gap. A whole triangle
	# stays in the same half-space when all three of its vertices do.
	var best := -INF
	var split := Vector4.ZERO
	for u in a.size()-1:
		for v in b.size()-1:
			var near := Geometry3D.get_closest_points_between_segments(a[u],a[u+1],b[v],b[v+1])
			var axis := near[0].direction_to(near[1])
			if axis.is_zero_approx(): continue
			var left := -INF
			var right := INF
			for p: Vector3 in a: left=maxf(left,axis.dot(p))
			for p: Vector3 in b: right=minf(right,axis.dot(p))
			if right-left>best:
				best=right-left
				split=Vector4(axis.x,axis.y,axis.z,lerpf(left,right,fraction))
	if best < .0005: return
	cuts[i].append(split)
	cuts[j].append(-split)


func fit(p: Vector3, id: int, cuff: RefCounted) -> Vector4:
	var shade := .0
	for k in 5:
		var old := p
		for cut: Vector4 in cuts[id]:
			var normal := Vector3(cut.x,cut.y,cut.z)
			var gap := cut.w-normal.dot(p)
			# Round the transition to a flat contact patch over 1.4 mm.
			if k==0:
				shade=maxf(shade,1.-smoothstep(.00024,.0048,gap))
				var soft := clampf((.00155-gap)/.0028,.0,1.)
				p-=normal*(maxf(.0,-.00125-gap)+.0014*soft*soft)
			else:
				p-=normal*maxf(.0,.00015-gap)
		if cuff!=null:
			p=cuff.seat(p,.00036)
			if k==0:
				shade=maxf(shade,.85*(1.-smoothstep(.0004,.005,cuff.sample(p).w)))
		if p.distance_squared_to(old)<1.0e-14: break
	return Vector4(p.x,p.y,p.z,shade)


## Join four independent proximal rings to a single palm rim. First cut
## an edge on each facing side, then span the cut with two web triangles.
## Stitch the resulting contour to the wrist side by shortest diagonals.
static func seam(rim: PackedVector3Array, at: int, rings: PackedVector3Array,
		start: PackedInt32Array, reverse := false) -> PackedInt32Array:
	var n := rings.size() >> 2
	var edge := PackedInt32Array()
	var ids := PackedInt32Array()
	var triangles := PackedInt32Array()
	for i in 4:
		for k in n:
			ids.append(start[i]+(n-1-k if reverse else k))
			if i==0: edge.append(k)
	for i in 3:
		var best := INF
		var ix := 0
		var iy := 0
		for j in n:
			var a := i*n+j
			var b := i*n+(j+1)%n
			if not edge.has(a) or edge[(edge.find(a)+1)%edge.size()]!=b: continue
			for k in n:
				var c := (i+1)*n+k
				var d := (i+1)*n+(k+1)%n
				var cost := rings[a].distance_squared_to(rings[d])+rings[b].distance_squared_to(rings[c])
				if cost<best:
					best=cost
					ix=j
					iy=k
		var from := i*n+ix
		var to := (i+1)*n+iy
		var a1 := i*n+(ix+1)%n
		var b1 := (i+1)*n+(iy+1)%n
		triangles.append_array(PackedInt32Array([ids[from],ids[a1],ids[to],ids[from],ids[to],ids[b1]]))
		var slot := edge.find(from)+1
		for m in n:
			edge.insert(slot+m,(i+1)*n+(iy+m+1)%n)
	var first := 0
	for i in edge.size():
		if rim[0].distance_squared_to(rings[edge[i]])<rim[0].distance_squared_to(rings[edge[first]]):
			first=i
	var a := 0
	var b := 0
	while a<rim.size() or b<edge.size():
		var ia := a%rim.size()
		var ja := (a+1)%rim.size()
		var ib := edge[(first+b)%edge.size()]
		var jb := edge[(first+b+1)%edge.size()]
		if b==edge.size() or (a<rim.size() and
				rim[ja].distance_squared_to(rings[ib])<rim[ia].distance_squared_to(rings[jb])):
			triangles.append_array(PackedInt32Array([at+ia,ids[ib],at+ja]))
			a+=1
		else:
			triangles.append_array(PackedInt32Array([at+ia,ids[ib],ids[jb]]))
			b+=1
	return triangles
