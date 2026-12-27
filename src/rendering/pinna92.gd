extends RefCounted
## Closed pinna, local millimetres. Keep the 91 atlas projection by displacing
## folds along the chart normal. The two sides have opposite angular order.
const NEAR := [.055,.11,.165,.22,.275,.33,.385,.44,.495,.55,.605,.66,.71,
		.755,.80,.845,.885,.92,.954,.98,.995,1.,.98,.92,.805,.63,.42,.21]
const FAR := [.105,.21,.315,.42,.525,.63,.724,.803,.886,.955,1.,.95,.79,.55,.28]
# Length, breadth, lateral offset, lobe fullness. Same indices as Carving.
const FORM := [Vector4(32.,1.,.1,.88),Vector4(33.1,1.038,.6,1.12),
		Vector4(33.5,.991,-.2,1.18),Vector4(31.,.941,.16,.79),Vector4(32.8,1.028,.45,1.04)]
const PIN := Vector2(.5,0.)
const SKIN := .25


static func vertex_count(street: bool) -> int:
	return 2+(24*FAR.size() if street else 48*NEAR.size())


static func _bell(a: float) -> float:
	return exp(-a*a)


# Surface relief measured from the conchal floor, in the unscaled chart.
# x is positive towards the nape. h is positive towards the vertex.
static func _folds(x: float, h: float, r: float) -> float:
	# Two crura diverge around the triangular fossa. Blend into the stem
	# of the antihelix instead of adding three heights at the junction.
	var stem := .482+.14*h-1.81*h*h
	var lower := _bell((x-stem)/(.145-.052*h))*smoothstep(-.48,-.29,h)*(1.-smoothstep(.15,.31,h))
	var upper := _bell((x-.506+1.04*(h-.15))/.144)*smoothstep(.06,.22,h)*(1.-smoothstep(.53,.765,h))
	var across := _bell((h-.259+.23*x+.085*x*x)/.078)*smoothstep(-.46,-.17,x)*(1.-smoothstep(.34,.53,x))
	var forks := 1.-(1.-lower)*(1.-upper)*(1.-across*.9)
	var triangle := _bell((x+.056+.81*(h-.44))/.24)*_bell((h-.443+.125*x)/.101)
	# The crus of the helix divides the upper and lower parts of the
	# bowl. Stop short of the antihelix, preserving an opening behind it.
	var bridge := _bell((h-.067+.107*x-.13*x*x)/.074)*smoothstep(-.86,-.55,x)*(1.-smoothstep(-.16,.22,x))
	var cymba := _bell((x+.157)/.298)*_bell((h-.194+.188*x)/.075)
	# Protect the canal with a rounded tragus and a shorter lower spur.
	# An intertragic notch separates the spurs from the soft lobule.
	var canal := _bell((x+.242-.31*(h+.16))/.147)*_bell((h+.159)/.098)
	var hollow := _bell((x+.01)/.392)*_bell((h+.128+.046*x)/.183)
	var tragus := _bell((x+.528-.26*h)/.174)*_bell((h+.141)/.149)
	var antitragus := _bell((x-.062)/.216)*_bell((h+.384-.056*x)/.113)
	var notch := _bell((x+.259-1.06*(h+.354))/.167)*_bell((h+.354)/.125)
	var tail := _bell((x-.31)/.172)*_bell((h+.35-.18*x)/.145)
	return (4.39*forks+3.09*bridge+5.64*tragus+3.71*antitragus+.65*tail -
			3.49*canal-1.74*hollow-1.65*notch-1.15*triangle-1.29*cymba)*(1.-smoothstep(.68,.87,r))


static func _depth(x: float, h: float, r: float, back: bool, form: Vector4) -> float:
	# The helix curls over a narrow groove. It fades into the lobe below
	# and the preauricular fold in front. The reverse side then recedes
	# into a closed root under the temporal skin.
	var rim := smoothstep(-.77,-.44,h)*smoothstep(-.71,-.18,x+1.42*h)
	var return_to_skin := (1.-smoothstep(-.91,-.62,x))*(1.-smoothstep(.14,.55,h))
	# Turn the anterior attachment inwards below the temple. The lower
	# root broadens behind the notch while the lobe hangs clear of it.
	var base := 10.68+form.z-3.47*return_to_skin
	var join := _bell((x+.405)/.36)*_bell((h+.55)/.199)
	base-=1.69*join
	if back:
		var foot := _bell((x+.153)/.545)*_bell((h+.423)/.317)
		var waist := _bell((r-.697)/.143)*smoothstep(-.49,.187,x)
		return base-2.68-4.1*smoothstep(.0,.11,1.-r)-(13.6+6.46*foot-1.86*waist)*(1.-r*r)
	var lobe := _bell((h+.732)/.225)*_bell((x+.04)/.478)
	var ridge := .888-.018*h+.012*x
	var curl := (3.98+.51*h)*_bell((r-ridge)/.095)-1.97*_bell((r-ridge+.16)/.079)
	var tubercle := _bell((x-.79)/.13)*_bell((h-.463)/.144)
	var lobule := 2.67*form.w*lobe-.69*_bell((h+.572+.136*x)/.087)*_bell((x-.13)/.37)
	return base+rim*curl+1.07*tubercle+lobule+_folds(x,h,r)-2.68*smoothstep(.926,1.,r)


static func build(carving: RefCounted, side: float, street: bool) -> void:
	var shape: Vector4 = FORM[carving._role]
	shape.x+=side*.29
	shape.y-=side*.009
	shape.z+=side*.134
	var rings: Array = FAR if street else NEAR
	var columns := 24 if street else 48
	var first: int = carving._points.size()
	var across := Vector3(.56*side,0.,.8285)
	var normal := Vector3(.8285*side,0.,-.56)
	var origin := Vector3(94.2*side,3.3,-4.)
	var back := false
	for radius: float in rings:
		for i in columns:
			var a := -side*TAU*i/columns
			var h := sin(a)*radius
			var x := cos(a)*radius
			# Narrow the lower contour at the notch. Keep the lobe full.
			var notch := _bell((h+.38)/.211)*(1.-smoothstep(-.88,-.36,x))
			var width := shape.y*(15.8+3.5*h)*(1.-.104*notch)
			var u := x*width+5.7*h
			var d := _depth(x,h,radius,back,shape)
			var p := origin+across*u+Vector3.UP*(h*shape.x)+normal*(d-.194*u)
			carving._point(p,clampf((d-16.2)*.08,-.85,-.07),SKIN,PIN)
		if radius==1.:
			back = true
	carving._grid(first,columns,rings.size(),true)
	# One pole at each end. The inner circle has no diagonal across the
	# concha. Average the limiting normals for a smooth pole transition.
	for rear: bool in [false,true]:
		var start := first+(rings.size()-1)*columns if rear else first
		var pole: int = carving._points.size()
		var height := _depth(0.,0.,0.,rear,shape)
		carving._point(origin+normal*height,-.74 if rear else -.53,SKIN,PIN)
		var total := Vector3.ZERO
		for i in columns:
			var j := start+(i+1)%columns
			total+=carving._normals[start+i]
			carving._ids.append(pole)
			carving._ids.append(start+i if rear else j)
			carving._ids.append(j if rear else start+i)
		carving._normals[pole]=total.normalized()
