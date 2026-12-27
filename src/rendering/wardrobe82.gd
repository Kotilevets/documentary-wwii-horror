extends "res://src/rendering/village_people.gd".Pattern
## Tailored sections share the thirteen bones and one indexed draw call.
## Cloth coordinates live on the rest surface. Don't tie print or dirt
## to the camera or to the world as people talk, turn or lift their arms.
const FACES := preload("res://src/rendering/street_portrait.gd")
const HAND := Color(.377,.257,.185)
const LEATHER := Color(.059,.038,.025,.954)
const METAL := Color(.201,.165,.102,.958)
const LINEN := Color(.491,.391,.271)
const BLACK := Color(.022,.019,.016)
const HAIR := Color(.054,.029,.017,.899)
const PALETTE := {
	"grandma":[Color(.081,.059,.042),Color(.465,.369,.254)],
	"mother":[Color(.081,.128,.116),Color(.227,.075,.042)],
	"teacher":[Color(.054,.061,.071),Color(.226,.167,.128)],
	"girl":[Color(.158,.059,.047),Color(.406,.305,.185)],
	"boy":[Color(.163,.132,.093),Color(.076,.061,.042)],
	"neighbour":[Color(.093,.069,.055),Color(.141,.118,.098)],
	"guard":[Color(.061,.076,.064),Color(.061,.069,.056)],
	"father":[Color(.074,.112,.099),Color(.082,.069,.054)]
}
# Local identity, not a reconstruction of named witnesses. Keep the
# schoolchildren's clothes consistent between October and the return.
const WARDROBE := {
	"Лиза":[Color(.124,.077,.06),Color(.324,.262,.155)],
	"Дуня":[Color(.194,.151,.093),Color(.492,.344,.212)],
	"Митя":[Color(.128,.127,.097),Color(.162,.091,.053)],
	"Вера":[Color(.089,.107,.099),Color(.217,.084,.049)],
	"Сашка":[Color(.183,.132,.071),Color(.058,.051,.041)],
	"Егор":[Color(.107,.102,.069),Color(.086,.072,.062)],
	"Мельник":[Color(.153,.132,.111),Color(.139,.113,.082)],
	"Нюра":[Color(.364,.289,.188),Color(.534,.462,.331)],
	"Тётя Поля":[Color(.063,.074,.077),Color(.225,.151,.122)]
}
var person := ""
var young := false
var which := 0
var light := false
var name_tag := ""
var head_wrap := false
var sewing_hem := false


func point(at: Vector3, normal: Vector3, uv: Vector2, c: Color) -> void:
	if sewing_hem:
		var drop := clampf((.02-at.y)*2.97,.0,1.)
		var portion := drop*smoothstep(.019,.087,-at.z)
		surface.set_bones(PackedInt32Array([0,2,0,0]))
		surface.set_weights(PackedFloat32Array([1.-portion,portion,.0,.0]))
	# Keep the mm coordinates of skin, irises and lids untouched.
	if c.a>=.65 and c.a<.819:
		uv = Vector2(at.x+.28*at.z,at.y+.42*at.z)
	super.point(at,normal,uv,c)


func sew(id: String, cut: int, quality: int, wardrobe := "", summer := false) -> ArrayMesh:
	person = id
	name_tag = wardrobe
	fine = quality>0
	which = cut
	guard = person=="guard"
	young = person in ["boy","girl"]
	kerchief = person in ["grandma","mother","girl"]
	head_wrap = person in ["grandma","mother"] or name_tag in ["Нюра","Дуня","Вера","Сторожиха","Женщина с рынка","Женщина с подводы"]
	light = summer and not guard
	role = 0 if guard else 1
	var colors: Array = WARDROBE.get(name_tag,PALETTE[id])
	coat = colors[0]*(.89+.09*cut)
	scarf = colors[1]*(1.09-.09*cut)
	if light and not kerchief and person!="teacher":
		coat = coat.lerp(LINEN,.31 if person=="boy" else .62)
	coat.a = .785 if light and (young or kerchief) else .854 if not light and person in ["father","boy","neighbour"] else 1.
	scarf.a = .711 if head_wrap and person!="grandma" else .789 if person in ["boy","grandma"] else 1.
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bind(0)
	sewing_hem = not guard
	if guard:
		_jacket()
		_webbing()
	else:
		_dress()
	sewing_hem = false
	_bind(1)
	_head()
	if guard:
		_bind(2)
		_sling()
	for j in 2:
		_limb(j)
	return surface.commit()


