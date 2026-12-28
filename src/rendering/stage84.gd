extends RefCounted
## The two sides of the chest have separate moving shoulder sockets.
## Forearms still terminate at the authored contact on the held object.

const Air := preload("res://src/rendering/stage103.gd")
const Shoulder := preload("res://src/rendering/shoulders102.gd")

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
	# A rolled shirt can stop well above the elbow. Conversely, the
	# orchard shirt has a full elbow cap and is longer than some legs.
	var tip := float(rows.back()[1])
	var cap := float(rows.front()[0])<-.036 and float(rows.front()[1])<.24*widest
	if cap and span<.46 and ((tip>.68*widest and span>.217) or (tip<.032 and span>.36)):
		return Region84.UPPER
	if span>.448 or float(rows.front()[0])>.012:
		return Region84.LEG
	if tip<.032 and span>.25 and (span>.36 or widest<.06):
		return Region84.UPPER
	if span>.243 and widest<.081:
		return Region84.FOREARM
	return Region84.OTHER


static func fit(kind: Region84, p: Vector3, h: float, x: float, z: float, face: float, size := 1.) -> Vector3:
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
		# Follow the trapezius from the neck to the acromion. The
		# clavicle turns slightly forward before the sleeve seam.
		var lateral := smoothstep(.28,.94,side)
		var collar := .869+.038*lateral-.016*sin(PI*lateral)
		var ridge := _pad(h,collar,.054)-.53*_pad(h,collar+.052,.044)
		var weight := smoothstep(.14,.44,side)*size
		# The upper rib cage tapers towards the axilla. Finish the
		# costal arch above the belt, with less projection at centre.
		var arch := _pad(h,.672-.068*side,.114)
		p.x *= 1.+.017*arch*side+.012*armhole*blades
		p.z += face*weight*(.0038*arch*chest-.0024*ribs*rear*blades)
		p.y += size*slope*(.011*blades-.013*side*side)
		p.z += face*weight*(.006*ridge*chest-.004*rear*_pad(h,.897,.079)*blades)
		p.z += face*(.0055*chest*ribs*blades-.009*blades*armhole*rear+.0042*rear*waist)
		p.z += face*.0033*rear*_pad(x,0.,.147)*ribs
	elif kind!=Region84.OTHER:
		var fade := smoothstep(0.,.16,h)*(1.-smoothstep(.80,1.,h))
		var width := .0
		var deep := .0
		if kind==Region84.UPPER:
			# Softer sleeve cap over the deltoid. Small hollow between
			# biceps and triceps, taper in the crook of the elbow.
			# The upper sleeve is spun around its axis by the elbow
			# solver. Keep the cap convex at any roll, then taper at
			# the insertion on the humerus, clear of the bent joint.
			var cap := _pad(h,.219,.196)
			var insertion := _pad(h,.455,.155)
			var top := _pad(h,.143,.124)
			width = .058*cap-.036*top-.066*insertion-.081*_pad(h,.661,.17)
			deep = .049*cap-.024*top-.051*insertion+.032*_pad(h,.52,.16)-.066*_pad(h,.77,.13)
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


static func bind_jacket(rig: Node3D, jacket: MeshInstance3D) -> void:
	# Sleeves, hands and props may use the same ShaderMaterial as the
	# jacket. Only this draw receives the two moving shoulder fields.
	rig.set_meta(&"_stage_jacket102",jacket)


static func socket(chest: Transform3D, rest: Vector3, wrist: Vector3,
		reach: float, front := 1., rig: Node3D = null, center := .0) -> Vector3:
	# Solve in the chest's moving frame before the elbow. The fisherman
	# faces -Z, while the seated and standing actors normally face +Z.
	var local := chest.affine_inverse()*wrist-rest
	var axis := Vector3(1.,1.,-front)
	var scale := reach/.62
	var side := signf(rest.x-center)
	var extension := smoothstep(.776,1.067,local.length()/reach)
	var shift := axis*Shoulder.reach(side,axis*local,scale)
	shift += Vector3(-side*.005,-.003,front*.003)*scale
	shift += local.normalized()*(.021*extension*scale)
	if rig and rig.has_meta(&"_air103"):
		var air: Vector2 = rig.get_meta(&"_air103")
		shift += Vector3(.0026*side,.0032,.0014*front)*air.x*scale
	shift = shift.limit_length(.049*scale)
	if rig and rig.has_meta(&"_stage_jacket102") and not rig.has_meta(&"_canvas103"):
		var jacket := rig.get_meta(&"_stage_jacket102") as MeshInstance3D
		var key := &"left102" if side<0. else &"right102"
		jacket.set_instance_shader_parameter(key,Vector4(shift.x,shift.y,shift.z,rest.y))
		jacket.set_instance_shader_parameter(&"frame102",Vector2(center,absf(rest.x-center)))
	return chest*(rest+shift)


const Knuckles := preload("res://src/rendering/knuckle108.gd")
const Finger := preload("res://src/rendering/phalanges92.gd")


