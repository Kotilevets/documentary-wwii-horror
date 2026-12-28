extends RefCounted
## A continuous leather sling cut over the padded coat. All three coats
## share this pattern. The lower face, stitching and turned edge sit on
## the same rows, so breathing cannot open a crack between two segments.

const PATH := [
	Vector3(-.175,.345,-.035),Vector3(-.174,.377,.017),Vector3(-.170,.362,.084),
	Vector3(-.139,.311,.133),Vector3(-.096,.254,.166),Vector3(-.054,.209,.179),
	Vector3(-.003,.150,.181),Vector3(.053,.085,.161),Vector3(.106,.022,.134),
	Vector3(.17,-.05,.081)]
const STEPS := 6
const BUCKLE := 6*STEPS
const SECTION := [
	Vector2(-.021,.0012),Vector2(-.020,.003),Vector2(-.018,.0032),
	Vector2(-.0174,.0037),Vector2(-.0164,.0037),Vector2(-.0159,.0032),
	Vector2(.0,.0036),Vector2(.0159,.0032),Vector2(.0164,.0037),
	Vector2(.0174,.0037),Vector2(.018,.0032),Vector2(.020,.003),
	Vector2(.021,.0012),Vector2(.021,-.0012),Vector2(.019,-.003),
	Vector2(.0,-.0028),Vector2(-.019,-.003),Vector2(-.021,-.0012)]


static func path(i: int) -> Vector3:
	var t := clampf(float(i)/STEPS,.0,PATH.size()-1.)
	var j := mini(floori(t),PATH.size()-2)
	var p: Vector3 = PATH[j]
	return p.cubic_interpolate(PATH[j+1],PATH[maxi(0,j-1)],PATH[mini(j+2,PATH.size()-1)],t-j)


static func frame(i: int) -> Basis:
	var along := path(i+1).direction_to(path(i-1))
	# Keep the edge facing the camera through the turn over the shoulder.
	var normal := Vector3.BACK.rotated(Vector3.RIGHT,-1.7*(1.-smoothstep(3.,13.,i)))
	var across := along.cross(normal).normalized()
	return Basis(across,along,across.cross(along))


static func clear_buttons(p: Vector3) -> Vector3:
	# Round studs have 7.5 mm radius and terminate at z=.173. Allow
	# extra room for interpolation between stations and the leather edge.
	for j in 3:
		var gap := Vector2(p.x-.009,p.y-.117-.066*j).length()
		if gap<.038:
			p.z=maxf(p.z,.176-.015*smoothstep(.014,.038,gap))
	return p


static func cut(buckle: Node3D) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := SECTION.size()
	for i in (PATH.size()-1)*STEPS+1:
		var p := path(i)
		var axes := frame(i)
		if i==BUCKLE:
			buckle.transform = Transform3D(axes,p)
		for j in count:
			var q: Vector2 = SECTION[j]
			var v := clear_buttons(p+axes*Vector3(q.x,.0,q.y))
			var stitch := j==3 or j==4 or j==8 or j==9
			var light := .196 if j in [0,12,13,14,15,16,17] else .262
			if stitch:
				light = .487 if i%2==0 else .37
			st.set_color(Color(light,light*.878,light*.752).srgb_to_linear())
			st.add_vertex(v)
			if i>0:
				var a := count*(i-1)+j
				var b := count*(i-1)+(j+1)%count
				for corner: int in [a,b,a+count,b,b+count,a+count]:
					st.add_index(corner)
	st.generate_normals()
	return st.commit_to_arrays()