# A loft of elliptical rings. Width, depth and off-centre cut vary from
# ring to ring. The final parameter controls pleat depth in metres.
func _cut(r: Array, a: float) -> Vector3:
	var h: float = r[0]
	var wrinkle := .65*sin(a*12.+.255*which+h*4.)+.35*sin(a*19.-h*5.)
	var d: float = r[4]*wrinkle
	return Vector3((r[1]+d)*sin(a),h,r[3]-(r[2]+d)*cos(a))


func _loft(rows: Array, cloth: Color, steps: int, seam := -1) -> void:
	var start := count
	var n := steps if fine else maxi(10,roundi(steps*.56))
	for j in rows.size():
		var r: Array = rows[j]
		for i in n+1:
			var a := TAU*i/n
			var p := _cut(r,a)
			var tangent := _cut(r,a+.01)-_cut(r,a-.01)
			var rise := _cut(rows[mini(j+1,rows.size()-1)],a)-_cut(rows[maxi(0,j-1)],a)
			var normal := rise.cross(tangent).normalized()
			var shade := .14 if j==seam else .033+.024*sin(a*12.+p.y*4.)
			point(p,normal,Vector2(a*float(rows[0][1]),p.y),cloth.darkened(shade))
			if i and j:
				var k := start+j*(n+1)+i
				for idx: int in [k-n-2,k-n-1,k,k-n-2,k,k-1]:
					surface.add_index(idx)


func _button(p: Vector3, r: float) -> void:
	egg(p,Vector3(r,r,.0036),BLACK,Vector3.ZERO,10)
	egg(p+Vector3.FORWARD*.0028,Vector3(.68*r,.68*r,.0024),METAL.darkened(.29),Vector3.ZERO,8)
	if fine:
		tube(p+Vector3(-.003,0,-.005),p+Vector3(.003,0,-.005),.00084,LINEN,.00084,5)


func _dress() -> void:
	var skirt := kerchief or person=="teacher"
	var hem := (-.376 if young else -.461) if skirt else (-.113 if light else -.149)
	var width := (.234 if young else .249) if skirt else .197
	var depth := .203 if skirt else .164
	var trim := coat.darkened(.34)
	var body := [[hem,width,depth,.016,.018],[hem+.009,width+.002,depth+.003,.016,.018],
		[hem+.036,width-.003,depth,.015,.017],[-.094,.199,.166,.006,.008],
		[-.029,.192,.153,.006,.009],[.034,.183,.148,.0,.009],
		[.102,.154,.132,.0,.003],[.131,.162,.136,.0,.008],
		[.156,.168,.138,.0,.006],[.248,.17,.154,-.008,.005],
		[.342,.174,.147,-.012,.003],[.438,.192,.127,-.009,.004],
		[.483,.19,.111,.0,.002],[.523,.141,.095,.0,.002],
		[.55,.09,.078,.0,.0],[.557,.055,.064,.0,.0]]
	_loft(body,coat,56,1)
	var under := coat.darkened(.66)
	egg(Vector3(.0,hem+.01,.016),Vector3(width*.98,.013,depth),under,Vector3.ZERO,15)
	tube(Vector3(.0,.5,.0),Vector3(.0,.655,-.029),.061,HAND,.057,16)
	var facing := LINEN.darkened(.16) if person=="teacher" or (young and light) else trim
	_loft([[.499,.127,.121,-.015,.002],[.53,.125,.11,-.016,.002],
		[.555,.101,.095,-.014,.002],[.578,.082,.081,-.011,.002],
		[.582,.068,.071,-.011,.002],[.58,.048,.057,-.016,.002]],facing,37,4)
	# Collar points fold over the neck, while the button placket follows
	# the chest and narrows again above the waist.
	for side: float in [-1.,1.]:
		var a := Vector3(side*.089,.55,-.093)
		var b := Vector3(side*.111,.507,-.109)
		var c := Vector3(side*.059,.461,-.154)
		var d := Vector3(side*.005,.512,-.141)
		face(a,b,c,d,facing)
		face(a,d,Vector3(.003*side,.573,-.114),Vector3(.069*side,.571,-.093),facing.darkened(.12))
		wire([b,c,d],.0021,facing.darkened(.33))
	var centre := .038 if not skirt and light else .005
	var previous := Vector3(centre,.502,-.134)
	for i in 5:
		var z: float = [-.142,-.164,-.175,-.159,-.146][i]
		var p := Vector3(centre,.465-i*.085,z)
		rail(previous,p,.024,.004,coat.darkened(.185))
		_button(p+Vector3.FORWARD*.005,.0085 if light else .011)
		previous = p
	if skirt:
		if person=="teacher" and not head_wrap:
			_book()
		elif person in ["mother","grandma"]:
			if head_wrap and not light:
				_shawl()
			if name_tag in ["Лиза","Женщина из шалаша","Женщина с подводы"]:
				_pockets()
			else:
				_apron()
		elif not light:
			_pockets()
		if young:
			_loft([[.084,.166,.143,.0,.002],[.113,.168,.146,.0,.003]],trim,35,0)
		return
	if not light:
		_pockets()
	# Narrow adult belt or woven child's tie.
	if person=="boy" and not light:
		return
	var belt := Color(.127,.047,.021,.78) if light else LEATHER
	_loft([[.083,.165,.146,0,.0],[.087,.167,.148,0,.0],[.115,.168,.149,0,.0],[.121,.167,.147,0,.0]],belt,38,1)
	if light:
		rail(Vector3(-.09,.106,-.13),Vector3(-.114,-.099,-.164),.028,.009,belt)
	else:
		box(Vector3(.0,.101,-.15),Vector3(.06,.046,.008),METAL)
		box(Vector3(.0,.101,-.156),Vector3(.048,.03,.004),LEATHER)


