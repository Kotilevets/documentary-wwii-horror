extends RefCounted
## Local hand coordinates in metres. +Y follows the middle metacarpal,
## +Z points out of the back of the hand. Rings share the skin's indices.
const Panels := preload("res://src/rendering/cloth83.gd")
const Join := preload("res://src/rendering/street_join108.gd")
const Finger := preload("res://src/rendering/phalanges92.gd")
enum Form { LOOSE, COVER, STOCK, BUNDLE, REACH, BREAD, CUP, PAPER, HUSH, CLASP }
const LENGTH := [.073,.080,.073,.058]
const START := [.027,.029,.026,.019]
const BOOK := Vector3(.134,.252,-.167)
const BREAD_SIZE := Vector3(.058,.034,.087)
# Body of the sheet is 1.4 mm thick, the print stands 2 mm above
# its centre plane. The older boy is scaled to .928 in the street.
const PAPER_CLEARANCE := .0212-.00213/.928


# The adult reaches from the end of the slice. The child's hands approach
# the underside on opposite sides, keeping the thumbs outside the crust.
static func loaf(child: bool, side: float) -> Transform3D:
	if not child:
		# Approach the upper corner diagonally. This leaves the lower
		# side clear for the child's index when all three hands meet.
		var adult := Basis(Vector3.RIGHT,.38)*Basis(Vector3.UP,Vector3.RIGHT,Vector3.FORWARD)
		return Transform3D(adult,Vector3(-.017,.045,-.068))
	var back := Vector3(.0,-.8,side*.6)
	var axis := Vector3.RIGHT
	var at := Vector3(-.038,-.043,-.043) if side<.0 else Vector3(-.035,-.036,.05)
	return Transform3D(Basis(axis.cross(back),axis,back),at)


static func _crust(p: Vector3, side: float, child: bool, clearance: float) -> Vector3:
	var grip := loaf(child,side)
	var size := .756 if child else .975
	var q := (grip*(p*size))/BREAD_SIZE
	# L3 surface, matching the rounded corners of the visible crust. The
	# first pass lifts the axes of the finger rings by their radii so the
	# second pass only presses the soft pads against the slice.
	var d := pow(pow(absf(q.x),3.)+pow(absf(q.y),3.)+pow(absf(q.z),3.),1./3.)
	var gradient := (q*q/BREAD_SIZE)/maxf(d*d,.0001)
	var margin := 1.005+clearance*size*gradient.length()
	if d<margin:
		return (grip.affine_inverse()*(q*(margin/maxf(d,.001))*BREAD_SIZE))/size
	return p


static func frame(form: int, side: float) -> Transform3D:
	if form==Form.COVER:
		var cover := Transform3D(Basis.from_euler(Vector3(.19,.0,-.214)),BOOK)
		var d := Vector3(-.905,-.425,.0).normalized()
		return cover*Transform3D(Basis(d.cross(Vector3.FORWARD),d,Vector3.FORWARD),Vector3(.028,-.033,-.047))
	if form==Form.STOCK:
		var a := Vector3(-.52,-.184,.057)
		var b := Vector3(.596,.26,.046)
		var stock := a.lerp(b,.286 if side<.0 else .646)
		var axis := b.direction_to(a)
		var up := Vector3.FORWARD.cross(axis).normalized()
		var front := axis.cross(up)
		return Transform3D(Basis(axis,up,front),stock-up*.026+front*.041)
	if form==Form.BUNDLE:
		var normal := Vector3(side*.43,-.35,-.84).normalized()
		var d := Vector3(-side,.19,.0).slide(normal).normalized()
		return Transform3D(Basis(d.cross(normal),d,normal),Vector3(.137*side,-.068,-.126))
	if form==Form.LOOSE or form==Form.CLASP:
		return Transform3D(Basis(Vector3.BACK*side,Vector3.DOWN,Vector3.RIGHT*side),Vector3.DOWN*.293)
	return Transform3D.IDENTITY


# Use the contact angle for the transition from side to shoulder. A test
# against Z alone could switch radii after projection, leaving a 3 mm step.
static func _stock_radius(hit: Vector2) -> float:
	return .026+.003*smoothstep(.43,.79,absf(hit.normalized().y))


