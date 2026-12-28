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
	return preload("res://src/rendering/shoulders102.gd").torso(p,build,small)


static func neck(batch, skin: Color) -> void:
	var scale: float = batch.frame_width
	var rows := [[.46,.079,.063,.0,.0],[.529,.066,.059,-.002,.0],
		[.548,.061,.059,-.006,.0],[.569,.054,.054,-.012,.0],
		[.582,.050,.054,-.015,.0],[.603,.048,.052,-.015,.0],
		[.623,.046,.048,-.014,.0],[.646,.042,.044,-.014,.0]]
	for row in rows:
		# Leave only the lining inside the collar. The animated skin now
		# reaches into this opening from the single head surface.
		var lining := 1.-.68*smoothstep(.494,.573,float(row[0]))
		row[1] *= scale*lining
		row[2] *= (.27+.73*scale)*lining
	# Reserve a separate UNORM8 slot from the hand, nail and shirt.
	skin.a=173./255.
	Cloth.shape(batch,rows,skin,30 if batch.fine else 16,-1,Cloth.Cut.BINDING,.0)


# Continuous top sleeve and forearm. The elbow crease and the back of the
# elbow cross the bind seam with different falloff. Keep the cuff rigid.
static func arm(batch, side: float, cloth: Color, light: bool, patch: bool, distant: bool, wrist := false) -> void:
	var n := (16 if distant else 28) if batch.fine else 14
	var scale: float = batch.frame_width*(.93 if light else 1.)
	# Return the same fabric around the wrist. The cuff and both piping
	# rings now share vertices with the sleeve all the way to the shoulder.
	var rows := [[-.563,.026,.028,.0,.0],[-.568,.032,.035,.0,.0],
		[-.568,.041,.044,.0,.0],[-.565,.046,.048,.0,.0],[-.561,.047,.049,.0,.0005],
		[-.542,.048,.050,.0,.001],[-.535,.048,.05,.0,.001],[-.532,.05,.052,.0,.0005],
		[-.529,.05,.052,.0,.0005],[-.527,.047,.049,.0,.0005],[-.52,.053,.055,.0,.002],
		[-.506,.051,.051,.001,.002],[-.49,.053,.058,.0,.004],[-.467,.056,.055,.001,.003],
		[-.448,.055,.06,.0,.003],[-.422,.062,.063,-.002,.004],[-.398,.062,.064,.0,.004],
		[-.365,.064,.066,.002,.003],[-.347,.059,.063,.003,.003],[-.331,.059,.058,.003,.003],
		[-.315,.06,.063,.004,.002],[-.304,.059,.061,.003,.003],[-.284,.057,.056,.002,.004],
		[-.263,.059,.06,.0,.003],[-.248,.058,.059,.0,.002],[-.229,.062,.061,-.002,.003],
		[-.195,.06,.062,-.002,.002],[-.151,.063,.068,-.002,.002],[-.107,.065,.072,0,.002],
		[-.082,.067,.076,.0,.002],[-.064,.069,.081,.0,.002],[-.044,.070,.083,.002,.0015],
		[-.022,.071,.085,.003,.001],[.003,.069,.086,0,.001],[.016,.067,.083,0,.001],
		[.028,.062,.076,.0,.0006],[.039,.054,.068,0,.0005],[.047,.047,.059,0,.0004],
		[.055,.037,.047,0,.0003],[.062,.026,.033,.0,.0],[.067,.015,.019,.0,.0],[.069,.002,.003,.0,.0]]
	for row in rows:
		var fit := lerpf(maxf(.94,scale),scale,smoothstep(-.527,-.456,float(row[0])))
		row[1] *= fit
		row[2] *= fit
	Cloth.shape(batch,rows,cloth,n,12,Cloth.Cut.SLEEVE,1.63*side,patch)
	if batch.fine:
		# Share the sleeve's twist chart with the stud and inner linen.
		# The skin underneath retains its independent hand bind.
		batch.egg(Vector3(.037*side,-.547,-.028),Vector3(.004,.006,.006),Color(.051,.039,.028,.95),Vector3.ZERO,8)
		if light:
			batch.tube(Vector3.DOWN*.566,Vector3.DOWN*.575,.037,Color(.31,.245,.173),.036,12)
	batch._bind(4 if side<.0 else 6)
	if wrist:
		Cloth.cord(batch,[Vector3.DOWN*.249,Vector3.DOWN*.266,Vector3.DOWN*.298,
				Vector3.DOWN*.316,Vector3.DOWN*.329,Vector3.DOWN*.335],
				[.029,.026,.023,.021,.015,.001],Color(.344,.344,.344,.665),14,1.,side)


const Palm := preload("res://src/rendering/palm87.gd")


# Grasped objects share the bind of the hand. For a moving sleeve, the
# last short length of wrist follows the bones under the fixed palm.
static func hand(batch, side: float, skin: Color, form: int, distant := false) -> void:
	if form in [Palm.Form.STOCK,Palm.Form.BUNDLE,Palm.Form.COVER]:
		# Extend the wrist inside the cuff return and bury its other end
		# in the heel of the held hand. The moving rim cannot uncover a gap.
		var glove := form==Palm.Form.STOCK
		var tissue := skin.darkened(.11 if glove else .025)
		if not glove: tissue.a=169./255.
		Cloth.cord(batch,[Vector3.DOWN*.227,Vector3.DOWN*.244,Vector3.DOWN*.255,
				Vector3.DOWN*.267,Vector3.DOWN*.278,Vector3.DOWN*.291,Vector3.DOWN*.303],
				[.03,.027,.023,.019,.015,.009,.001],tissue,18,.91,.0 if glove else side,side)
		batch._bind(0 if form==Palm.Form.COVER else 2)
	Palm.build(batch,side,skin,form,distant)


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
