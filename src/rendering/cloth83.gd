extends RefCounted
## Rest-space dressmaking for the walkers. No extra passes, textures or bones.
## The two front views use the same folds in colour and monochrome.
const SHADER := """
float loom_grain(vec2 cell) {
	return fract(52.982*fract(dot(cell,vec2(.06711056,.00583715))));
}
float loom_dye(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 i=floor(p);
	return mix(mix(loom_grain(i),loom_grain(i+vec2(1.,0.)),f.x),
				mix(loom_grain(i+vec2(0.,1.)),loom_grain(i+1.),f.x),f.y);
}
float loom_stripe(float d,float w,float blur) {
	return 1.-smoothstep(w,w+blur,abs(d));
}
vec3 threads(vec3 cloth,vec2 st,float kind,float faded,float px) {
	vec2 p=st*1000.;
	float fine=1.-smoothstep(.72,3.8,px);
	float medium=1.-smoothstep(3.,11.,px);
	float fibre=loom_grain(floor(p*1.375))-.5;
	float shade=loom_dye(p*.039)-.5;
	float lint=loom_dye(p*vec2(.107,.322))-.5;
	if(kind<.681) return cloth*(1.+.084*fibre*fine+.081*shade);
	if(kind>.881 && kind<.932){
		float wave=sin(p.x*.77+p.y*.047+.37*sin(p.y*.144));
		return cloth*(.928+medium*.17*wave+fine*(.58*fibre+.11*sin(p.x*3.1))+.35*shade);
	}
	if(kind>=.932 && kind<.98) return cloth*(.96+.19*lint*medium+.31*fibre*fine+.36*shade);
	// Interleaved warp and weft. Keep the larger dyed fibres readable
	// at ordinary conversation distance, attenuate the individual threads.
	vec2 yarn=p+vec2(shade,lint)*.65;
	float weave=sin(yarn.x*3.14)*cos(yarn.y*3.4);
	float bias=sin(yarn.y*1.6+yarn.x*1.21+shade*3.);
	float fuzz=fine*(.09*weave+.35*fibre+.12*bias);
	cloth*=.984+fuzz+medium*(.31*lint+.053*sin(p.y*.62+shade))+.202*shade;
	float fray=loom_dye(p*.012+shade*.5);
	cloth=mix(cloth,vec3(.143,.094,.058),faded*smoothstep(.33,.86,fray)*.43);
	if(kind<.748){
		// A block-printed sprig with a contrasting floral selvage. The
		// border follows the cloth's cut edge even round the chin.
		vec2 repeat=(p+vec2(shade*2.,0.))/42.;
		repeat.x+=.5*mod(floor(repeat.y),2.);
		vec2 q=fract(repeat)-.5;
		float r=length(q);
		float a=atan(q.y,q.x+.00001);
		float petal=.105+.052*cos(5.*a+.9);
		float bud=1.-smoothstep(petal,petal+.039,r);
		float leaves=loom_stripe(r-.251-.058*cos(3.*a),.044,.037)*smoothstep(.22,.96,sin(3.*a+.73));
		float selvage=abs(p.y);
		float hem=loom_stripe(selvage-9.,.95,.8)+loom_stripe(selvage-17.,.54,.9);
		float braid=loom_stripe(selvage-13.-1.4*sin(.71*p.x),.65,.8);
		vec3 print_ink=mix(vec3(.64,.46,.248),vec3(.17,.067,.042),smoothstep(.31,.57,cloth.r));
		float motif=step(19.,selvage)*(bud*.55+leaves*.29)+.54*hem+.32*braid;
		cloth=mix(cloth,print_ink*(1.+fuzz),motif*medium);
		cloth*=1.-medium*(.32*loom_stripe(r,.022,.02)+.26*leaves);
	}else if(kind<.818){
		vec2 check=abs(fract((p+.93*shade)/43.)-.5);
		float dark=loom_stripe(check.x,.089,.02)+loom_stripe(check.y,.089,.02);
		float pale=loom_stripe(check.x-.17,.015,.025)+loom_stripe(check.y-.17,.015,.025);
		cloth*=1.+medium*(.207*pale-.17*dark);
	}else if(kind<.881){
		float rib=sin(.136*p.x+.18*sin(.094*p.y)+.062*shade);
		float thread=loom_stripe(1.-rib,.008,.047);
		cloth*=.993+medium*(.062*rib-.282*thread+.11*thread*sin(1.47*p.y));
	}
	return cloth;
}
"""