# Match the paper label and raised strips on the teacher's book. The
# four-millimetre shoulder outside each strip carries the adjoining
# triangle, including when a low-detail edge crosses the printed line.
static func _cover_floor(p: Vector3) -> float:
	var d := Vector2(-.905,-.425).normalized()
	var q := Vector2(.028,-.033)+d*p.y+Vector2(-d.y,d.x)*p.x
	var edge := maxf(absf(q.x)-.0405,absf(q.y-.045)-.021)
	var label := 1.-smoothstep(.0,.004,edge)
	var ink := 1.-smoothstep(.0,.004,maxf(absf(q.x)-.0305,absf(q.y-.045)-.010))
	return -.03358+.00185*label+.00150*ink


static func _pail_floor(p: Vector3, side: float) -> float:
	var h := .057+p.y
	var body := .094+.015*clampf(h/.119,.0,1.)
	# Circular cross-section, rolled lip and the sloped wire from _bowl.
	# Facing the handle, the two grips encounter opposite arcs.
	var rim := .113*smoothstep(.101,.119,h)
	var radius := maxf(body,rim)
	var wall := sqrt(maxf(.0,radius*radius-p.x*p.x))
	var front := side*p.x
	var u := clampf(front/.131,.0,1.)
	var socket := .113*sqrt(1.-u*u)+.006
	socket *= smoothstep(-.012,-.006,front)*(1.-smoothstep(.006,.012,absf(h-.082+.064*u)))
	return maxf(wall,socket)-.126-.091*smoothstep(.129,.160,h)


# Local separation in metres. Convert implicit surface values to lengths
# using the gradient, including actor scale in the shared loaf frame.
static func gap(p: Vector3, form: int, side: float, child: bool) -> float:
	match form:
		Form.COVER: return p.z-_cover_floor(p)
		Form.STOCK:
			var hit := Vector2(p.y-.026,p.z+.041)
			return hit.length()-_stock_radius(hit)
		Form.BUNDLE:
			var q := (Basis.from_euler(Vector3(.0,.104,-.148)).transposed()*(frame(form,side)*p))/Vector3(.236,.147,.154)
			return (q.length()-1.)/maxf(.001,(q.normalized()/Vector3(.236,.147,.154)).length())
		Form.PAPER: return p.z+PAPER_CLEARANCE
		Form.BREAD:
			var scale := .756 if child else .975
			var q := ((loaf(child,side)*(p*scale))/BREAD_SIZE).abs()
			var d := pow(q.dot(q*q),1./3.)
			return (d-1.005)*d*d/maxf(.001,(q*q/BREAD_SIZE).length()*scale)
		Form.CUP: return p.z-_pail_floor(p,side)
	return 1.


static func _contact(p: Vector3, form: int, side: float, child := false) -> Vector3:
	if form==Form.COVER:
		p.z = maxf(p.z,_cover_floor(p))
	elif form==Form.STOCK:
		var d := p.y-.026
		var hit := Vector2(d,p.z+.041)
		var radius := _stock_radius(hit)
		if hit.length()<radius:
			hit = (hit.normalized() if hit.length_squared()>.0 else Vector2.RIGHT)*radius
			p.y = hit.x+.026
			p.z = hit.y-.041
	elif form==Form.BUNDLE:
		var wrap := Basis.from_euler(Vector3(.0,.104,-.148))
		var size := Vector3(.236,.147,.154)
		var hand := frame(form,side)
		var u := (wrap.transposed()*(hand*p))/size
		if u.length()<1.:
			p=hand.affine_inverse()*(wrap*(u.normalized()*size))
	elif form==Form.PAPER:
		p.z=maxf(p.z,-PAPER_CLEARANCE)
	elif form==Form.BREAD:
		p=_crust(p,side,child,.0)
	elif form==Form.CUP:
		p.z=maxf(p.z,_pail_floor(p,side))
	return p


