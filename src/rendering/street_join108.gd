extends RefCounted
## A shared distal edge for four fingers and a separate opening on the
## thumb side. Keep two sets of UVs on each seam, but exactly the same
## positions, normals and wrist transform. Coordinates are in metres.
var rim := PackedVector3Array()
var edges: Array[PackedVector3Array] = []
var roots: Array[PackedVector3Array] = []
var hole := Rect2i()
var count: int
var palm_count: int
var flank: int


func _init(fine: bool, side: float) -> void:
	count=20 if fine else 8
	flank=4 if fine else 2
	# Each common side removes two runs from the outer perimeter.
	palm_count=4*count-6*flank
	var middle := palm_count*3/4 if side>.0 else palm_count/4
	var width := 8 if fine else 2
	middle-=int(side)*(2 if fine else 1)
	hole=Rect2i(middle-width/2,5,width,2)
	for i in 5:
		var line := PackedVector3Array()
		line.resize(count+1)
		edges.append(line)
		roots.append(line.duplicate())


# Traverse the hole in the same orientation as the annular finger mesh.
func corner(k: int, side: float) -> Vector2i:
	var w := hole.size.x
	var i := posmod(k+(1 if side>.0 else 1+count/2),count)
	if i<=2: return Vector2i(hole.end.x,hole.position.y+i)
	if i<=2+w: return Vector2i(hole.end.x-(i-2),hole.end.y)
	if i<=4+w: return Vector2i(hole.position.x,hole.end.y-(i-2-w))
	return Vector2i(hole.position.x+i-4-w,hole.position.y)


# Match the depth of the saddle across adjacent rays. The skin at the
# sides grows farther into the web than along the knuckle.
func boundary(grid: Array, side: float, curves: Array, project: Callable) -> void:
	var a := (count-2*flank)/4
	var b := a+flank
	var shell := PackedVector3Array()
	for col in 4:
		var id := col if side>.0 else 3-col
		var curve=curves[id]
		var line := edges[id]
		var normal := roots[id]
		var centre: Vector3=curve.points[1]
		for k in count:
			var u := TAU*k/count
			var x := sin(u)
			var z := cos(u)
			var v := Vector3(x*.0097,-.004+.005*x*x,z*.0114)
			var p := centre+v
			if (k>=a and k<=b and col<3) or (k>=count-b and k<=count-a and col>0):
				var step := 1 if x>.0 else -1
				var next := id+int(side)*step
				var mid: Vector3=centre.lerp(curves[next].points[1],.5)
				var h := z/cos(TAU*a/count)
				mid.y=minf(centre.y,curves[next].points[1].y)
				p=mid+Vector3(.0,-.0004-.0027*h*h,.0079*h)
				normal[k]=Vector3(.0,.85,h).normalized()
			else:
				normal[k]=Vector3(.74*x,.28,z).normalized()
			line[k]=project.call(p)
		line[count]=line[0]
		normal[count]=normal[0]
		edges[id]=line
		roots[id]=normal
	# Start at the midline, proceeding around the little or index side.
	for col in [2,3,2,1,0,1]:
		var id: int=col if side>.0 else 3-col
		var back := shell.size()<2*a+1 or shell.size()==palm_count-2*a
		var first := -a if back else b
		var span := 2*a
		if col==3: span=count-flank
		if col==0: span=count-flank
		for k in span:
			shell.append(edges[id][posmod(first+k,count)])
	rim=shell
	rim.append(shell[0])
	# Set the vertex normals explicitly on both copies of each seam.
	for k in count:
		var cell := corner(k,side)
		var row: PackedVector3Array=grid[cell.y]
		edges[4][k]=row[cell.x]
		var across := row[cell.x+1]-row[cell.x-1]
		var along: Vector3=grid[cell.y+1][cell.x]-grid[cell.y-1][cell.x]
		roots[4][k]=across.cross(along).normalized()
	edges[4][count]=edges[4][0]
	roots[4][count]=roots[4][0]


func rim_normals(side: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	var a := (count-2*flank)/4
	for col in [2,3,2,1,0,1]:
		var id: int=col if side>.0 else 3-col
		var first := -a if result.size()<2*a+1 or result.size()==palm_count-2*a else a+flank
		var span := count-flank if col==3 or col==0 else 2*a
		for k in span:
			result.append(roots[id][posmod(first+k,count)])
	result.append(result[0])
	return result


# Clip towards the weighted bisector of the two axes. The thumb can
# oppose any of the four rays. Test whole segments, including the ends.
static func separate(p: Vector3, centre: Vector3, i: int, t: float,
		axes: PackedVector4Array, front: Vector3) -> Vector4:
	var occlusion := .0
	var engage := smoothstep(-.05,.46,t)
	var size := axes[4*i].w
	for other in 5:
		if i==other or (i<4 and other<4 and absi(i-other)>1): continue
		var origin := axes[other*4]
		var nearest := 1.
		var q := Vector3.ZERO
		for j in 3:
			var left := axes[other*4+j]
			var right := axes[other*4+j+1]
			if j==2: right+=.36*(right-left)
			var sample := Geometry3D.get_closest_point_to_segment(centre,
					Vector3(left.x,left.y,left.z),Vector3(right.x,right.y,right.z))
			var d2 := centre.distance_squared_to(sample)
			if d2<nearest:
				q=sample
				nearest=d2
		if nearest>.00186 or nearest<.00000001: continue
		var d := sqrt(nearest)
		var axis := (q-centre)/d
		var height := (p-centre).dot(axis)
		var limit := d*size/(size+origin.w)-.00038
		var distance := d-height-origin.w*.925
		var face := smoothstep(-.17,.73,front.dot(axis))
		occlusion=maxf(occlusion,face*(1.-smoothstep(.0,.014,distance)))
		p-=axis*maxf(.0,height-limit)*engage
	return Vector4(p.x,p.y,p.z,occlusion*engage)
