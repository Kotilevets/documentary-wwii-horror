extends RefCounted
## Broad garment panels in the staged sequences. Cross sections are
## [height, half width, half depth, depth offset] in the bone's local space.
## Keep the authored fit, including the mother's seated lap. Centre fronts,
## the first and last rings and the cloth under buttons stay close to it.
## UV2.x crosses the two side seams, UV2.y starts at the hem, in millimetres.
## Other surfaces in the very same draw use (0,0).
const Body := preload("res://src/rendering/stage84.gd")
const Bend := preload("res://src/rendering/joints85.gd")

static func sew(surface: SurfaceTool, first: int, rows: Array, tint: Color,
		ease: float, steps: int, frame: Transform3D, fine: bool, quilted := false,
		front := 1.) -> int:
	# Never refit hair, bare forearms, leather straps, studs or rolled cords.
	if ease < .24 or rows.size() < 3 or steps < 16:
		return 0
	var low := float(rows.front()[0])
	var height := float(rows.back()[0])-low
	if height < .125:
		return 0
	var widest := .0
	for row: Array in rows:
		widest = maxf(widest, row[1])
	if widest < .036:
		return 0
	var torso := widest > .115
	var shape := Body.panel(rows,height,widest)
	var build := clampf(widest/.208,.58,1.2)
	var count := steps if fine else maxi(12, roundi(.65*steps))
	if quilted:
		# Four vertices per channel, including the compressed stitch line.
		count = (28 if torso else 12)*(4 if fine else 2)
	# Split long stretches. Do not copy closely spaced sections around cuffs.
	var interval := .017 if fine else .048
	var phase := 19.7*tint.r + 11.6*tint.b + 13.1*height
	var cursor := first
	for j in rows.size():
		var a: Array = rows[maxi(0,j-1)]
		var b: Array = rows[j]
		var divisions := maxi(1, ceili(absf(b[0]-a[0])/interval))
		for k in range(1,divisions+1):
			var t := float(k)/divisions
			var y := lerpf(a[0], b[0], t)
			var width := lerpf(a[1], b[1], t)
			var depth := lerpf(a[2], b[2], t)
			var offset := lerpf(a[3], b[3], t)
			var h := clampf((y-low)/height, .0, 1.)
			var soft := smoothstep(.0,.067,h)*(1.-smoothstep(.88,1.,h))
			var room := soft*ease*clampf(minf(width,depth)*18.,.0,1.)
			for i in count:
				var angle := TAU*i/count
				var x := sin(angle)
				var z := cos(angle)
				var side := absf(x)
				var relief := .0
				if torso:
					# The hanging folds taper away towards the shoulder.
					# Two oblique creases fan up from the gathered waist.
					var hanging := sin(13.*angle + 1.65*h + phase) + .62*cos(7.*angle - 2.4*h)
					var line := h - .195*side + .025*sin(4.*angle+phase) - .036*x
					var pull := _crease(line-.277, .041) - .78*_crease(line-.413, .032)
					var arm := _crease(h+.14*side-.862+.059*x, .038)
					relief = (.0032*hanging*(1.-smoothstep(.22,.91,h))+.0064*pull-.0048*arm)
					relief *= .23+.77*smoothstep(.07,.67,side)
				else:
					# Compression against the inside of a bent sleeve or knee.
					var turn := .075*x+.047*z+.021*sin(3.*angle+phase)
					var elbow := _crease(h-.721-turn,.057)-.92*_crease(h-.858+turn*.54,.047)
					var under := _crease(h-.178+turn,.053)-.79*_crease(h-.315-turn,.043)
					relief = .0045*(elbow+under)+.0018*sin(7.*angle+phase+4.3*h)
				relief *= room
				var channel := .0
				if quilted:
					channel = .5+.5*cos((28 if torso else 12)*angle+.19*sin(h*11.+angle*2.))
					relief += room*(.0028-.0052*channel)
				var hem := .0021*room*sin(5.*angle+3.1*h+phase)
				var p := Vector3((width+relief)*x, y+hem, offset+(depth+relief)*z)
				p = Body.fit(shape,p,h,x,z,front,build)
				# Baked occlusion in folds also works in the low lighting path.
				var gain := clampf(1.+23.*relief-.19*channel,.62,1.14)
				surface.set_color(Color(tint.r*gain,tint.g*gain,tint.b*gain,tint.a))
				surface.set_uv2(Vector2(1000.*depth*z,1.+1000.*(y-low)))
				surface.add_vertex(frame*p)
				if j>0:
					var u := cursor-count+i
					var v := cursor-count+(i+1)%count
					surface.add_index(u)
					surface.add_index(u+count)
					surface.add_index(v)
					surface.add_index(v)
					surface.add_index(u+count)
					surface.add_index(v+count)
			cursor += count
	surface.set_uv2(Vector2.ZERO)
	surface.set_color(tint)
	return cursor-first


static func _crease(distance: float, width: float) -> float:
	var d := distance/width
	return 1./(1.+d*d)-.68/(1.+(d-1.42)*(d-1.42))


## A slightly bowed rectangle, joined to the current draw. The caller
## supplies two ends of the bottom edge and the corresponding top edge.
static func panel(surface: SurfaceTool, first: int, a: Vector3, b: Vector3,
		c: Vector3, d: Vector3, tint: Color, bow: Vector2, fine: bool) -> int:
	var nx := 10 if fine else 5
	var ny := 10 if fine else 5
	var length := .5*(a.distance_to(c)+b.distance_to(d))
	surface.set_color(tint)
	for j in ny+1:
		var t := float(j)/ny
		var left := a.lerp(c,t)
		var right := b.lerp(d,t)
		for i in nx+1:
			var u := float(i)/nx
			var p := left.lerp(right,u)
			p.z += 4.*(bow.x*u*(1.-u)+bow.y*t*(1.-t))
			surface.set_uv2(Vector2(1000.*minf(u,1.-u)*left.distance_to(right)-3.,1.+1000.*length*t))
			surface.add_vertex(p)
			if i>0 and j>0:
				var k := first+j*(nx+1)+i
				for idx: int in [k-nx-2,k-1,k-nx-1,k-nx-1,k-1,k]:
					surface.add_index(idx)
	surface.set_uv2(Vector2.ZERO)
	return (nx+1)*(ny+1)
