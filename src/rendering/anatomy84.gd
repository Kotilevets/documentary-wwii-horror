extends RefCounted
## Neutral limb coordinates, in metres relative to the pelvis. The face,
## luggage and the gestures with separate palm controls retain their pivots.
const Cloth := preload("res://src/rendering/cloth83.gd")
const REST := [
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3(-.171,.454,0), Vector3(-.171,.144,0),
	Vector3(.171,.454,0), Vector3(.171,.144,0),
	Vector3(-.092,0,0), Vector3(-.092,-.412,0), Vector3(-.092,-.824,0),
	Vector3(.092,0,0), Vector3(.092,-.412,0), Vector3(.092,-.824,0)
]


# A broad yoke at the neck narrows over the outside of the shoulder.
# Keep the front placket, belts and anything held against the chest in place.
static func trunk(p: Vector3, build: float, small: bool) -> Vector3:
	var z := p.z
	var side := smoothstep(.055,.185,absf(p.x))
	var shoulder := smoothstep(.325,.476,p.y)
	var waist := 1.-smoothstep(.056,.178,absf(p.y-.177))
	var hips := 1.-smoothstep(.013,.127,absf(p.y+.023))
	var child := float(small)
	p.x *= 1.-side*(.041+.029*child+.025*waist+(.061+.45*(1.-build))*shoulder-.034*hips)
	p.y -= side*(.011+.007*child)*shoulder
	p.y -= .012*smoothstep(.096,.177,absf(p.x))*smoothstep(.428,.506,p.y)
	p.y -= .012*shoulder*smoothstep(.376,.491,p.y)*smoothstep(.0,.11,-z)
	p.z += side*(.011+.008*child)*smoothstep(-.097,-.02,p.y)*(1.-smoothstep(.34,.48,p.y))*smoothstep(.0,.122,-z)
	p.z -= (.014+.01*child)*smoothstep(.018,.138,z)*(1.-smoothstep(.039,.23,absf(p.y-.189)))
	# A shallow channel over the spine, with two planes over the scapulae.
	var ridge := smoothstep(.052,.109,z)*(1.-smoothstep(.034,.151,absf(p.y-.37)))
	p.z += ridge*(-.01+.016*sin(PI*clampf(absf(p.x)/.19,0.,1.)))
	return p


static func neck(batch, skin: Color) -> void:
	var scale: float = batch.frame_width
	var rows := [[.46,.079,.063,.0,.0],[.529,.066,.059,-.002,.0],
		[.548,.062,.059,-.004,.0],[.569,.054,.054,-.008,.0],
		[.582,.051,.056,-.011,.0],[.603,.051,.059,-.012,.0],
		[.623,.054,.061,-.013,.0],[.646,.057,.058,-.014,.0]]
	for row in rows:
		row[1] *= scale
		row[2] *= .27+.73*scale
	Cloth.shape(batch,rows,skin,22 if batch.fine else 12,-1,Cloth.Cut.BINDING,.0)


