extends RefCounted
## Section loft in anatomical order. Inputs and outputs are in metres.
## Each row gives height, transverse radius, sagittal radius and Z centre.
## Keep authored collar endpoints and the exact mouth, eye and brow heights.


# Non-uniform monotone Hermite tangents. Stop at local extrema instead of
# creating a secondary ridge on the nasal root or under the jaw.
static func _slope(rows: Array, i: int, axis: int) -> float:
	var a: Array = rows[maxi(i-1,0)]
	var b: Array = rows[i]
	var c: Array = rows[mini(i+1,rows.size()-1)]
	var h0 := float(b[0])-float(a[0])
	var h1 := float(c[0])-float(b[0])
	var d0 := (float(b[axis])-float(a[axis]))/maxf(.000001,h0)
	var d1 := (float(c[axis])-float(b[axis]))/maxf(.000001,h1)
	if i==0:
		return d1
	if i==rows.size()-1:
		return d0
	if d0*d1<=0.:
		return 0.
	return 3.*(h0+h1)/((2.*h1+h0)/d0+(2.*h0+h1)/d1)


static func _between(rows: Array, i: int, t: float) -> Array:
	var a: Array = rows[i]
	var b: Array = rows[i+1]
	var h := float(b[0])-float(a[0])
	var row := [float(a[0])+t*h]
	var s := 1.-t
	for k in range(1,4):
		var m := s*_slope(rows,i,k)-t*_slope(rows,i+1,k)
		row.append(lerpf(a[k],b[k],t*t*(3.-2.*t))+h*s*t*m)
	return row


static func loft(profile: Array, street: bool) -> Array:
	var rows := profile.duplicate(true)
	# Support the hyoid below the mandibular body, then turn into the
	# chin. The costumed photographer and family have a smaller neck.
	var narrow := float(rows[1][1]) < .05
	if not narrow:
		# The back of the old neck projected behind the occiput. Keep
		# a gradual taper into the coat after the actor bends the neck.
		rows[1] = [-.118,.0578,.062,.007]
	else:
		# The smaller neck keeps its own collar and pivot, but needs a
		# continuous turn up from the hyoid under the central chin.
		rows[1][1] = .045
		rows[1][2] = .058
	rows[2] = [-.096,.051 if narrow else .0558,.079,-.002]
	rows[3] = [-.085,.0605,.091,-.009]
	for i in range(4,rows.size()-3):
		var y := float(rows[i][0])
		# Remove the old concentric lip crease from the sides of the skull.
		for k in range(1,4):
			var t := inverse_lerp(profile[i-1][0],profile[i+1][0],y)
			var chord := lerpf(profile[i-1][k],profile[i+1][k],t)
			rows[i][k] = lerpf(profile[i][k],chord,.56)
	# Front depth accelerates under the chin while back depth rises
	# gradually to the nape. Extra support at the submental turn.
	rows.insert(2,[-.104,.047 if narrow else .0546,.066 if narrow else .071,.0045])
	rows.insert(3,[-.100,.0488 if narrow else .0549,.073 if narrow else .075,.0017])
	rows.insert(5,[-.090,.0555 if narrow else .0577,.086,-.007])
	# A broad ramus narrows rapidly behind the chin, then slows down
	# towards the hyoid. Avoid a straight diagonal from ear to collar.
	rows[7] = [-.073,.0695,.0955,-.009]
	rows[8] = [-.059,.0766,.099,-.0056]
	rows[9] = [-.051,.0789,.101,-.0059]
	# The calvarium turns onto the crown under every cap. A progressively
	# narrower set of rings converges to a *single* pole (see _skull).
	rows.pop_back()
	rows.pop_back()
	rows[-1] = [.093,.0946,.107,.009]
	rows.append_array([
		[.106,.0848,.097,.0095],[.115,.069,.081,.0105],
		[.121,.050,.059,.011],[.124,.033,.039,.0115],
		[.1255,.017,.020,.0118]])
	if not street:
		rows.append([.12588,.0085,.010,.01195])
	var result := []
	for i in rows.size()-1:
		result.append(rows[i])
		var y := float(rows[i][0])*1000.
		var gap := float(rows[i+1][0])*1000.-y
		var spacing := 7.5 if y>61. or y< -105. else 4.7
		# A collar can rotate independently from the chin. Give the
		# intermediate sections room to carry a smooth twist at both LODs.
		if y<=-85.:
			spacing = 3.25 if street else 3.45
		if y>=-21. and y< -11.:
			spacing = 1.24
		elif y>=-11. and y<12.:
			spacing = 2.45
		# The soft lip rolls already have their own dense sections.
		if y>=-46. and y< -38.:
			continue
		var n := ceili(gap/(spacing*(2.15 if street else 1.)))
		for j in range(1,n):
			result.append(_between(rows,i,float(j)/n))
	result.append(rows.back())
	return result