# Smooth a connected panel in rest space. Winding and normals must agree
# on both halves of a two-sided garment, including its folded-back edge.
static func panel(batch, grid: Array, tones: Array, coords: Array, reverse := false, loop := false) -> void:
	var width: int = grid[0].size()
	var start: int = batch.count
	for j in grid.size():
		var prev: PackedVector3Array = grid[maxi(0,j-1)]
		var next: PackedVector3Array = grid[mini(grid.size()-1,j+1)]
		var row: PackedVector3Array = grid[j]
		for i in width:
			var right_idx := i+1 if i<width-1 else (1 if loop else i)
			var left_idx := i-1 if i>0 else (width-2 if loop else 0)
			var u := row[right_idx]-row[left_idx]
			var v := next[i]-prev[i]
			var normal := (u.cross(v) if reverse else v.cross(u)).normalized()
			batch.point(row[i],normal,coords[j][i],tones[j][i])
			if i and j:
				var k := start+j*width+i
				var left := k-1 if reverse else k-width
				var right := k-width if reverse else k-1
				for idx: int in [k-width-1,left,k,k-width-1,k,right]:
					batch.surface.add_index(idx)


enum Cut { BINDING, JACKET, SLEEVE, CUFF, LEG }

static func shape(batch, rows: Array, tone: Color, n: int, seam: int, part: Cut, seed: float) -> void:
	var grid := []
	var tones := []
	var coords := []
	var scale: float = rows[0][1]
	var hem: float = rows[0][0]
	for j in rows.size():
		var row: Array = rows[j]
		var y: float = row[0]
		var line := PackedVector3Array()
		var tint := PackedColorArray()
		var pattern := PackedVector2Array()
		for i in n+1:
			var a := TAU*i/n
			var x := sin(a)
			var z := cos(a)
			var pleat := .67*sin(11.*a+seed+6.*y)+.33*sin(16.*a-8.*y)
			var radius: float = row[4]*pleat
			var h := y
			var shade := .031+.036*pleat
			var off := .0
			if part==Cut.JACKET:
				var lower := 1.-smoothstep(hem,.102,y)
				var edge := smoothstep(.025,.121,absf(x))
				var tuck := sin(6.*a+seed)+.43*sin(13.*a+1.12*seed)
				var bow := .025*sin(a*3.+seed)+.036*x*z
				var gathers := smoothstep(.05,.169,y)*(1.-smoothstep(.17,.32,y))
				var lap := sin(104.*(y+bow*.58)+seed+.83*sin(5.*a))
				# Pull diagonal folds toward the armhole. Keep the button
				# strip flush and the end of the sleeve seated in the yoke.
				var armpit := smoothstep(.245,.375,y)*(1.-smoothstep(.412,.492,y))
				var fan := sin(66.*y+5.4*absf(x)+2.*x+seed)
				radius *= .51+.49*edge
				radius += edge*(.0061*tuck*lower+.0103*lap*gathers+.009*armpit*fan)
				h += lower*(.004*tuck+.012*sin(3.*a))+.5*edge*bow*gathers
				shade += edge*(.126*gathers*(.34-lap)+.118*armpit*(.47-fan))
				shade += .246*smoothstep(.432,.539,y)+.168*pow(absf(x),12.)
				off = .014*smoothstep(.404,.508,y)*(1.-smoothstep(.508,.554,y))*x
			elif part==Cut.SLEEVE or part==Cut.CUFF or part==Cut.LEG:
				var elbow := 1.-smoothstep(.027,.14,absf(y+.28 if part==Cut.SLEEVE else y+.044))
				var roll := smoothstep(.012,.065,y-hem)*(1.-smoothstep(.059,.145,y-hem))
				var tension := minf(1.,.26+.73*elbow+.53*roll)
				var gather := sin(96.*y+1.7*sin(a+seed)+1.08*x*z)+.38*sin(171.*y-a*3.)
				h += tension*(.009*sin(a+seed)+.006*x*z)
				radius += (.0047*gather+.0022*sin(5.*a+seed))*tension
				shade += tension*(.079-.095*gather)
				if part==Cut.SLEEVE:
					off = -.012*signf(seed)*smoothstep(-.097,.058,y)
					h -= .009*x*signf(seed)*smoothstep(-.097,.05,y)
				radius = maxf(radius,-.54*minf(row[1],row[2]))
			var pos := Vector3((row[1]+radius)*x+off,h,row[3]-(row[2]+radius)*z)
			line.append(pos)
			tint.append(tone.darkened(clampf(shade+(.22 if j==seam else .0),-.14,.54)))
			pattern.append(Vector2(a*scale,y))
		grid.append(line)
		tones.append(tint)
		coords.append(pattern)
	panel(batch,grid,tones,coords,false,true)