# Continuous top sleeve and forearm. The elbow crease and the back of the
# elbow cross the bind seam with different falloff. Keep the cuff rigid.
static func arm(batch, side: float, cloth: Color, light: bool, patch: bool, distant: bool, wrist := false) -> void:
	var n := (14 if distant else 23) if batch.fine else 11
	var scale: float = batch.frame_width*(.93 if light else 1.)
	var rows := [[-.55,.037,.039,0,.001],[-.536,.047,.048,.0,.002],[-.52,.053,.055,.0,.003],
		[-.506,.051,.051,.001,.002],[-.49,.053,.058,.0,.004],[-.467,.056,.055,.001,.003],
		[-.448,.055,.06,.0,.003],[-.422,.062,.063,-.002,.004],[-.398,.062,.064,.0,.004],
		[-.365,.064,.066,.002,.003],[-.347,.059,.063,.003,.003],[-.331,.059,.058,.003,.003],
		[-.315,.06,.063,.004,.002],[-.304,.059,.061,.003,.003],[-.284,.057,.056,.002,.004],
		[-.263,.059,.06,.0,.003],[-.248,.058,.059,.0,.002],[-.229,.062,.061,-.002,.003],
		[-.195,.06,.062,-.002,.002],[-.151,.063,.068,-.002,.002],[-.107,.065,.072,0,.002],
		[-.064,.069,.081,.0,.003],[-.022,.071,.085,.003,.003],[.003,.069,.086,0,.002],
		[.024,.062,.078,.0,.001],[.039,.054,.068,0,.001],[.053,.039,.049,0,.001],
		[.064,.022,.028,.0,.0],[.071,.003,.004,.0,.0]]
	for row in rows:
		row[1] *= scale
		row[2] *= scale
	Cloth.shape(batch,rows,cloth,n,12,Cloth.Cut.SLEEVE,1.63*side,patch)
	batch._bind(4 if side<.0 else 6)
	var cuff := [[-.258,.027,.03,.0,.0],[-.257,.043,.045,0,.001],[-.252,.046,.048,.0,.001],
		[-.225,.047,.05,.0,.002],[-.22,.049,.051,0,.0],[-.217,.041,.045,0,.001]]
	Cloth.shape(batch,cuff,cloth.darkened(.19),n,2,Cloth.Cut.BINDING,.0)
	if batch.fine:
		batch.egg(Vector3(.037*side,-.237,-.028),Vector3(.004,.006,.006),Color(.051,.039,.028,.95),Vector3.ZERO,8)
		if light:
			batch.tube(Vector3.DOWN*.256,Vector3.DOWN*.265,.037,Color(.31,.245,.173),.036,12)
	if wrist:
		batch.tube(Vector3.DOWN*.25,Vector3.DOWN*.324,.031,Color(.344,.344,.344,.665),.024,12)


# The metacarpals fan from the carpus. Shorter outer fingers leave an
# oblique row of knuckles. The thumb opposes the palm from the radial side.
static func hand(batch, side: float, skin: Color, closed: bool, distant := false) -> void:
	var n := 8 if batch.fine and not distant else 6
	var scale := .94 if distant else 1.
	var tone := skin
	if skin.a>.98:
		tone.a=.665
	var palm := [[-.329,.006,.022,.002,.0],[-.322,.012,.036,.0,.0],[-.313,.014,.04,.0,.0],
		[-.299,.016,.04,-.002,.0],[-.281,.02,.036,-.002,.0],[-.267,.02,.031,.0,.0],
		[-.249,.023,.029,.0,.0],[-.239,.025,.031,.0,.0]]
	_palm(batch,side,palm,tone,40 if batch.fine and not distant else 14)
	var pads := tone.lerp(Color(tone.r*1.03,tone.g*.84,tone.b*.81,tone.a),.7)
	for i in 4:
		var z := (i-1.5)*.0185
		var length: float = [.072,.081,.074,.057][i]*scale
		var bend := .39+i*.126 if not closed else 1.37+.043*i
		var start := Vector3(.002*side,-.304+.004*maxi(0,i-1),z)
		var knuckle := start+Vector3(.0,-.018,z*.04)
		var middle := knuckle+Vector3(-.31*bend*side,-.512+.16*bend,.025)*length
		var tip := middle+Vector3(-.29*side,-.319+.23*bend,.02)*length
		var end := tip+Vector3(-.143*side,-.148+.205*bend,.022)*length
		var r := .0093 if i==3 else .0104
		var path := PackedVector3Array([start,knuckle,middle.lerp(knuckle,.2),middle,
				middle.lerp(tip,.16),tip,tip.lerp(end,.53),end,end+(end-tip).normalized()*.004])
		var widths := [r*1.09,r,r*.86,r*.935,r*.858,r*.791,r*.728,r*.61,.0003]
		if not closed and not distant:
			batch.finger_side=side
		Cloth.cord(batch,path,widths,pads.darkened(.024*i),n)
		if batch.fine and not distant and not closed:
			var tangent := tip.direction_to(end)
			var normal := Vector3(-side*tangent.y,side*tangent.x,.0)
			var nail := end.lerp(tip,.34)+normal*.0062
			batch.egg(nail,Vector3(.0012,.0057,.0049),tone.lightened(.094),Vector3(.0,.0,atan2(-tangent.x,tangent.y)),8)
		batch.finger_side=0.
	var thumb := Vector3(-.036*side,-.33,-.021 if closed else -.04)
	batch.egg(Vector3(-.009*side,-.285,-.021),Vector3(.017,.027,.018),tone,Vector3(.22,.0,-.27*side),n)
	var first := Vector3(-.021*side,-.308,-.041)
	Cloth.cord(batch,[Vector3(.0,-.27,-.015),Vector3(-.012*side,-.29,-.027),
		first,thumb.lerp(first,.55),thumb,thumb+first.direction_to(thumb)*.005],
		[.014,.016,.012,.011,.0085,.0003],pads,n+2)