# Offsets in mm on the side planes. Only the section under each ear is
# held still. Mouth rolls, socket rims and brow roots use _depth instead.
static func side_planes(x: float, y: float, z: float, f: float, tired: float) -> Vector3:
	var side := signf(x)
	var lateral := 1.-f*f
	var temple := exp(-pow(absf((y-39.)/24.),2.))
	var hollow := exp(-pow(absf((y+30.)/21.),2.))
	var jaw := exp(-pow(absf((y+61.)/17.),2.))
	var malar := exp(-pow(absf((y-1.)/16.),2.))
	# Carry the temporalis around the side wall without a ridge where
	# two opposing smoothsteps used to meet. Keep the brow and lids fixed.
	var cheek := _bell96((f-.38)/.34)*(1.-smoothstep(.48,.69,f))
	var breadth := -1.65*temple-(1.26+1.38*tired)*hollow+1.36*jaw+.87*malar
	var dx := (breadth*cheek-1.32*temple-.46*hollow)*lateral
	# The jawline rises towards the ear while the chin drops centrally.
	var mandible := exp(-pow(absf((y+78.)/21.),2.))
	var dy := (3.45-5.67*smoothstep(.15,.96,f))*mandible*(1.-smoothstep(-61.,-48.,y))
	var rear := 1.-smoothstep(-.83,.07,f)
	var dz := rear*(4.9*exp(-pow(absf((y+22.)/32.),2.))-3.2*mandible)
	# The angle of the jaw is below and in front of the ear. Trace
	# its lower edge towards the symphysis. Displace the inner plane
	# inwards, rather than pinching the entire neck at one height.
	var ramus := smoothstep(-.35,.27,f)*(1.-smoothstep(.62,.95,f))
	var level := y+57.+27.*smoothstep(.07,.96,f)
	var shelf := _bell96(level/17.8)
	var inset := _bell96((level+22.)/13.6)
	var turn := ramus*((1.73+.54*tired)*shelf-1.49*inset)
	dx += lateral*turn
	dy += ramus*(1.71*inset-1.25*shelf)
	dz -= f*turn
	# A shallow occipital bulge eases into the parietal vault. Taper
	# well before the shared crown pole and the collar.
	dz += rear*(1.-smoothstep(66.,107.,y))*1.65*_bell96((y-28.)/39.)
	if y< -58.:
		var change := cervical(y,f,tired)
		dx += change.x
		dy += change.y
		dz += change.z
	return Vector3(x+dx*side,y+dy,z+dz)


static func _bell96(q: float) -> float:
	return exp(-q*q)


# The sign of X is applied by side_planes. Work in the skull's bind
# chart so the oblique muscles meet the jaw on both sides when it turns.
static func cervical(y: float, f: float, tired: float) -> Vector3:
	var neck := smoothstep(-149.,-122.,y)*(1.-smoothstep(-94.,-58.,y))
	var front := smoothstep(-.34,.83,f)
	var lateral := maxf(0.,1.-f*f)
	var lower := 1.-smoothstep(-135.,-72.,y)
	var path := f-lerpf(-.065,.697,lower)
	var muscle := 2.85*_bell96(path/.225)-.86*_bell96((path-.316)/.149)
	var turn := _bell96((y+104.)/20.)
	var hyoid := _bell96((y+107.)/8.)*_bell96((1.-f)/.12)
	var throat := _bell96((y+121.)/9.3)*_bell96((1.-f)/.049)
	var plane := _bell96((y+93.+10.*f)/13.1)*smoothstep(.15,.82,f)
	var width := neck*(muscle-.37*turn+(.69+.54*tired)*plane)
	var lift := neck*(1.1*turn*front-.89*plane)*lateral
	var depth := neck*(.93*hyoid-(1.26+1.23*tired)*throat+.96*plane)
	return Vector3(lateral*width,lift,depth-f*width)