# A swept roll for side partings, finger joints and small piping.
# A moving frame keeps tapered ends from turning inside out on a curve.
static func cord(batch, path: PackedVector3Array, widths: Array, tone: Color, n: int, flat := 1.) -> void:
	var axis := Vector3.BACK
	var dist := .0
	for j in path.size():
		var p := path[j]
		var along := path[maxi(0,j-1)].direction_to(path[mini(path.size()-1,j+1)])
		if absf(axis.dot(along))>.98:
			axis = Vector3.RIGHT if absf(along.x)<.92 else Vector3.UP
		axis = axis.slide(along).normalized()
		var lateral := along.cross(axis)
		if j:
			dist += p.distance_to(path[j-1])
		var w: float = widths[j]
		for i in n+1:
			var a := TAU*i/n
			var normal := (axis*cos(a)/flat+lateral*sin(a)).normalized()
			var radial := axis*cos(a)*flat+lateral*sin(a)
			var color := tone.darkened(.102+.087*cos(a*3.+dist*16.))
			var v: int = batch.count
			batch.point(p+radial*w,normal,Vector2(a*widths[1],dist),color)
			if i and j:
				for idx: int in [v-n-2,v-1,v,v-n-2,v,v-n-1]:
					batch.surface.add_index(idx)


static func sleeve(batch, side: float, tone: Color, light: bool, patch: bool, distant := false) -> void:
	var n := (15 if distant else 26) if batch.fine else 11
	var upper := [[-.324,.032,.031,0,.001],[-.309,.065,.066,0,.001],[-.293,.067,.067,0,.003],[-.278,.062,.06,.0,.003],
		[-.256,.069,.069,0,.004],[-.227,.061,.067,0,.004],[-.197,.066,.066,0,.002],
		[-.166,.064,.067,0,.003],[-.122,.067,.071,0,.004],[-.062,.076,.08,0,.004],
		[-.03,.074,.091,0,.004],[.007,.075,.09,0,.003],[.034,.066,.079,0,.002],
		[.049,.057,.06,0,.001],[.061,.027,.039,0,.001],[.064,.003,.003,0,.0]]
	shape(batch,upper,tone,n,2,Cut.SLEEVE,1.63*side)
	if patch and batch.fine:
		var p := Vector3(.064*side,-.243,.004)
		var rot := Basis.from_euler(Vector3(-.14,-.38*side,.0))
		var a := rot*Vector3(.0,.034,.023)
		var b := rot*Vector3(.0,-.034,.023)
		batch.face(p-a,p-b,p+a,p+b,tone.darkened(.31))
		cord(batch,[p-a,p-b,p+a,p+b,p-a],[.0013,.0013,.0013,.0013,.0013],tone.lightened(.041),5)
	batch._bind(4 if side<.0 else 6)
	var lower := [[-.235,.045,.047,.0,.001],[-.217,.06,.062,.0,.003],[-.204,.064,.061,0,.004],
		[-.19,.056,.054,.0,.003],[-.173,.063,.065,.0,.003],[-.154,.06,.059,.0,.004],
		[-.129,.066,.065,0,.003],[-.094,.06,.063,0,.003],[-.071,.063,.068,0,.004],
		[-.047,.061,.058,.0,.003],[-.028,.069,.069,.0,.003],[.021,.067,.063,0,.001],
		[.037,.053,.05,.0,.0],[.052,.035,.034,.0,.001],[.06,.002,.001,.0,.0]]
	batch.egg(Vector3(.0,-.004,.003),Vector3(.068,.063,.071),tone.darkened(.11),Vector3.ZERO,13)
	shape(batch,lower,tone,n,3,Cut.CUFF,-1.23*side)
	# Set-in cuff with turned edge and a small button on the wrist.
	var trim := tone.darkened(.19)
	var cuff := [[-.258,.03,.032,.0,.0],[-.257,.05,.047,0,.001],[-.252,.05,.048,.0,.001],
		[-.225,.053,.053,.0,.002],[-.22,.056,.055,0,.0],[-.217,.047,.047,0,.001]]
	shape(batch,cuff,trim,n,2,Cut.BINDING,.0)
	if batch.fine:
		batch.egg(Vector3(.041*side,-.237,-.031),Vector3(.004,.006,.006),Color(.051,.039,.028,.95),Vector3.ZERO,8)
		if light:
			batch.tube(Vector3.DOWN*.256,Vector3.DOWN*.265,.043,Color(.31,.245,.173),.041,12)