func _pockets() -> void:
	for s: float in [-1.,1.]:
		var a := Vector3(.048*s,.067,-.157)
		var b := Vector3(.152*s,.063,-.093)
		var c := Vector3(.159*s,-.056,-.101)
		var d := Vector3(.051*s,-.068,-.174)
		face(a,b,c,d,coat.darkened(.115))
		wire([a,d,c,b],.0018,coat.lightened(.011))
		face(a+Vector3.FORWARD*.004,b+Vector3.FORWARD*.004,b.lerp(c,.25)+Vector3.FORWARD*.011,a.lerp(d,.25)+Vector3.FORWARD*.011,coat.darkened(.22))


func _book() -> void:
	var axes := Basis.from_euler(Vector3(.19,.0,-.214))
	var p := Vector3(.134,.252,-.167)
	box(p,Vector3(.151,.216,.026),Color(.039,.071,.068),axes)
	box(p+axes*Vector3(.002,.0,-.002),Vector3(.151,.21,.019),LINEN,axes)
	box(p+axes*Vector3(.0,.045,-.014),Vector3(.081,.042,.002),LINEN,axes)
	for i in 3:
		box(p+axes*Vector3(.0,.054-i*.009,-.016),Vector3(.061,.002,.001),LEATHER,axes)


func _apron() -> void:
	var linen := coat.lightened(.107 if person=="grandma" else .063)
	linen.a = 1.
	var rows := [[-.35,.188,.207,.008],[-.332,.188,.207,.008],
		[-.326,.187,.209,.009],[-.288,.191,.202,.009],[-.088,.158,.17,.004],[.069,.135,.146,.002]]
	for k in range(rows.size()-1):
		var shade := scarf.darkened(.36) if k==1 else linen
		for i in 22:
			var a := i/11.-1.
			var b := a+1./11.
			face(_apron_pt(rows[k],a),_apron_pt(rows[k+1],a),_apron_pt(rows[k+1],b),_apron_pt(rows[k],b),shade)
	_loft([[.052,.177,.169,.0,.001],[.074,.175,.164,.0,.002]],linen,37,0)
	for s: float in [-1.,1.]:
		rail(Vector3(.0,.061,.17),Vector3(s*.091,-.135,.194),.028,.014,linen)


func _apron_pt(r: Array, t: float) -> Vector3:
	var y: float = r[0]
	return Vector3(r[1]*t,y,r[3]-r[2]*sqrt(1.-.741*t*t)-.009*sin(t*16.+y*4.)-.025)


func _shawl() -> void:
	for s: float in [-1.,1.]:
		var tint := scarf.darkened(.23)
		var last: Vector3
		var prev: Vector3
		var wrap: Vector3
		for i in 15:
			var t := i/14.
			var p := Vector3(.197*s*(1.-t),.502+.035*sin(t*PI)-.164*t,-.103-.098*sin(t*1.52))
			var q := p+Vector3(.036*s*(1.-t),-.073+.037*t,-.001+.005*sin(t*PI*7.))
			var over := Vector3((.217-.201*t)*s,.519-.115*t*t+.033*sin(t*PI),.002-.174*sin(1.43*t))
			if i:
				face(last,p,q,prev,tint.darkened(.056*sin(PI*t*7.)))
				face(wrap,over,p,last,tint.darkened(.11))
				tube(last,p,.0024,tint.darkened(.41),.0024,6)
				tube(prev,q,.0026,LINEN,.0026,5)
			last = p
			prev = q
			wrap = over
		face(Vector3(.179*s,.469,-.059),Vector3(.095*s,.535,.096),Vector3(.0,.311,.172),Vector3(.161*s,.391,.138),tint)
	egg(Vector3(0,.327,-.178),Vector3(.025,.027,.02),scarf,Vector3.ZERO,11)


