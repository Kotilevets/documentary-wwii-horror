extends RefCounted
## Radius corrections in the transported hinge frame, shared by fixed
## poses and moving sleeves. The lateral coordinate follows the actor's
## side so the larger medial landmark stays towards the body.

static func _lobe(x: float, y: float, z: float) -> float:
	var f := maxf(.0,1.-x*x-y*y-z*z)
	return f*f*f


static func relief(u: float, lateral: float, inside: float, flex: float,
		effort: float, side: float, bare: bool) -> float:
	var x := lateral*side
	var z := (u-.5)*3.2
	var tip := _lobe((x+.06)*1.09,(inside+.95)*1.19,(z-.05-.18*flex)*.94)
	var medial := _lobe((x+.97)*1.38,(inside-.04)*1.07,(z+.16)*.91)
	var outer := _lobe((x-.98)*1.47,(inside+.09)*1.23,(z+.07)*1.06)
	var pit := _lobe(x*.94,(inside-.86)*1.05,(z+.055*x)*1.41)
	var flexors := _lobe((x+.61)*1.37,(inside-.64)*1.13,(z-.65+.12*effort)*1.21)
	var delta := (.064+.105*flex)*tip+(.071+.037*flex)*medial+(.049+.023*flex)*outer
	delta += (.016+.039*effort+.017*flex)*flexors-(.019+.105*flex)*pit
	# Vanish smoothly at both pinned rings and near a straight arm,
	# where a small pose error could reverse the hinge axis.
	var ramp := smoothstep(.0,.08,4.*flex*(1.-flex))*smoothstep(.0,.24,minf(u,1.-u))
	return delta*ramp*(1.35 if bare else 1.)
