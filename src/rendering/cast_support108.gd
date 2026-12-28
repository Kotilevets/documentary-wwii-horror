extends RefCounted
## Distances in metres, all axes in the moving palm frame. Each of the
## eight spans samples the actual rounded phalanx rather than the control
## polygon. Free and opposed fingers have independent release phases.
const MARKS := [.0,.55,.88,1.14,1.57,1.9,2.13,2.54,3.]
const COUNT := 9
const TOTAL := 45
var closed := PackedVector4Array()
var opened := PackedVector4Array()
var posed := PackedVector4Array()
var _pairs := PackedInt32Array()


func _init() -> void:
	closed.resize(TOTAL)
	opened.resize(TOTAL)
	posed.resize(TOTAL)


func record(id: int, loose: bool, rail: PackedVector3Array, along: PackedFloat32Array, r: float) -> void:
	var j := 4
	for k in COUNT:
		var t: float = MARKS[k]
		while along[j + 1] < t: j += 1
		var point := rail[j].lerp(rail[j+1],inverse_lerp(along[j],along[j+1],t))
		var hinge := minf(absf(t-1.),absf(t-2.))
		var radius := r*(1.008-.084*t+.081*(1.-smoothstep(.0,.244,hinge))+.022*sin(PI*t))
		radius *= 1.+.118*(1.-smoothstep(-.13,.53,t))
		var location := Vector4(point.x,point.y,point.z,radius)
		if loose: opened[id*COUNT+k]=location
		else: closed[id*COUNT+k]=location


func sample(phases: PackedFloat32Array) -> PackedVector4Array:
	for id in 5:
		var u := phases[id]
		for k in COUNT:
			var t: float=MARKS[k]
			var lead := smoothstep(.03,1.,t)*(.046-.095*smoothstep(1.23,2.88,t))
			var i := id*COUNT+k
			posed[i]=closed[i].lerp(opened[i],u+4.*u*(1.-u)*lead)
	return posed


# Weld the shading frames at the knuckles while retaining UV islands for
# the palm and the five digits. Search only once in the neutral mesh.
# Index pairs are reused in both morphs so a moving seam never changes
# neighbours. Glide the two skin layers towards their common tangent,
# leaving a small overlap so no crack opens in a fully splayed hand.
func join_skin(data: Array, first: bool) -> void:
	var chart: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	if first:
		_pairs.clear()
		var cells := {}
		for j in chart.size():
			var uv := chart[j]
			if uv.y<.5:
				if uv.x<.42: continue
				var key := Vector3i((p[j]*100.).floor())
				if not cells.has(key): cells[key]=[]
				cells[key].append(j)
			elif uv.x<=.4 and uv.x>=-.57:
				var origin := Vector3i((p[j]*100.-Vector3.ONE*.5).floor())
				var best := .009*.009
				var closest := -1
				for corner in 8:
					var key := origin+Vector3i(corner&1,(corner>>1)&1,corner>>2)
					if not cells.has(key): continue
					for i: int in cells[key]:
						var d := p[i].distance_squared_to(p[j])
						if d>=best or n[i].dot(n[j])<.02: continue
						closest=i
						best=d
				if closest>=0:
					_pairs.append(j)
					_pairs.append(closest)
	var offsets := PackedVector3Array()
	var blend := PackedVector3Array()
	var total := PackedFloat32Array()
	var affected := PackedInt32Array()
	var count := 0
	while count<p.size() and chart[count].y<.5: count+=1
	offsets.resize(count)
	blend.resize(count)
	total.resize(count)
	for j in range(0,_pairs.size(),2):
		var a := _pairs[j]
		var b := _pairs[j+1]
		var depth := p[b]-p[a]
		var amount := (1.-smoothstep(.001,.009,depth.length()))*smoothstep(-.12,.47,n[a].dot(n[b]))
		amount *= 1.-smoothstep(.04,.41,chart[a].x)
		if amount<=.0: continue
		var common := (n[a]+n[b]).normalized()
		var correction := common*clampf(depth.dot(common)*.34,-.00094,.00094)
		correction *= 1.-smoothstep(-.19,.13,chart[a].x)
		if total[b]==.0: affected.append(b)
		total[b]+=amount
		blend[b]+=(common-n[b])*amount
		offsets[b]-=correction*amount
		p[a]+=correction*amount
		n[a]=n[a].lerp(common,amount).normalized()
	for b in affected:
		var scale := 1./maxf(1.,total[b])
		p[b]+=offsets[b]*scale
		n[b]=(n[b]+blend[b]*scale).normalized()
	data[Mesh.ARRAY_VERTEX]=p
	data[Mesh.ARRAY_NORMAL]=n


## Feed-forward approximation of the wrist's lag on a smooth stroke.
## The first term follows speed, the second releases stored deflection
## during braking. Both vanish with zero slope at the two constraints.
## Independent of call order, including a reverse seek and a paused shot.
static func trail(u: float, weight := .0, direction := 1.) -> float:
	var t := clampf(u,.0,1.)
	var velocity := 4.*t*(1.-t)
	var lag := lerpf(.043,.013,clampf(weight,.0,1.))
	return velocity*velocity*lag*(1.24*(t-.5)-direction)