func _webbing() -> void:
	for s: float in [-1.,1.]:
		var strap := Vector3(.138*s,.317,-.127)
		box(strap,Vector3(.041,.032,.011),METAL.darkened(.36))
		box(strap+Vector3.FORWARD*.006,Vector3(.031,.018,.006),LEATHER)
		for j in 3:
			var p := Vector3((.104+.037*j)*s,.123,-.164)
			box(p,Vector3(.034,.079,.025),LEATHER)
			box(p+Vector3(0,.022,-.013),Vector3(.036,.024,.008),BLACK)
			_button(p+Vector3(.0,.011,-.017),.0042)


func _rim(row: Array, a: float) -> Vector3:
	var brow := lerpf(-.021,.052,smoothstep(-.54,.56,cos(a)))
	return Vector3(sin(a)*row[0],row[2]+brow*row[3],-cos(a)*row[1])

func _head() -> void:
	if guard:
		FACES.mount(self,1 if which!=2 else 4,1.,false,false,person,fine)
		var iron := Color(.044,.051,.041)
		# Cut the front rim higher than the nape to clear both pupils.
		var shell := [[.137,.151,.0,1.],[.136,.151,.005,1.],[.119,.136,.034,.76],
				[.114,.131,.078,.36],[.099,.116,.127,.0],[.078,.092,.146,.0],
				[.041,.051,.157,.0],[.002,.002,.161,.0]]
		for k in range(shell.size()-1):
			for i in 32:
				var a := TAU*i/32.
				var b := a+TAU/32.
				face(_rim(shell[k],a),_rim(shell[k+1],a),_rim(shell[k+1],b),_rim(shell[k],b),
						iron.darkened(.29) if k==0 else iron)
		for s: float in [-1.,1.]:
			rail(Vector3(.098*s,.061,-.012),Vector3(.06*s,-.097,-.049),.011,.012,BLACK)
			egg(Vector3(.114*s,.081,.012),Vector3(.01,.009,.009),LEATHER,Vector3.ZERO,9)
		return
	var style := 2 if person=="grandma" else 3 if young else 4 if person=="teacher" else which
	if name_tag in ["Дуня","Митя","Вера","Лиза","Егор"]:
		style = 0 if young else 1
	var size := 1.106 if young else 1.
	FACES.mount(self,style,size,young,kerchief,person,fine)
	var hair := HAIR.lightened(.011*which)
	if name_tag in ["Митя","Вера","Мельник"]:
		hair = Color(.127,.081,.034,.901)
	if person=="grandma":
		hair = Color(.213,.184,.146,.9)
	if head_wrap:
		_kerchief(size)
		return
	egg(Vector3(.0,.042,.045)*size,Vector3(.095,.111,.089)*size,hair,Vector3.ZERO,16)
	if person in ["boy","father"] and name_tag!="Сашка":
		_flat_cap(size)
		return
	# Parted hair. The locks stay clear of both moving lids.
	for s: float in [-1.,1.]:
		egg(Vector3(.087*s,.047,.005)*size,Vector3(.019,.059,.067)*size,hair,Vector3(.0,.0,.093*s),12)
		for i in 8:
			var p := Vector3(.038*s,.102-.001*i-.009*s,-.069+.016*i)*size
			egg(p,Vector3(.06,.029,.042)*size,hair.darkened(.028*i),Vector3(.17,.05,-.29*s-.18),12)
		if person=="girl":
			for i in 11:
				var p := Vector3((.103+.004*sin(i*PI*.54))*s,.025-.024*i,.044+.003*i)
				egg(p,Vector3(.024,.043,.027),hair,Vector3(.0,.0,s*(.42 if i%2 else -.42)),11)
			var bow := Vector3(.103*s,-.199,.068)
			for k: float in [-1.,1.]:
				egg(bow+Vector3(.021*k,.005*k,.0),Vector3(.026,.013,.014),scarf,Vector3(.0,.0,.4*k),10)
		elif person=="neighbour":
			for i in 5:
				var p := Vector3(.005+i*.0066,-.036-.0008*i-.00032*i*i,-.114+.00061*i*i)
				p.x *= s
				egg(p,Vector3(.011,.005,.006),hair,Vector3(.0,-.19*s,-.134*i*s),10)
		elif person=="teacher" and not head_wrap:
			var ring := Vector3(.036*s,.012,-.122)
			var last := ring+Vector3(.024*s,.0,.0)
			for i in range(1,21):
				var a := TAU*i/20.
				var next := ring+Vector3(.024*s*cos(a),.021*sin(a),.0)
				tube(last,next,.0017,METAL,.0017,6)
				last = next
			tube(last,Vector3(s*.094,.024,-.004),.0019,METAL,.0019,6)
			tube(Vector3(.012*s,.018,-.122),Vector3(.0,.02,-.128),.002,METAL,.002,6)