static func hand(batch, side: float, skin: Color, closed: bool, distant := false) -> void:
	var scale := .93 if distant else 1.
	var n := 8 if batch.fine and not distant else 6
	# Back of the hand, palm heel and metacarpals blend into one shell.
	var palm := [[-.33,.008,.024,.002,.0],[-.321,.015,.038,.0,.0],[-.307,.018,.042,.0,.001],
		[-.289,.022,.04,-.002,.0],[-.272,.022,.034,-.002,.0],[-.25,.025,.031,.0,.001],
		[-.238,.027,.032,.0,.0]]
	shape(batch,palm,skin,n*2,-1,Cut.BINDING,.0)
	for i in 4:
		var z := (i-1.5)*.018
		var length: float = [.071,.081,.074,.057][i]*scale
		var bend := .38+i*.122 if not closed else 1.37+.043*i
		var start := Vector3(.002*side,-.308+.004*maxi(0,i-1),z)
		var knuckle := start+Vector3(.0,-.014,z*.04)
		var middle := knuckle+Vector3(-.31*bend*side,-.512+.16*bend,.025)*length
		var tip := middle+Vector3(-.29*side,-.319+.23*bend,.02)*length
		var end := tip+Vector3(-.143*side,-.148+.205*bend,.022)*length
		var widths := [.0115,.011,.0102,.009,.006]
		if i==3:
			widths = [.010,.0095,.0087,.0072,.0042]
		cord(batch,[start,knuckle,middle,tip,end],widths,skin.darkened(.029*i),n)
		if batch.fine and not distant:
			batch.egg(end,Vector3(.0072,.007,.0068),skin,Vector3.ZERO,8)
			if not closed:
				var nail := end.lerp(tip,.43)+Vector3(.003*side,-.0056,.0)
				batch.egg(nail,Vector3(.006,.0017,.0048),skin.lightened(.074),Vector3(.0,.0,.41*side),8)
	var thumb := Vector3(-.036*side,-.33,-.021 if closed else -.04)
	batch.egg(thumb,Vector3(.009,.009,.009),skin,Vector3.ZERO,8)
	cord(batch,[Vector3(.0,-.27,-.015),Vector3(-.012*side,-.29,-.027),
		Vector3(-.021*side,-.308,-.041),thumb.lerp(Vector3(-.021*side,-.308,-.041),.34),thumb],
		[.014,.016,.012,.011,.007],skin,n+2)


