extends RefCounted
## All offsets use the rib cage's local axes, with forward along -Z.
## local_target runs from the resting socket to the wrist. Apply once
## before the elbow solve so the hand can stay on its authored target.

static func reach(side: float, local_target: Vector3, scale := 1.) -> Vector3:
	if scale<=.0001:
		return Vector3.ZERO
	var p := local_target/scale
	var high := smoothstep(-.39,.08,p.y)
	var overhead := smoothstep(-.06,.47,p.y)
	var across := smoothstep(.022,.318,-side*p.x)
	var out := smoothstep(.092,.451,side*p.x)
	var forward := smoothstep(.035,.485,-p.z)
	var back := smoothstep(.05,.39,p.z)
	# The lateral end of the clavicle follows the scapula. Reaching
	# across the trunk brings it forward, raising the arm rolls it up.
	var glide := (1.-.48*overhead)*minf(1.,forward+.53*across)
	var lift := .009*high+.011*overhead+.007*maxf(out,forward)*(.28+.72*high)
	var inward := minf(.006,.004*glide+.002*across+.002*overhead)
	return scale*Vector3(-side*inward,lift,.005*back-.019*glide)


# Sculpt the cloth before its normals are built. The placket, neck lining,
# belt and armhole below the axilla keep their original positions.
static func torso(p: Vector3, build: float, child: bool) -> Vector3:
	if p.y<.185 or p.y>.55:
		return p
	var width := clampf(build,.76,1.18)
	var x := absf(p.x)/width
	# Curved rib margin and paired chest planes under the jacket.
	# Keep the button strip, belt, collar and lower ribs clear.
	var cage := 1.-smoothstep(.018,.138,absf(p.y-.336-.036*smoothstep(.04,.18,x)))
	var plane := smoothstep(.032,.095,x)*(1.-smoothstep(.125,.196,x))
	var maturity := .49 if child else 1.
	p.z -= .0085*cage*plane*maturity*smoothstep(.046,.13,-p.z)
	p.x *= 1.+.025*cage*maturity*smoothstep(.112,.185,x)
	if p.y<.327:
		return p
	var weight := smoothstep(.037,.077,x)*(1.-smoothstep(.175,.218,x))
	weight *= smoothstep(.327,.363,p.y)*(1.-smoothstep(.511,.55,p.y))*(.72 if child else 1.)
	var upper := smoothstep(.393,.498,p.y)
	var front := smoothstep(.007,.082,-p.z)
	var back := smoothstep(.005,.091,p.z)
	var lateral := smoothstep(.074,.18,x)
	# Sloped trapezius, a shallow hollow ahead of it and the turn of the
	# shoulder blade behind. The collarbone curves up near the acromion.
	var ridge := .46+.022*lateral-.006*sin(PI*lateral)
	var bone := 1.-smoothstep(.006,.029,absf(p.y-ridge))
	var hollow := 1.-smoothstep(.002,.028,absf(p.y-ridge-.031))
	var blade := 1.-smoothstep(.016,.084,absf(p.y-.411))
	p.y += weight*upper*(.012-.018*lateral-.006*front)
	p.z += weight*(front*(.004*hollow-.007*bone)+.006*back*blade*(1.-.61*lateral))
	return p


static func deltoid(p: Vector3, side: float, build: float) -> Vector3:
	if p.y<=-.155:
		return p
	var width := clampf(build,.76,1.18)
	var outer := smoothstep(-.013,.057,side*p.x/width)
	var cap := smoothstep(-.155,-.052,p.y)*(1.-smoothstep(.009,.066,p.y))
	var front := smoothstep(.004,.071,-p.z)
	# Round the lateral head, with a shallower groove where the front
	# of the deltoid meets the pectoral fold. Do not extend the seam.
	var groove := front*(1.-smoothstep(.0,.037,absf(side*p.x+.019)))
	var roll := 1.-smoothstep(.005,.078,absf(p.y+.051))
	p.x += side*width*cap*(.009*outer+.003*front+.002*roll*outer)
	p.y += cap*(.006-.012*outer)
	p.z += cap*(.002*p.z/.082-.0055*front+.004*groove)
	return p