# Model the shallow tendons within the dorsal surface. At the wrist their
# paths converge and at the knuckles they spread to the finger centres.
static func _palm(batch, side: float, rows: Array, tone: Color, n: int) -> void:
	var grid := []
	var tones := []
	var coords := []
	for row in rows:
		var y: float = row[0]
		var line := PackedVector3Array()
		var tint := PackedColorArray()
		var pattern := PackedVector2Array()
		var spread := .48+.52*smoothstep(.25,.316,-y)
		var strength := smoothstep(.247,.29,-y)*(1.-smoothstep(.316,.331,-y))
		for j in n+1:
			var a := TAU*j/n
			var x: float = row[1]*sin(a)
			var z: float = row[3]-row[2]*cos(a)
			var ridge := .0
			for i in 4:
				var d := (z-(i-1.5)*.0185*spread)*163.
				ridge=maxf(ridge,exp(-d*d))
			var back := smoothstep(.0,.009,x*side)*strength
			x += (.0014+.0038*smoothstep(.29,.316,-y))*ridge*back*side
			line.append(Vector3(x,y,z))
			tint.append(tone.darkened(.082*(1.-ridge)*back+.047*strength))
			pattern.append(Vector2(a*.03,y))
		grid.append(line)
		tones.append(tint)
		coords.append(pattern)
	Cloth.panel(batch,grid,tones,coords,false,true)


# One leg panel passes behind the kneecap and down the shin. Leave extra
# room behind the thigh for a deep bend. The boot shaft overlaps the cloth.
static func leg(batch, side: float, fabric: Color, leather: Color, sole: Color,
		boot: float, young: bool, distant := false) -> void:
	var j := 0 if side<.0 else 1
	batch._bind(7+3*j)
	var n := (15 if distant else 21) if batch.fine else 10
	var rows := [[-.765,.045,.051,.003,.001],[-.722,.05,.058,.004,.002],
		[-.699,.056,.059,.006,.003],[-.676,.058,.059,.009,.003],
		[-.658,.06,.062,.01,.004],[-.631,.065,.066,.013,.003],
		[-.61,.066,.069,.015,.003],[-.578,.069,.071,.017,.003],
		[-.553,.071,.074,.017,.004],[-.526,.072,.076,.015,.003],
		[-.503,.07,.07,.011,.003],[-.468,.066,.067,.006,.003],
		[-.448,.064,.067,.002,.003],[-.433,.064,.067,-.002,.003],
		[-.418,.064,.067,-.004,.003],[-.403,.064,.067,-.004,.003],
		[-.389,.064,.064,-.003,.003],[-.369,.065,.066,-.002,.003],
		[-.344,.068,.071,-.001,.003],[-.314,.069,.073,.001,.004],
		[-.263,.074,.078,.002,.003],[-.216,.076,.084,.003,.004],
		[-.175,.081,.087,.004,.004],[-.132,.087,.09,.007,.003],
		[-.075,.09,.095,.006,.002],[-.014,.092,.098,.005,.002],[.038,.086,.093,.003,.001]]
	var width: float = minf(1.05,batch.frame_width+.038)
	for row in rows:
		var enter := smoothstep(.394+boot,.431+boot,-float(row[0]))
		row[1] *= width*(1.-.39*enter)
		row[2] *= width*(1.-.39*enter)
		row[3] *= 1.-.66*enter
	Cloth.shape(batch,rows,fabric,n,14,Cloth.Cut.LEG,side)
	batch._bind(8+3*j)
	var height := .412-boot
	var shaft := [[-.421,.045,.048,0,.001],[-.395,.046,.048,.004,.001],
		[-.381,.047,.051,.004,.001],[-.365,.044,.048,.004,.001],
		[-.35,.052,.054,.004,.002],[-.341,.048,.052,.003,.001],
		[-.334,.052,.056,.003,.002]]
	var top := .059 if boot>.3 else .069 if boot>.16 else .078
	if height>.16:
		shaft.append([-.267,.06,.062,.009,.002])
	if height>.27:
		shaft.append([-.194,.074,.078,.014,.002])
	shaft.append_array([[-boot-.014,top,.005+top,.009,.001],[-boot-.011,top+.003,.008+top,.009,.001],
		[-boot-.003,.003+top,.008+top,.009,.001],[-boot,top,.005+top,.009,.001],
		[-boot-.005,.05,.054,.009,.0],[-boot-.027,.034,.038,.009,.0]])
	var hide := leather
	hide.a=1.
	Cloth.shape(batch,shaft,hide,n,6,Cloth.Cut.BINDING,.0)
	batch._bind(9+3*j)
	_boot(batch,side,leather,sole,n,young,boot>.3)