static func hairline(batch, size: float, hair: Color, covered: bool, old: bool) -> void:
	var n := 12 if batch.fine else 7
	var m := (8 if covered else 21) if batch.fine else 6
	var part := .006 if covered else .013
	var c := hair
	c.a = .902
	for side: float in [-1.,1.]:
		var grid := []
		var tones := []
		var coords := []
		for j in m+1:
			var u := float(j)/m*(.23 if covered else 1.)
			var lock := PackedVector3Array()
			var tint := PackedColorArray()
			var comb := PackedVector2Array()
			for i in n+1:
				var t := float(i)/n
				var a := t*1.52
				var v := sin(a)
				var wave := sin(31.*u+3.*t)+.67*sin(53.*u-4.*t+side)
				var layer := (.069 if covered else .059)+(.071 if covered else .081)*sin(u*1.92)+.0012*wave
				var x := lerpf(part-.001*side,.093*side,v)+.002*v*wave*side
				var y := .008+layer*cos(a)+(.006+.002*side)*sin(3.41*t)-.003*exp(-5.*t)
				var z := -.102+.13*(1.-cos(1.63*u))-.0011*wave
				z = lerpf(z,-.031+.087*u,v*v)
				if not covered:
					z -= .019*sin(a*2.)+.005*cos(a)
					y += .005*sin(t*4.25+.35*side)
				if j==0:
					z += .011
				if covered and j==m:
					z += .012
					y -= .007
				lock.append(Vector3(x,y,z)*size)
				tint.append(c.darkened(.102+.104*wave+.33*exp(-20.*t)+.18*float(j==0)))
				comb.append(Vector2(u*.189,t*.151))
			grid.append(lock)
			tones.append(tint)
			coords.append(comb)
		panel(batch,grid,tones,coords,side>0.)
		if batch.fine:
			for j in range(1,mini(m,12),2):
				var path: PackedVector3Array = grid[j].duplicate()
				var widths := []
				for k in path.size():
					path[k].z -= .00074
					path[k].y += .0017*sin(k*.95+float(j))-.0038*float(j==1)*sin(PI*k/n)
					widths.append(.00018+.00034*sin(PI*k/n))
				var glint := c.lightened(.054 if old else .018)
				cord(batch,path,widths,glint,4)
		# Tapered loose wisps below the hairline, not over the eyes.
		for j in (3 if batch.fine else 1):
			var offset := Vector3(.002*j*side,.005*j,.008*j)
			cord(batch,[(Vector3(.074*side,.047,-.053)+offset)*size,
				(Vector3(.085*side,.028,-.045)+offset)*size,
				(Vector3(.086*side,.001,-.034)+offset)*size,
				(Vector3(.084*side,-.013,-.024)+offset)*size],
				[.0031,.004,.0021,.0002],hair,n,.63)