func _kerchief(size: float) -> void:
	# Two folded halves frame the face and meet under the jaw. The
	# outer edges spread over the crown and taper to the rear corner.
	for s: float in [-1.,1.]:
		var brim: Vector3
		var deep: Vector3
		var prev := PackedVector3Array()
		for j in 28:
			var a := PI*j/27.
			var sx := (.092+.007*sin(a*3.1)+.004*sin(a*9.))*sin(a)
			var p := Vector3(sx*s,.106*cos(a)-.019,-.084-.022*cos(a)*cos(a))
			p.x *= 1.066-.37*smoothstep(1.68,2.95,a)
			p.z += .01*sin(a*2.)
			var strip := PackedVector3Array()
			for i in 16:
				var turn := PI*.737*i/15.
				var roundness := sin(turn)*(.029+.024*cos(a))
				var fold := (.0036*sin(11.*a+turn)+.0023*sin(5.*turn+a))*sin(turn)
				var out := Vector3(s*sin(a),cos(a),.0)
				var q := p+out*(roundness+fold)
				q.x *= 1.-smoothstep(1.46,2.303,turn)
				q.y -= .061*smoothstep(1.37,2.36,turn)-.006*sin(a)-.008*sin(turn)*cos(a)
				q.z += .148*(1.-cos(turn))
				strip.append(q*size)
				if i and j:
					var cloth := scarf.darkened(.08+.059*sin(10.*a+turn))
					face(prev[i-1],prev[i],strip[i],strip[i-1],cloth)
			if j:
				tube(brim,strip[0],.0035,scarf.darkened(.36),.0035,6)
				tube(deep,strip[1],.0016,LINEN,.0016,5)
			brim = strip[0]
			deep = strip[1]
			prev = strip
		var knot := Vector3(.0,-.126,-.108)*size
		var end := Vector3(.062*s,-.187+.012*s,-.133)*size
		face(knot+Vector3.RIGHT*.016,knot-Vector3.RIGHT*.024,end+Vector3(-.013,.018,.0),end,scarf)
		tube(knot,end,.005,scarf.darkened(.35),.001,7)
		egg(knot+Vector3(.009*s,.0,.0),Vector3(.018,.021,.022),scarf.darkened(.16),Vector3(0,0,.4*s),10)
	var corner := Vector3(0,-.207,.127)*size
	for s: float in [-1.,1.]:
		face(Vector3(0,.041,.148)*size,Vector3(.098*s,-.054,.109)*size,corner+Vector3(.017*s,.008,.0),corner,scarf)


func _flat_cap(size: float) -> void:
	var textile := scarf
	textile.a = .782 if person=="boy" else 1.
	var peak := Vector3(.0,.054,-.101)*size
	egg(peak,Vector3(.093,.01,.066)*size,textile.darkened(.36),Vector3(-.159,.0,0),18)
	egg(Vector3(.0,.094,-.006)*size,Vector3(.116,.065,.143)*size,textile,Vector3(-.211,.0,-.04),23)
	tube(Vector3(.0,.047,.0)*size,Vector3(.0,.066,.0)*size,.105*size,textile.darkened(.33),.112*size,26)
	var top := Vector3(0,.158,-.022)*size
	egg(top,Vector3(.008,.005,.008),LEATHER,Vector3.ZERO,10)
	for i in 7:
		var a := i*TAU/7.
		var last := top
		for j in 8:
			var t := (j+1)*.201
			var p := Vector3(.116*cos(a)*sin(t),.066*cos(t),.144*sin(a)*sin(t))
			p = (Basis.from_euler(Vector3(-.211,.0,-.04))*p+Vector3(.0,.094,-.006))*size
			tube(last,p,.00115,textile.darkened(.39),.00116,5)
			last = p