## Continuous skin over the authored proximal, middle and terminal
## phalanx centre lines. Transport the dorsal direction around each bend.
## A single ring spans the bend so there is no sphere at the two joints.
static func digit(surface: SurfaceTool, first: int, path: Array, radius: float,
		dorsal: Vector3, skin: Color, fine: bool, digit_id := 0, across := 1.,
		support: RefCounted = null, join: RefCounted = null) -> int:
	var count := Finger.FINE_SIDES if fine else Finger.LOW_SIDES
	if join!=null:
		if digit_id<5: join.starts.append(first)
	elif support!=null:
		path=path.duplicate()
		for k in 4:
			path[k]=support.seat(path[k],radius*(.86-.089*k))
	var curve := Finger.new(PackedVector3Array(path),radius,dorsal,fine)
	var sections := Finger.sections(fine,digit_id==5,false,false)
	# Opposing pads broaden inside a folded hand. Estimate the fold at
	# each hinge from the actual pose, including the small roadside hands.
	var bends := Vector2.ZERO
	for h in 2:
		var incoming: Vector3 = path[h].direction_to(path[h+1])
		var outgoing: Vector3 = path[h+1].direction_to(path[h+2])
		bends[h] = smoothstep(.026,.68,1.-incoming.dot(outgoing))
	for j in curve.phase.size():
		var t := curve.phase[j]
		var flex105 := bends.x*_pad(t,1.,.51)+bends.y*_pad(t,2.,.41)
		for i in count:
			var a := TAU*i/count
			var x := sin(a)
			var z := cos(a)
			var shape: Vector4 = sections[j*count+i]
			var nail := shape.z>.5
			if not nail and flex105>.0:
				# Compress the inner surface and roll a little tissue out
				# to the sides. Keep the centreline and nail plate intact.
				var fold105 := flex105*maxf(.0,-z)
				shape.x *= 1.+.098*fold105
				shape.y *= 1.-.094*fold105+.027*flex105*maxf(.0,z)
				shape.w += .028*fold105
			if join!=null and not nail:
				if digit_id==5:
					var root := 1.-smoothstep(.04,1.28,t)
					shape.x*=1.+.22*root
					shape.y*=1.+root*(.16-.095*z)
					shape.w+=.039*_pad(t,.81,.21)*maxf(.0,-z)
				else:
					var crown := _pad(t,.053,.51)
					shape.y+=crown*maxf(.0,z)*(.052+.136*bends.x)
					shape.x*=1.+.042*crown
			var gain := .96+.057*z-shape.w
			if nail:
				gain = 1.21 if t>=2.96 else 1.115
			var tone := Color(skin.r*gain,skin.g*gain,skin.b*gain,skin.a)
			if nail:
				tone.g*=1.11
				tone.b*=1.17
			var point := curve.points[j]+curve.offset(j,shape,radius)
			if join!=null:
				var patch: Vector4=join.fit(point,digit_id-1,support)
				point=Vector3(patch.x,patch.y,patch.z)
				if j==0 and digit_id<5: join.roots.append(point)
				var ao := patch.w*(.14+.09*(1.-smoothstep(.0,.97,t)))
				tone=Color(tone.r*(1.-ao*.81),tone.g*(1.-ao),tone.b*(1.-ao),skin.a)
			elif support!=null:
				point=support.seat(point,.00035)
			surface.set_color(tone)
			if digit_id>0:
				surface.set_uv(Vector2(across*x,z))
				surface.set_uv2(Vector2(t,digit_id))
			surface.add_vertex(point)
			if j>0:
				var u := first+(j-1)*count+i
				var v := first+(j-1)*count+(i+1)%count
				for idx: int in [u,u+count,v,v,u+count,v+count]:
					surface.add_index(idx)
	var row := curve.phase.size()
	# With a stitched palm only the thumb needs a proximal cap.
	for i in range(1,count-1):
		var back := first+(row-1)*count
		if join==null or digit_id==5:
			for idx: int in [first,first+i,first+i+1]: surface.add_index(idx)
		for idx: int in [back,back+i+1,back+i]: surface.add_index(idx)
	surface.set_color(skin)
	if digit_id>0:
		surface.set_uv(Vector2.ZERO)
		surface.set_uv2(Vector2.ZERO)
	return row*count


static func posed_hand108(surface: SurfaceTool, first: int, paths: Array, widths: PackedFloat32Array,
		back: Vector3, thumb: Vector3, skin: Color, fine: bool, side: float,
		support: RefCounted, join: Knuckles) -> int:
	var cursor := first
	for i in 5:
		cursor+=digit(surface,cursor,paths[i],widths[i],thumb if i==4 else back,
				skin,fine,i+1,-side,support,join)
	return cursor-first


static func seat108(paths: Array, widths: PackedFloat32Array, support: RefCounted) -> Knuckles:
	if support!=null:
		for i in 5:
			for k in 4:
				paths[i][k]=support.seat(paths[i][k],widths[i]*(.86-.089*k))
	return Knuckles.new(paths,widths)