static func scarf_front(batch, tone: Color, scale: float, distant := false) -> void:
	var grid := []
	var tones := []
	var coords := []
	var n := (34 if distant else 64) if batch.fine else 28
	var m := 18 if batch.fine and not distant else 11
	for j in n+1:
		var a := PI*(2.*j/n-1.)
		var h := cos(a)
		var x := sin(a)
		var ripple := .003*sin(a*8.+.42)+.003*cos(a*11.)
		var half := (.092+.003*sin(3.*absf(a))+ripple*.71)*(1.017-.347*smoothstep(1.38,2.62,absf(a)))
		var p := Vector3(half*x,.108*h-.016,-.078-.025*h*h+.008*sin(2.*absf(a)))
		var strip := PackedVector3Array()
		var paint := PackedColorArray()
		var pattern := PackedVector2Array()
		for i in m+1:
			var turn := PI*.737*i/m
			var wave := sin(13.*a+turn)+.48*sin(6.*turn+a*.451)
			var tuck := sin(turn)*(.031+.024*h+.0028*wave)
			var q := p+Vector3(x,h,.0)*tuck
			q.x *= 1.-smoothstep(1.46,2.31,turn)
			q.y -= .065*smoothstep(1.39,2.33,turn)-.006*absf(x)-.006*sin(turn)*h
			q.z += .148*(1.-cos(turn))
			strip.append(q*scale)
			paint.append(tone.darkened(.093-.09*wave+.15*smoothstep(1.7,2.24,turn)))
			pattern.append(Vector2(a*.102,turn*.11))
		grid.append(strip)
		tones.append(paint)
		coords.append(pattern)
	# At the crown d/di points backward, d/dj goes to the right.
	panel(batch,grid,tones,coords,true)
	var brim := PackedVector3Array()
	var widths := []
	for row in grid:
		brim.append(row[0])
		widths.append(.0031)
	var trim := tone.darkened(.39)
	trim.a = 1.
	cord(batch,brim,widths,trim,6)
	for s: float in [-1.,1.]:
		var knot := Vector3(.0,-.125,-.099)*scale
		var end := Vector3(.051*s,-.193+.013*s,-.123)*scale
		var border := Vector3(.016*s,.006,.0)
		batch.face(knot+border,knot-border,end-border,end+Vector3(.005,.0,.0),tone)
		cord(batch,[knot,knot.lerp(end,.48)+Vector3.FORWARD*.013,end],[.006,.008,.0003],tone,8,.69)
		batch.egg(knot+Vector3(.008*s,.0,.0),Vector3(.017,.018,.018),tone.darkened(.16),Vector3(0,0,.49*s),10)
		var corner := Vector3(0,-.214,.126)*scale
		batch.face(Vector3(0,.04,.145)*scale,Vector3(.095*s,-.05,.112)*scale,corner+border,corner,tone)


static func shoulder_wrap(batch, wool: Color, distant := false) -> void:
	# Two folded halves. The left tail goes under the right. From the
	# nape the cloth falls in a triangle, staying in the chest bind.
	var n := 14 if distant or not batch.fine else 23
	var m := 8 if distant or not batch.fine else 14
	for s: float in [-1.,1.]:
		var grid := []
		var tones := []
		var coords := []
		var edge := PackedVector3Array()
		var widths := []
		var garment := wool.darkened(.21)
		var thread := garment.darkened(.19)
		thread.a = 1.
		for j in n+1:
			var t := float(j)/n
			var arc := sin(t*PI)
			var line := PackedVector3Array()
			var tint := PackedColorArray()
			var pattern := PackedVector2Array()
			for i in m+1:
				var u := float(i)/m
				var x := lerpf(.218,.091,u)*(1.-t)-(.006+.019*u)*t
				var y := .462+.08*u-.14*t+.024*arc-.012*t*u
				var z := -.094-.012*u-.111*sin(t*1.52)-.016*arc-.009*s*t
				var wave := sin(16.2*u+3.1*t+.74*s)+.47*sin(28.*u+.9*t)
				var p := Vector3(x*s,y+.004*wave+.008*s*t,z-.004*wave)
				p.y += .013*arc-.003*u*u
				if u>.73:
					p.z += .098*(1.-t)*smoothstep(.73,1.,u)
					p.y += .029*(1.-t)*smoothstep(.73,1.,u)
				line.append(p)
				tint.append(garment.darkened(.053-.081*wave+.086*t))
				pattern.append(Vector2(t*.28,u*.135))
			edge.append(line[0])
			widths.append(.0023)
			grid.append(line)
			tones.append(tint)
			coords.append(pattern)
		panel(batch,grid,tones,coords,s<0.)
		cord(batch,edge,widths,thread,5)
		if batch.fine:
			for i in range(1,n-1):
				var p := edge[i]
				var q := p+Vector3(.004*s,-.01-.003*sin(i*1.31),-.001)
				cord(batch,[p,q],[.0011,.00038],thread,4)
		var tail := Vector3(-.004,.321,.171)
		batch.face(Vector3(.232*s,.443,-.032),Vector3(.091*s,.54,.093),tail,Vector3(.16*s,.397,.144),garment)
		batch.face(Vector3(.0,.551,.096),Vector3(.091*s,.54,.093),tail+Vector3(.006,.0,.0),tail,garment)
	batch.egg(Vector3(.0,.345,-.211),Vector3(.024,.024,.021),wool.darkened(.22),Vector3(.0,.0,.32),12)