func _limb(j: int) -> void:
	var side := 2.*j-1.
	_bind(3+j*2)
	_loft([[-.315,.058,.06,0,.001],[-.293,.067,.067,0,.003],[-.281,.061,.061,.0,.003],
		[-.243,.07,.07,0,.004],[-.178,.067,.068,0,.002],[-.062,.076,.077,0,.003],
		[-.019,.079,.081,.0,.002],[.019,.074,.075,0,.003],[.044,.053,.054,0,.002],[.053,.025,.025,0,.001],[.055,.0002,.0002,0,.0]],coat,23,2)
	if fine and person in ["boy","father","neighbour"]:
		var x := side*.069
		var patch := coat.darkened(.29)
		var a := Vector3(x,-.217,.007)
		var b := Vector3(.049*side,-.212,.049)
		var c := Vector3(.045*side,-.274,.053)
		var d := Vector3(x,-.282,.008)
		face(a,b,c,d,patch)
		wire([a,b,c,d,a],.00125,coat.lightened(.077))
	_bind(4+j*2)
	egg(Vector3.ZERO,Vector3(.067,.068,.069),coat,Vector3.ZERO,10)
	_loft([[-.24,.046,.048,.0,.001],[-.224,.052,.054,.0,.003],[-.205,.06,.061,0,.003],
		[-.191,.056,.054,.0,.004],[-.103,.064,.061,0,.002],[-.071,.063,.068,0,.004],
		[-.047,.061,.058,.0,.003],[-.028,.069,.069,.0,.003],[.021,.067,.063,0,.001]],coat,21,6)
	tube(Vector3.DOWN*.222,Vector3.DOWN*.256,.05,coat.darkened(.22),.048,11)
	tube(Vector3.DOWN*.239,Vector3.DOWN*.246,.051,scarf.darkened(.34),.049,11)
	var skin := LEATHER if guard else HAND
	egg(Vector3.DOWN*.285,Vector3(.026,.063,.043),skin,Vector3.ZERO,11)
	for i in 4:
		var z := (i-1.5)*.018
		var start := Vector3(.0,-.309,z)
		var joint := Vector3(-.006*side,-.354+.004*absf(i-1.),z)
		tube(start,joint,.011,skin,.01,8)
		tube(joint,joint+Vector3(-.019*side,-.017,.002),.01,skin,.008,8)
	egg(Vector3(-.019*side,-.309,-.029),Vector3(.016,.039,.016),skin,Vector3(-.21,.0,-.223*side),10)
	_bind(7+3*j)
	var legs := Color(.061,.056,.049) if guard else Color(.071,.058,.051) if kerchief or person=="teacher" else Color(.087,.073,.053)
	tube(Vector3.UP*.034,Vector3.DOWN*.407,.077,legs,.069,14)
	_bind(8+3*j)
	egg(Vector3.ZERO,Vector3(.077,.075,.075),legs,Vector3.ZERO,10)
	_loft([[-.311,.062,.063,0,.002],[-.238,.073,.073,0,.003],[-.218,.08,.08,0,.005],
		[-.202,.074,.075,0,.005],[-.18,.081,.081,0,.004],[-.116,.081,.081,0,.003],
		[-.053,.079,.075,0,.004],[.023,.074,.074,0,.002]],legs,22,3)
	var boot := .091 if guard else .32 if light else .24
	tube(Vector3.DOWN*boot,Vector3.DOWN*.419,.073,LEATHER,.061,17)
	tube(Vector3.DOWN*.355,Vector3.DOWN*.37,.07,LEATHER.darkened(.28),.068,15)
	tube(Vector3.DOWN*boot,Vector3.DOWN*(boot+.019),.081,BLACK,.077,12)
	_bind(9+3*j)
	egg(Vector3(.0,-.021,-.054),Vector3(.062,.059,.13),LEATHER,Vector3(.12,.0,.0),12)
	egg(Vector3(.0,-.061,-.059),Vector3(.066,.019,.132),BLACK,Vector3.ZERO,12)
	box(Vector3(.0,-.067,.014),Vector3(.112,.023,.1),BLACK)
	if young and fine:
		for i in 3:
			var z := -.075-i*.021
			tube(Vector3(-.033,.035-i*.003,z),Vector3(.034,.033-i*.003,z-.012),.0025,LEATHER.lightened(.054),.0025,6)
