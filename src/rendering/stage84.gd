extends RefCounted
## The two sides of the chest have separate moving shoulder sockets.
## Forearms still terminate at the authored contact on the held object.

enum Region84 { OTHER, TRUNK, UPPER, FOREARM, THIGH, LEG, TROUSER }


static func panel(rows: Array, span: float, widest: float) -> Region84:
	# The older templates have a consistent order. Isolate the long
	# panels and leave the custom hems, boots, blankets and lap untouched.
	if widest>.115:
		if span>.30 and float(rows.back()[1])<widest*.68:
			return Region84.TRUNK
		return Region84.OTHER
	if span<.185:
		return Region84.OTHER
	if span>.627:
		return Region84.TROUSER
	if widest>=.091 and span>.448:
		return Region84.THIGH
	if span>.448 or float(rows.front()[0])>.012:
		return Region84.LEG
	var large_end := float(rows.back()[1])<.032
	if large_end and span>.25 and (span>.36 or widest<.06):
		return Region84.UPPER
	if span>.243 and widest<.081:
		return Region84.FOREARM
	return Region84.OTHER


static func fit(kind: Region84, p: Vector3, h: float, x: float, z: float, face: float) -> Vector3:
	# A front opening must still meet its buttons. Move the sides and
	# shoulder blades independently of that narrow strip of fabric.
	if kind==Region84.TRUNK:
		var ribs := _pad(h,.721,.22)
		var waist := _pad(h,.437,.14)
		var armhole := _pad(h,.806,.104)
		var slope := smoothstep(.806,.954,h)*(1.-smoothstep(.963,1.,h))
		var side := absf(x)
		var rear := maxf(-face*z,0.)
		var chest := maxf(face*z,0.)
		var blades := _pad(side,.54,.32)
		p.x *= 1.+(.018*ribs-.042*waist-.041*armhole+.024*slope)*side
		p.y -= .0128*side*side*slope
		p.z += face*(.0055*chest*ribs*blades-.009*blades*armhole*rear+.0042*rear*waist)
		p.z += face*.0033*rear*_pad(x,0.,.147)*ribs
	elif kind!=Region84.OTHER:
		var fade := smoothstep(0.,.16,h)*(1.-smoothstep(.80,1.,h))
		var width := .0
		var deep := .0
		if kind==Region84.UPPER:
			# Softer sleeve cap over the deltoid. Small hollow between
			# biceps and triceps, taper in the crook of the elbow.
			width = -.128*_pad(h,.177,.196)-.081*_pad(h,.661,.17)
			deep = -.067*_pad(h,.21,.23)+.032*_pad(h,.489,.16)-.066*_pad(h,.77,.13)
		elif kind==Region84.FOREARM:
			width = .011*_pad(h,.35,.15)-.099*_pad(h,.669,.18)
			deep = .041*_pad(h,.39,.188)-.073*_pad(h,.69,.19)
		elif kind==Region84.THIGH:
			width = .045*_pad(h,.29,.26)-.053*_pad(h,.75,.22)
			deep = .036*_pad(h,.34,.21)-.041*_pad(h,.70,.14)
		elif kind==Region84.LEG:
			width = .037*_pad(h,.43,.186)-.079*_pad(h,.727,.172)
			deep = .066*_pad(h,.432,.188)-.09*_pad(h,.716,.17)
		else:
			# One-piece leg on the standing actors, from hem to hip.
			width = .058*_pad(h,.212,.12)-.066*_pad(h,.414,.11)+.038*_pad(h,.805,.17)
			deep = .072*_pad(h,.198,.133)-.056*_pad(h,.444,.088)+.028*_pad(h,.73,.146)
			p.z += fade*(.006*_pad(h,.46,.104)-.006*_pad(h,.203,.156))
		p.x *= 1.+fade*width
		p.z *= 1.+fade*deep
	return p


static func _pad(x: float, center: float, radius: float) -> float:
	var u := (x-center)/radius
	var a := maxf(0.,1.-u*u)
	return a*a


static func socket(chest: Transform3D, rest: Vector3, wrist: Vector3,
		reach: float, front := 1.) -> Vector3:
	# Protract the shoulder blade on a reach. Leave the far end of
	# the chain under the control of the rod, parcel, pencil or apple.
	var local := chest.affine_inverse()*wrist-rest
	var ratio := local.length()/reach
	var advance := smoothstep(.27,.91,front*local.z/reach)
	var high := smoothstep(-.5,.4,local.y/reach)
	var extension := smoothstep(.776,1.067,ratio)
	var scale := reach/.615
	var shoulder := rest
	shoulder.x -= signf(rest.x)*scale*(.007+.012*advance)
	shoulder.y += scale*(-.004+.008*high+.007*extension)
	shoulder.z += front*scale*(.004+.014*advance)
	shoulder += local.normalized()*(.022*extension*scale)
	return chest*shoulder


const Finger := preload("res://src/rendering/phalanges92.gd")


## Continuous skin over the authored proximal, middle and terminal
## phalanx centre lines. Transport the dorsal direction around each bend.
## A single ring spans the bend so there is no sphere at the two joints.
static func digit(surface: SurfaceTool, first: int, path: Array, radius: float,
		dorsal: Vector3, skin: Color, fine: bool, digit_id := 0, across := 1.) -> int:
	var count := Finger.FINE_SIDES if fine else Finger.LOW_SIDES
	var curve := Finger.new(PackedVector3Array(path),radius,dorsal,fine)
	var sections := Finger.sections(fine,digit_id==5,false,false)
	for j in curve.phase.size():
		var t := curve.phase[j]
		for i in count:
			var a := TAU*i/count
			var x := sin(a)
			var z := cos(a)
			var shape := sections[j*count+i]
			var nail := shape.z>.5
			var gain := .96+.057*z-shape.w
			if nail:
				gain = 1.21 if t>=2.96 else 1.115
			var tone := Color(skin.r*gain,skin.g*gain,skin.b*gain,skin.a)
			if nail:
				tone.g*=1.11
				tone.b*=1.17
			surface.set_color(tone)
			if digit_id>0:
				surface.set_uv(Vector2(across*x,z))
				surface.set_uv2(Vector2(t,digit_id))
			surface.add_vertex(curve.points[j]+curve.offset(j,shape,radius))
			if j>0:
				var u := first+(j-1)*count+i
				var v := first+(j-1)*count+(i+1)%count
				for idx: int in [u,u+count,v,v,u+count,v+count]:
					surface.add_index(idx)
	var row := curve.phase.size()
	# Cap both small ends, also when a finger lies across another hand.
	for i in range(1,count-1):
		var back := first+(row-1)*count
		for idx: int in [first,first+i,first+i+1,back,back+i+1,back+i]:
			surface.add_index(idx)
	surface.set_color(skin)
	if digit_id>0:
		surface.set_uv(Vector2.ZERO)
		surface.set_uv2(Vector2.ZERO)
	return row*count