# The sole touches the ground at the heel and at the ball. Motion.shoe()
# rolls around those same two points, (-79,58) and (-79,-171) millimetres.
static func _boot(batch, side: float, leather: Color, sole: Color, n: int, young: bool, laces: bool) -> void:
	var grid := []
	var tones := []
	var coords := []
	var ox := -.005*side
	var width := .95 if young else 1.
	# Height, half width, toe, heel and colour.
	var rows := [[-.078,.005,-.059,-.05,sole],[-.079,.054,-.187,.063,sole],
		[-.077,.059,-.192,.065,sole],[-.066,.061,-.193,.064,sole],
		[-.063,.06,-.194,.065,leather.darkened(.21)],[-.061,.06,-.193,.064,sole],
		[-.058,.056,-.188,.061,leather.darkened(.22)],[-.055,.055,-.186,.06,leather],
		[-.04,.057,-.184,.058,leather],[-.022,.056,-.178,.058,leather],
		[-.009,.055,-.161,.057,leather],[.001,.054,-.131,.056,leather],
		[.009,.05,-.095,.055,leather],[.028,.049,-.068,.054,leather],
		[.049,.046,-.057,.053,leather],[.061,.045,-.052,.049,leather],
		[.065,.024,-.027,.043,leather.darkened(.28)]]
	for j in rows.size():
		var r: Array=rows[j]
		var line := PackedVector3Array()
		var tint := PackedColorArray()
		var pattern := PackedVector2Array()
		for i in n+1:
			var a := TAU*i/n
			var x := sin(a)
			var z: float = lerpf(r[2],r[3],.5-.5*cos(a))
			var toe := smoothstep(.053,.169,-z)
			var recess := (1.-smoothstep(.0,.072,absf(z+.021)))*smoothstep(-.72,.52,-side*x)
			var rad: float=r[1]*width*(1.-.24*recess-.12*smoothstep(.0,.05,z))
			var h: float = r[0]
			h += .007*smoothstep(.171,.191,-z)+.009*smoothstep(.058,.068,z)
			h += .007*recess*(1.-smoothstep(-.078,-.01,h))
			var crease := (1.-smoothstep(.004,.029,absf(z+.114+.006*x)))*(1.-smoothstep(.006,.026,absf(h)))
			h += .0017*sin(296.*z+2.*x)*crease
			line.append(Vector3(rad*signf(x)*pow(absf(x),.72)+ox*toe,h,z))
			tint.append(r[4].darkened(.14*crease+.049*sin(3.*a)))
			pattern.append(Vector2(a*.081,h))
		grid.append(line)
		tones.append(tint)
		coords.append(pattern)
	Cloth.panel(batch,grid,tones,coords,false,true)
	if laces and batch.fine:
		for i in 4:
			var z := -.063-i*.016
			var y := .027-i*.0061
			var p := Vector3(-.031,y-.012,z)
			var q := Vector3(.031,y-.013,z-.008)
			Cloth.cord(batch,[p,Vector3(0.,y,z),q],[.0023,.0021,.0023],leather.lightened(.049),5)