# In a monochrome hand R carries the actual pigment. Store self-occlusion
# and the signed rebound distance independently of the opening animation.
# Hands continuously holding a rigid object use the solved surface directly.
static func imprint(c: Color, form: int, d: float, bulge: float, nail: bool) -> Color:
	var occlusion := .39*(1.-smoothstep(.0,.0068,d))+.14*(1.-smoothstep(.0,.014,d))
	var rebound := minf(.0026,maxf(.0,-d))-bulge
	if form in [Form.PAPER,Form.BREAD]:
		c.g=occlusion
		c.b=clampf((128.+rebound*44000.)/255.,.0,1.)
	elif occlusion>.0:
		if not nail and form!=Form.STOCK:
			c.g*=1.+.11*smoothstep(.0,.002,-d)
			c.b*=1.+.09*smoothstep(.0,.002,-d)
		c=c.darkened(occlusion)
	return c


# Receiver-side proximity masks. Precompute capsules in prop space from
# the very same pad centres used to tessellate the closed hand.
static func capsules(form: int, side: float, child: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	var scale := .756 if child else .975
	for i in 5:
		var line := path(i,side,form)
		for j in range(1,4):
			var p := line[j]
			if form==Form.BREAD:
				var r := .0125 if i==4 else .0104-.00042*i
				p=loaf(child,side)*(_crust(p,side,child,r*(1.-.084*j))*scale)
			result.append(p)
	return result


static func shade_at(p: Vector3, pads: PackedVector3Array, scale: float) -> float:
	var distance2 := INF
	for j in range(0,pads.size(),3):
		for k in 2:
			var a := pads[j+k]
			var b := pads[j+k+1]
			var q := Geometry3D.get_closest_point_to_segment(p,a,b)
			distance2=minf(distance2,p.distance_squared_to(q))
	var d := sqrt(distance2)/scale
	return .42*(1.-smoothstep(.007,.017,d))+.22*(1.-smoothstep(.009,.028,d))


# Three phalanges. The index leads an opening grip, the little finger
# closes first. The fingertip centre is inside the rounded terminal cap.
static func path(i: int, side: float, form: int) -> PackedVector3Array:
	if i==4:
		var thumb := PackedVector3Array([Vector3(-.016,-.026,-.004),Vector3(-.033,-.007,-.009),
				Vector3(-.043,.014,-.018),Vector3(-.047,.034,-.025)])
		match form:
			Form.COVER:
				thumb[2]=Vector3(-.049,.011,-.023)
				thumb[3]=Vector3(-.057,.029,-.024)
			Form.STOCK:
				thumb[1]=Vector3(-.026,-.012,-.022)
				thumb[2]=Vector3(-.028,-.008,-.049)
				thumb[3]=Vector3(-.017,.003,-.069)
			Form.CUP:
				thumb[2]=Vector3(-.036,.016,-.017)
				thumb[3]=Vector3(-.037,.039,-.018)
			Form.PAPER:
				thumb[1]=Vector3(-.031,-.003,-.009)
				thumb[2]=Vector3(-.024,.018,-.014)
				thumb[3]=Vector3(-.017,.04,-.011)
			Form.BREAD:
				thumb[1]=Vector3(-.027,-.006,-.013)
				thumb[2]=Vector3(-.028,.002,-.038)
				thumb[3]=Vector3(-.021,.014,-.058)
			Form.LOOSE:
				thumb[1]=Vector3(-.034,-.008,-.012)
				thumb[2]=Vector3(-.043,.011,-.025)
				thumb[3]=Vector3(-.042,.029,-.035)
			Form.HUSH,Form.CLASP:
				# The pad rests across the curled digits. Leave the extended
				# index free when the opposite thumb reaches for the middle.
				thumb[1]=Vector3(-.033,-.006,-.015)
				thumb[2]=Vector3(-.035,.013,-.033)
				thumb[3]=Vector3(-.022,.028,-.043) if form==Form.CLASP else Vector3(-.018,.025,-.039)
		for j in thumb.size():
			thumb[j].x*=side
		return thumb
	var x := (i-1.5)*.0184*side
	var base := Vector3(x,START[i],.0015-.0018*absf(i-1.))
	if form==Form.HUSH and i==0:
		var lead := -.028*side
		return PackedVector3Array([base,Vector3(lead,.062,.005),Vector3(lead,.084,.003),Vector3(lead,.101,.0)])
	if form==Form.REACH and i==1:
		return PackedVector3Array([base,Vector3(x,.061,.006),Vector3(x,.081,.0),Vector3(-.00976*side,.094,-.013)])
	var lengths := Vector3(.478,.303,.219)*float(LENGTH[i])
	# Longer central rays, more flexion along the little-finger edge.
	# Angles are absolute segment inclinations in the palm plane.
	var first := .137+.065*i+.011*i*i
	var pip := .306+.072*i
	var angles := Vector3(first,first+pip,first+1.53*pip)
	var spread := .056
	var taper := .0
	match form:
		Form.LOOSE:
			spread=.084
			taper=.42
		Form.REACH:
			angles=Vector3(.069+.055*i,.206+.132*i,.294+.169*i)
			spread=.092
			taper=.18
		Form.COVER:
			angles=Vector3(.43,.29,.12)
			spread=.074
		Form.STOCK:
			angles=Vector3(.57,1.614,2.57)
			lengths*=1.08
			spread=.0
		Form.BUNDLE:
			angles=Vector3(.18,.37,.53)
		Form.PAPER:
			angles=Vector3(.256,.098,-.04)
		Form.CUP:
			angles=Vector3(.23,.84,2.18)
		Form.BREAD:
			angles=Vector3(.34,.91+i*.04,1.48)
		Form.HUSH,Form.CLASP:
			var bend := .566+.103*i if form==Form.CLASP else .678+.08*i
			var curl := .91+.065*i if form==Form.CLASP else 1.036+.035*i
			angles=Vector3(bend,bend+curl,bend+1.54*curl)
			spread=.021
			taper=.98
	var out := PackedVector3Array([base])
	for j in 3:
		var lateral := x*spread*(1.-taper*j)/.028
		out.append(out[-1]+Vector3(lateral,cos(angles[j]),-sin(angles[j])).normalized()*lengths[j])
	if form==Form.COVER:
		# The pupil's book has a flat 26 mm cover. Accommodate the shorter
		# fourth finger by increasing flexion, without widening the palm.
		out[0].z=-.0045
		out[1].z=-.019
		out[2].z=-.025
		out[3].z=-.0285
	return out


static func curve108(i: int, side: float, form: int, child: bool, fine: bool, glove: bool) -> Finger:
	var path87 := path(i,side,form)
	var r := (.0125 if i==4 else .0104-.00042*i)*(1.08 if glove else 1.)
	var thumb := i==4
	var edge := Vector3(.62*side,.0,.78) if thumb else Vector3.BACK
	if form==Form.CLASP:
		# Both palms meet at an oblique angle. Spread the fingers over
		# the other palm instead of curling a fist through the wrist.
		if thumb:
			path87[1]=Vector3(-.034*side,-.007,-.009)
			path87[2]=Vector3(-.045*side,.013,-.012)
			path87[3]=Vector3(-.046*side,.034,-.016)
		else:
			var segment := Vector3(.478,.303,.219)*float(LENGTH[i])
			for j in 3:
				var angle: float=[.17,.086,.238][j]
				var spread := (i-1.5)*.045*side
				path87[j+1]=path87[j]+Vector3(spread,cos(angle),-sin(angle)).normalized()*segment[j]
	elif form==Form.BREAD:
		for j in path87.size():
			path87[j]=_crust(path87[j],side,child,r*(1.-.084*j))
	elif form in [Form.CUP,Form.BUNDLE]:
		# Seat the bone first, keeping a soft layer on the contact side.
		# Clamping only the vertices can bury the distal joint in the rim.
		for j in range(1,4):
			var q := path87[j]
			var distance := gap(q,form,side,child)
			var direction := Vector3.BACK
			if form==Form.BUNDLE:
				var hand := frame(form,side)
				var wrap := Basis.from_euler(Vector3(.0,.104,-.148))
				var size := Vector3(.236,.147,.154)
				var ellipsoid := wrap.transposed()*(hand*q)
				direction = hand.basis.transposed()*(wrap*(ellipsoid/(size*size)).normalized())
			path87[j] += direction*maxf(.0,r*(.83-.088*j)-distance)
	return Finger.new(path87,r,edge,fine,true)


static func anchors108(side: float, form: int, child: bool, curves: Array) -> PackedVector4Array:
	var result := PackedVector4Array()
	for digit in 5:
		var curve: Finger=curves[digit]
		for k in 4:
			var id := curve.phase.find(float(k))
			var p := curve.points[id]
			if form==Form.BREAD: p=_crust(p,side,child,curve.radii[id]*.85)
			result.append(Vector4(p.x,p.y,p.z,curve.radii[1]))
	return result


# A shallow extensor groove separates the metacarpals. The thenar and
# hypothenar pads are different widths, leaving a hollow across the palm.
static func build(batch, side: float, skin: Color, form: int, distant := false) -> void:
	var xf := frame(form,side)
	var fine: bool = batch.fine and not distant
	var glove := form==Form.STOCK
	var active := form in [Form.PAPER,Form.BREAD]
	# Keep UV for finger curl, grip release and pressure. The half-float
	# chart is fixed before contact projection. The thumb side is positive.
	var hand_chart := PackedColorArray()
	# Reserve two neighbouring UNORM8 codes in the animated .665 ± .005 band.
	if not glove: skin.a=169./255.
	var join108 := Join.new(fine,side)
	var n := join108.palm_count
	var curves: Array[Finger]=[]
	for i in 5:
		curves.append(curve108(i,side,form,batch.petite,fine,glove))
	var axes := anchors108(side,form,batch.petite,curves)
	var rows := [[-.066,.001,.001],[-.061,.014,.014],[-.055,.021,.019],[-.047,.026,.022],[-.035,.028,.021],
		[-.026,.032,.019],[-.013,.036,.018],[.0,.039,.017],[.011,.039,.015],
		[.016,.038,.014],[.035,.037,.012]]
	var grid := []
	var tones := []
	var coords := []
	for row in rows:
		var y: float = row[0]
		var line := PackedVector3Array()
		var tint := PackedColorArray()
		var chart := PackedVector2Array()
		for j in n+1:
			var a := TAU*j/n
			var x: float = row[1]*sin(a)
			var z: float = row[2]*cos(a)
			if not glove:
				hand_chart.append(Color(-side*sin(a),cos(a),(y+.066)/.101,-1.))
			var back := smoothstep(.001,.012,z)
			var reach := smoothstep(-.044,.022,y)
			var channel := .0
			for i in 4:
				var d := (x-(i-1.5)*.0184*(.54+.46*reach))*157.
				channel = maxf(channel,exp(-d*d))
			var knuckle := smoothstep(.004,.023,y)*(1.-smoothstep(.025,.036,y))
			z += back*channel*(.0027*reach+.0041*knuckle)
			var pads := smoothstep(.0,.017,-z)*(1.-smoothstep(.0,.042,absf(y+.009)))
			z += pads*(.005-.011*smoothstep(.002,.021,absf(x-.004*side)))
			# The thenar eminence runs obliquely from the carpus to the
			# radial border. Return to the hollow along the thenar crease.
			var radial := -x*side-.017-.34*(y+.017)
			var heel109 := smoothstep(-.05,-.029,y)*(1.-smoothstep(-.008,.018,y))
			var pad109 := heel109*smoothstep(.001,.013,-z)
			var crease109 := exp(-pow(absf(radial+.011)/.004,2.))
			var lift109 := exp(-pow(absf(radial)/.011,2.))
			z+=pad109*(.0017*crease109-.0036*lift109)
			x-=side*heel109*.0014*smoothstep(.019,.034,-side*x)
			if form==Form.COVER:
				z += .027*smoothstep(.024,.068,-y)-.008*reach
			elif form==Form.BREAD and not batch.petite:
				z += .014*(1.-smoothstep(.0,.034,y))
			var heel := .017*smoothstep(.026,.066,-y) if form in [Form.CUP,Form.PAPER,Form.STOCK,Form.BUNDLE,Form.BREAD,Form.REACH] else .0
			var p := Vector3(x,y+heel-.005*smoothstep(.009,.032,x*side)*reach,z)
			var d := gap(p,form,side,batch.petite)
			var bulge := .0013*pads*smoothstep(-.002,.002,d)*(1.-smoothstep(.002,.009,d))
			p.x+=bulge*signf(x)*smoothstep(.0,.006,absf(x))
			line.append(_contact(p,form,side,batch.petite))
			var shade := .135*back*reach*(1.-channel)+.078*pads+.081*knuckle+.097*pad109*crease109
			var colour := skin.darkened(shade)
			if not glove:
				colour.g*=1.-.093*knuckle
			tint.append(imprint(colour,form,d,bulge,false))
			var uv := Vector2(a*.029,y)
			if not glove:
				# Reserve the fitted part of the palm. UV.x stores available
				# clearance and side on stationary grips, while CUSTOM0
				# retains the anatomical chart. No changes to the digits.
				uv.x=side*(.4+.5*smoothstep(.0001,.004,d))
				if active: uv.y=side*9.
				elif form==Form.LOOSE: uv.x=side*2.
				elif form==Form.REACH: uv.y=side*4.
				elif form==Form.CLASP: uv.y=side*5.
				elif form==Form.HUSH: uv.y=side*7.
			chart.append(uv)
		grid.append(line)
		tones.append(tint)
		coords.append(chart)
	join108.boundary(grid,side,curves,_contact.bind(form,side,batch.petite))
	grid[-1]=join108.rim
	var norms := join108.rim_normals(side)
	for k in n+1:
		var bridge: Vector3=grid[-3][k].lerp(grid[-1][k],.48)
		grid[-2][k]=_contact(bridge,form,side,batch.petite)
		var d := gap(grid[-1][k],form,side,batch.petite)
		tones[-1][k]=imprint(skin,form,d,.0,false)
		norms[k]=xf.basis*norms[k]
	for row in grid.size():
		var strip: PackedVector3Array=grid[row]
		grid[row]=xf*strip
	Panels.panel(batch,grid,tones,coords,true,true,hand_chart,PackedVector2Array(),norms,join108.hole)
	for i in 5:
		_digit(batch,xf,i,side,skin,form,fine,glove,join108,curves,axes,tones)


# The paired condyles sit to either side of the extensor, a little
# proximal to the hinge. Keep this reshape inside Finger.offset so its
# curvature bound still applies on the inside of a tightly flexed digit.
static func section107(shape: Vector4, t: float, x: float, z: float, radial: float, thumb: bool) -> Vector4:
	var pip := 1.-smoothstep(.0,.287,absf(t-.952))
	var dip := 1.-smoothstep(.0,.227,absf(t-1.947))
	var head := pip*(.35 if thumb else 1.)+dip*(1. if thumb else .73)
	var dorsal := maxf(.0,z)
	var lateral := smoothstep(.16,.88,absf(x))
	var cord := 1.-smoothstep(.0,.49,absf(x))
	shape.x *= 1.+(.069+.013*radial)*head*lateral
	shape.y += head*(.052*cord+.031*lateral)*dorsal
	# A wider thumb tip rolls onto its pad during opposition. Preserve
	# the dorsal plate and the final two cap rings in both LODs.
	var pulp := smoothstep(2.03,2.65,t)*(1.-smoothstep(2.94,3.21,t))
	var volar := maxf(.0,-z)
	shape.x *= 1.+pulp*(.052 if thumb else .033)*volar
	shape.y -= (.071+.019*radial)*pulp*volar*volar
	return shape


# Soft rings before and after each hinge keep the knuckles rounded.
# The shorter half of the terminal ring grows into a flattened nail bed.
static func _digit(batch, xf: Transform3D, i: int, side: float, tone: Color, form: int,
		fine: bool, glove: bool, join108: Join, curves: Array[Finger], axes: PackedVector4Array,
		palm_tints: Array) -> void:
	var curve: Finger=curves[i]
	var r: float=curve.radii[1]/.975
	var n := join108.count
	var grid := []
	var tones := []
	var coords := []
	var thumb := i==4
	var hand_chart := PackedColorArray()
	var pressure := PackedVector2Array()
	var tag := side*float(form+1)/32.
	var sections := Finger.sections(fine,thumb,glove,true)
	for j in curve.phase.size():
		var t := curve.phase[j]
		var point := curve.points[j]
		var radius := curve.radii[j]
		if form==Form.BREAD:
			point=_crust(point,side,batch.petite,radius*.85)
		var width := curve.frames[j].x
		var line := PackedVector3Array()
		var tint := PackedColorArray()
		var chart := PackedVector2Array()
		var load88 := smoothstep(.0,.0036,1.12*radius-gap(point,form,side,batch.petite))
		for l in n+1:
			var a := TAU*(l%n)/n
			var z := cos(a)
			var x := sin(a)
			if not glove:
				hand_chart.append(Color(-side*x,z,maxf(-.2,t),i+1.))
			var shape := sections[j*n+l%n]
			if not glove:
				shape = section107(shape,t,x,z,-side*x,thumb)
			var nail := shape.z>.5
			var pad := (1.-smoothstep(.0,.8,absf(t-2.69)))*maxf(.0,-z)
			var crease := shape.w
			var p := point+curve.offset(j,shape,r)
			var radial := (p-point).normalized()
			if j==0:
				p=join108.edges[i][l]
			elif thumb and t<1.01:
				# The buried thumb base is replaced with a thenar saddle.
				var at: Vector3=join108.edges[i][l]
				var raised := at.lerp(curve.points[curve.phase.find(1.)]+radial*r,.28+.72*t)
				p=raised.lerp(p,smoothstep(.64,1.05,t))
				p.x-=side*.0042*(1.-smoothstep(.0,1.16,t))
			elif not thumb and t<.44:
				p=join108.edges[i][l].lerp(p+curve.frames[j].y*.004*(1.-smoothstep(.0,.44,t)),.56+.44*smoothstep(.0,.44,t))
			var d := gap(p,form,side,batch.petite)
			# Redistribute part of the displaced pad around its contact
			# patch. The nail bed and the tiny terminal cap stay stiff.
			var bulge := .0
			if j>0 and load88>.0 and not nail:
				var shoulder := smoothstep(-.002,.001,d)*(1.-smoothstep(.001,.010,d))
				bulge=radius*load88*shoulder*(.086 if glove else .115+.055*pad)
				p+=width*x*bulge
			if not glove:
				var patch := 1.-smoothstep(.0,.0045,d)
				var sink := smoothstep(.0,.0036,-d)
				pressure.append(Vector2(tag,.0 if nail else patch*maxf(sink,.62*load88)))
			var fit := Join.separate(p,point,i,t,axes,radial)
			var solved := _contact(Vector3(fit.x,fit.y,fit.z),form,side,batch.petite)
			line.append(xf*(join108.edges[i][l] if j==0 else solved))
			var shade := (.043*(1.-z)+.063*maxf(.0,absf(x)-.54)+crease)*smoothstep(-.19,.47,t)
			if not form in [Form.LOOSE,Form.REACH,Form.PAPER,Form.BREAD]:
				shade+=.315*fit.w
			var colour := tone.darkened(shade)
			if not glove:
				var warm := (.065+.08*pad+.057*(1.-smoothstep(.0,.14,minf(absf(t-1.),absf(t-2.)))))*smoothstep(-.19,.47,t)
				colour.g*=1.-warm
				colour.b*=1.-warm*.78
			if nail:
				colour=tone.lightened(.073 if t<2.96 else .156)
				colour.a=170./255.
			if j==0 and thumb:
				var cell := join108.corner(l%n,side)
				tint.append(palm_tints[cell.y][cell.x])
			else:
				tint.append(imprint(colour,form,d,bulge*x*x,nail))
			var uv := Vector2(a*.009,t*.022)
			if form==Form.LOOSE:
				var w := .0 if t<.0 else minf(1.,t/3.)*(.81+.061*i if not thumb else .26)
				uv.x=side*(2.+w)
			elif form==Form.REACH:
				uv.y=side*4.
			elif form==Form.CLASP:
				uv.y=side*5.
			elif form==Form.HUSH:
				uv.y=side*7.
			elif form in [Form.PAPER,Form.BREAD]:
				var w := smoothstep(-.07,2.86,t)
				uv=Vector2((-.24*side if thumb else (i-1.5)*.121*side)*w,side*(9.+w*(.57 if thumb else 1.)))
			chart.append(uv)
		grid.append(line)
		tones.append(tint)
		coords.append(chart)
	var norms := join108.roots[i].duplicate()
	for k in norms.size(): norms[k]=xf.basis*norms[k]
	Panels.panel(batch,grid,tones,coords,true,true,hand_chart,pressure,norms)
	# Only the distal cap remains. Reuse the ring attributes so the cap
	# follows both the free curl and the paper/bread release in the shader.
	var last: int = batch.count-(n+1)
	for l in range(1,n-1):
		for index: int in [last,last+l+1,last+l]:
			batch.surface.add_index(index)
