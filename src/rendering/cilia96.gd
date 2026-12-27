extends RefCounted
## Model-space mm, +Y up, -Z towards the audience.
## Strands are part of the head surface in all rigs. No per-frame meshes.
const UPPER := 60
const LOWER := 21
const FAR_UPPER := 36
const FAR_LOWER := 13
const BROWS := 57
const FAR_BROWS := 24


# Interpolate physical X along the moving waterline. The meridians are
# denser near the canthi, so equally spaced indices would bunch lashes
# precisely where the lacrimal lake needs clearance.
static func lashes(c: RefCounted, top: int, side: float, steps: int, street: bool) -> void:
	var width := steps+1
	for upper: bool in [true,false]:
		var count := (FAR_UPPER if street else UPPER) if upper else (FAR_LOWER if street else LOWER)
		var sign_y := 1. if upper else -1.
		var first: int = top+width if upper else top-(c.WET_ROWS93+2)*width
		var rng := RandomNumberGenerator.new()
		rng.seed = 19067+int(side)*241+int(c._role)*653+int(upper)*337
		var index := 0
		var span: float = c._points[first+steps].x-c._points[first].x
		for i in count:
			var u := (float(i)+rng.randf_range(.19,.81))/count
			var q := u if side>.0 else 1.-u
			var outer := lerpf(.106,.954,q)
			var along := outer if side>.0 else 1.-outer
			var x: float = c._points[first].x+along*span
			while index+1<steps and c._points[first+index+1].x<x:
				index+=1
			var a := first+index
			var f := inverse_lerp(c._points[a].x,c._points[a+1].x,x)
			var root: Vector3 = c._points[a].lerp(c._points[a+1],f)*1000.
			var travel: Vector2 = c._closure[a].lerp(c._closure[a+1],f)*1000.
			# Short, staggered inner hairs, a fuller outer third, fine tips.
			var envelope: float = .42+.58*pow(maxf(.0,sin(PI*q)),.53)
			var tier := .5+.5*sin(.47*i+1.14*side)
			var length_mm := (6.16 if upper else 3.38)*envelope*rng.randf_range(.79,1.08)
			var fan := (outer-.32)*.65+.062*sin(.59*i)+rng.randf_range(-.047,.047)
			var rise := (.32+.17*tier+.11*outer if upper else .52+.13*tier)*sign_y
			var tip := Vector3(side*fan,rise,-1.).normalized()*length_mm
			var start: int = c._points.size()
			var radius := (.103 if street else .074)*rng.randf_range(.72,1.21)
			if not upper:
				radius *= .69
			var zone := ((144. if upper else 146.)+float(i%2))/255.
			root.y += sign_y*rng.randf_range(-.108,.065)
			root.z -= .028
			for k in 3:
				var t := .48 if k==1 else float(k>>1)
				var arc := 4.*t*(1.-t)
				var center := root+tip*t
				center.y -= (.71 if upper else -.24)*arc*envelope
				center.x += arc*side*(.14*tier-.084)
				# At closure the upper tips rotate forward and down. The
				# root receives exactly the same delta as the adjacent lid.
				var follow := travel
				if upper:
					follow.x -= tip.y*.84*t
					follow.y -= .37*envelope*t*t
				else:
					follow.x -= .29*envelope*t
				if k==2:
					c._point(center,-.69,zone,Vector2.ZERO,follow)
				else:
					var edge := Vector3(radius*sign_y,0.,0.)*(1.-.44*t)
					c._point(center-edge,-.87,zone,Vector2.ZERO,follow)
					c._point(center+edge,-.87,zone,Vector2.ZERO,follow)
			# The top of each strip ends in a single nondegenerate triangle.
			c._grid(start,2,2)
			c._ids.append_array(PackedInt32Array([start+2,start+3,start+4]))
			c._normals[start+4] = c._normals[start+2]


static func brows(c: RefCounted, side: float, street: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12778+int(c._role)*311+int(side)*197
	var count := FAR_BROWS if street else BROWS
	var rows := 3 if street else 4
	for i in count:
		var u := (float(i)+rng.randf_range(.08,.92))/count
		var s := u-.46
		var offset := rng.randf_range(-1.,1.)
		var taper := 1.-smoothstep(.59,1.,u)
		var bed: float = 46.-22.*s*s+float(c.BROW[c._role])*s*23.+side*c._tired*.67
		var root := Vector2(side*(17.3+44.3*u),bed-.98+(.84+1.58*taper)*offset)
		# Inner hairs rise almost vertically. Opposed upper and lower
		# ranks overlap in the body and comb outwards towards the temple.
		var head := 1.-smoothstep(.0,.28,u)
		var lift := .66-4.18*s-1.89*offset*taper+1.12*head+rng.randf_range(-.67,.67)
		var run := lerpf(5.57,1.02,head)+rng.randf_range(-.78,.76)
		var axis := Vector2(side*run,lift)
		var bend := Vector2(-side*(.36+.57*head),.57+.47*offset)
		var seed := rng.randf()
		var shade := .510+.018*seed
		var half_width := (.166 if street else .118)*rng.randf_range(.61,1.1)
		var first: int = c._points.size()
		for j in rows:
			var t := float(j)/(rows-1)
			var at := root+t*axis+4.*t*(1.-t)*bend
			var tangent := axis+(4.-8.*t)*bend
			var normal := Vector2(tangent.y,-tangent.x).normalized()
			var radius := half_width*lerpf(1.,.092,t*t)
			var depth: float = c._depth(at.x,at.y)
			var distance := .16+.22*t+(.34+.23*seed)*sin(PI*t)
			for k: float in [-1.,1.]:
				var p := at+k*radius*normal
				c._point(Vector3(p.x,p.y,depth-distance),-.81,shade)
		c._grid(first,2,rows)