static func tailored_collar(batch, lining: Color, facing: Color) -> void:
	for s: float in [-1.,1.]:
		var grid := []
		var tones := []
		var coords := []
		var edge := PackedVector3Array()
		var widths := []
		var n := 9 if batch.fine else 6
		for j in n+1:
			var t := float(j)/n
			var line := PackedVector3Array()
			var tint := PackedColorArray()
			var pattern := PackedVector2Array()
			for i in 6:
				var u := i/5.
				var a := Vector3(s*.109,.501,-.09)
				var b := Vector3(s*.067,.422+.006*s,-.151)
				var c := Vector3(s*.079,.555,-.04)
				var d := Vector3(s*.002,.478,-.141)
				var p := a.lerp(b,t).lerp(c.lerp(d,t),u)
				p += Vector3(.012*s,.021,-.023)*sin(PI*t)
				p.z -= .006*sin(PI*u)+.004*s*t
				line.append(p)
				tint.append(facing.darkened(.153*(1.-t)+.146*pow(u,4.)))
				pattern.append(Vector2(t*.119,u*.071))
			edge.append(line[0])
			widths.append(.0017)
			grid.append(line)
			tones.append(tint)
			coords.append(pattern)
		for i in range(1,6):
			edge.append(grid[n][i])
			widths.append(.0017)
		panel(batch,grid,tones,coords,s<0.)
		cord(batch,edge,widths,lining,5)


static func helmet(batch, iron: Color) -> void:
	var grid := []
	var tones := []
	var coords := []
	var shell := [[.137,.151,.0,1.],[.136,.151,.005,1.],[.12,.138,.025,.78],
		[.114,.131,.078,.36],[.099,.116,.127,.0],[.078,.092,.146,.0],
		[.041,.051,.157,.0],[.002,.002,.161,.0]]
	var n := 37 if batch.fine else 19
	for j in shell.size():
		var ring := PackedVector3Array()
		var tint := PackedColorArray()
		var pattern := PackedVector2Array()
		var r: Array = shell[j]
		for i in n+1:
			var a := TAU*i/n
			var brow := lerpf(-.021,.052,smoothstep(-.54,.56,cos(a)))
			ring.append(Vector3(sin(a)*r[0],r[2]+brow*r[3],-cos(a)*r[1]))
			tint.append(iron.darkened(.36 if j==0 else .19 if j<3 else .0))
			pattern.append(Vector2(a*.11,r[2]))
		grid.append(ring)
		tones.append(tint)
		coords.append(pattern)
	panel(batch,grid,tones,coords,false,true)


static func chinstrap(batch, side: float, leather: Color) -> void:
	var p := Vector3(.098*side,.052,-.015)
	var q := Vector3(.068*side,-.066,-.053)
	var r := Vector3(.04*side,-.107,-.061)
	batch.rail(p,q,.012,.008,leather)
	batch.rail(q,r,.012,.008,leather)
	batch.rail(r,Vector3(.0,-.116,-.062),.012,.008,leather)
